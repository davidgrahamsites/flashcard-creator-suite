// LicenseClient.swift
// Reference Swift client for the Good Gary Apps License Key Server (see PLAN.md).
//
// HOW TO EMBED
// 1. Copy this single file into your app target (dependency-free: Foundation, CryptoKit,
//    Security, IOKit — all system frameworks, macOS 12+).
// 2. Initialize once at launch with your server URL, product code, and the server's Ed25519
//    signing public key (base64 SPKI DER — the LICENSE_SIGNING_PUBLIC_KEY value from the
//    server's .dev.vars in development, or the production value the founder publishes):
//
//        let license = try LicenseClient(
//            serverURL: URL(string: "https://license.goodgaryapps.com")!,
//            productCode: "flashcard_creator_mac",
//            publicKeyBase64SPKI: "MCow...")
//
// 3. On launch, call `license.currentStatus()` to decide whether to show the app or the
//    activation dialog. Call `await license.checkInIfNeeded()` from a background task
//    periodically (e.g. once per launch, or daily) — it only contacts the server when the
//    stored certificate's check-in window has passed, and fails open (keeps the app licensed
//    until `expires_at`) if the server can't be reached.
// 4. Wire the key-entry dialog's "Activate" button to `await license.activate(...)`.
// 5. Wire a "Deactivate This Device" button (Settings/License) to `await license.deactivate()`.
//
// NOTE: this is unrelated to the legacy ClipartBrowser licensing flow
// (~/Apps/ClipartBrowser/licensing) — that flow's machine-locked keys and verifier
// (LicenseManager.swift) keep working in already-shipped builds. New builds should use
// this client instead; do not mix the two flows in one app.
//
// LOCAL DEVIATION (Flashcard Creator Suite copy only): `activate(licenseKey:machineLabel:)`
// returns `(status: LicenseStatus, machinesUsed: Int, machineQuota: Int)` instead of a bare
// `LicenseStatus`, so the activation UI can show "device N of Q" without a second round trip.
// Everything else in this file matches the upstream reference unchanged.

import Foundation
import CryptoKit
import Security
import IOKit

// MARK: - Public types

public enum LicenseStatus: Equatable {
    /// No license has been activated on this device yet.
    case notActivated
    /// A valid certificate is present and not expired.
    case licensed(plan: String, expiresAt: Date)
    /// The certificate is technically still valid, but the system clock appears to have
    /// jumped backwards since the last known server contact — a check-in should be forced
    /// before trusting this status further.
    case checkInDue(plan: String, expiresAt: Date)
    /// No usable license: never activated correctly, signature invalid, wrong device/product,
    /// expired, or the server reported the license is no longer active.
    case invalid(reason: String)
}

public enum LicenseError: Error, LocalizedError {
    case invalidKey
    case wrongProduct
    case quotaExceeded
    case licenseRevoked
    case licenseRefunded
    case licenseSuspended
    case licenseCanceled
    case licenseExpired
    case rateLimited
    case invalidActivation
    case invalidRequest
    case network(underlying: Error)
    case server(status: Int, code: String)
    case invalidResponse

    public var errorDescription: String? {
        switch self {
        case .invalidKey:
            return "That key wasn't recognized. Check for typos or contact support@goodgaryapps.com"
        case .wrongProduct:
            return "This key is for a different product. Check for typos or contact support@goodgaryapps.com"
        case .quotaExceeded:
            return "This key is already active on the maximum number of devices. Deactivate one in the app on that device, or contact support."
        case .licenseRevoked:
            return "This license is no longer active. Contact support@goodgaryapps.com"
        case .licenseRefunded:
            return "Your refund was processed. This license is no longer active."
        case .licenseSuspended:
            return "This license is currently suspended. Contact support@goodgaryapps.com"
        case .licenseCanceled, .licenseExpired:
            return "Your subscription has ended. Renew at goodgaryapps.com."
        case .rateLimited:
            return "Too many attempts. Please wait a few minutes and try again."
        case .invalidActivation:
            return "This device isn't recognized for this license. Try activating again."
        case .invalidRequest:
            return "Something went wrong sending that request. Please try again."
        case .network:
            return "Couldn't reach the activation server. Check your connection and try again — your app keeps working if it was already activated."
        case .server, .invalidResponse:
            return "Something went wrong talking to the license server. Please try again later."
        }
    }

    fileprivate static func from(code: String, status: Int) -> LicenseError {
        switch code {
        case "invalid_key": return .invalidKey
        case "wrong_product": return .wrongProduct
        case "quota_exceeded": return .quotaExceeded
        case "license_revoked": return .licenseRevoked
        case "license_refunded": return .licenseRefunded
        case "license_suspended": return .licenseSuspended
        case "license_canceled": return .licenseCanceled
        case "license_expired": return .licenseExpired
        case "rate_limited": return .rateLimited
        case "invalid_activation": return .invalidActivation
        case "invalid_request": return .invalidRequest
        default: return .server(status: status, code: code)
        }
    }

    fileprivate var isTerminalLicenseState: Bool {
        switch self {
        case .licenseRevoked, .licenseRefunded, .licenseSuspended, .licenseCanceled, .licenseExpired:
            return true
        default:
            return false
        }
    }
}

// MARK: - LicenseClient

// LOCAL DEVIATION (Flashcard Creator Suite copy only): added `Sendable` conformance
// (all stored properties are `let`, so this is safe) and `nonisolated(unsafe)` on the two
// date-formatter statics below — both are Swift 6 strict-concurrency requirements that don't
// exist in the reference file's original toolchain assumptions.
public final class LicenseClient: @unchecked Sendable {
    public let serverURL: URL
    public let productCode: String

    private let publicKey: Curve25519.Signing.PublicKey
    private let session: URLSession

    /// - Parameters:
    ///   - serverURL: root URL of the License Server (e.g. `https://license.goodgaryapps.com`).
    ///   - productCode: this app's `product_code` as configured in the admin dashboard.
    ///   - publicKeyBase64SPKI: the server's Ed25519 public key, base64-encoded SPKI DER
    ///     (`LICENSE_SIGNING_PUBLIC_KEY` from the server environment).
    public init(serverURL: URL, productCode: String, publicKeyBase64SPKI: String) throws {
        self.serverURL = serverURL
        self.productCode = productCode
        self.publicKey = try Self.extractPublicKey(fromSPKIBase64: publicKeyBase64SPKI)
        self.session = URLSession(configuration: .ephemeral)
    }

    /// Extracts the raw 32-byte Ed25519 key from a base64-encoded SPKI DER blob. Ed25519 SPKI
    /// DER is a fixed 12-byte ASN.1 prefix followed by the 32-byte raw public key, so the raw
    /// key is always the last 32 bytes.
    public static func extractPublicKey(fromSPKIBase64 b64: String) throws -> Curve25519.Signing.PublicKey {
        guard let der = Data(base64Encoded: b64), der.count >= 32 else {
            throw LicenseError.invalidResponse
        }
        return try Curve25519.Signing.PublicKey(rawRepresentation: der.suffix(32))
    }

    // MARK: Fingerprint

    /// SHA-256 hex of "<app-generated UUID>|<IOPlatformUUID>". The UUID is generated once and
    /// persisted in the Keychain; it is the primary identifier and survives OS reinstalls that
    /// don't wipe the Keychain. IOPlatformUUID is the secondary, hardware-tied identifier.
    public func machineFingerprint() -> String {
        let combined = "\(persistedDeviceUUID())|\(Self.platformUUID())"
        let digest = SHA256.hash(data: Data(combined.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func persistedDeviceUUID() -> String {
        let service = "com.goodgaryapps.license.\(productCode)"
        let account = "device-uuid"
        if let data = Self.keychainRead(service: service, account: account),
           let uuid = String(data: data, encoding: .utf8), !uuid.isEmpty {
            return uuid
        }
        let uuid = UUID().uuidString
        Self.keychainWrite(service: service, account: account, data: Data(uuid.utf8))
        return uuid
    }

    private static func keychainRead(service: String, account: String) -> Data? {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne,
        ]
        var result: AnyObject?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    private static func keychainWrite(service: String, account: String, data: Data) {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
        ]
        SecItemDelete(query as CFDictionary)
        var attributes = query
        attributes[kSecValueData as String] = data
        attributes[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        SecItemAdd(attributes as CFDictionary, nil)
    }

    private static func platformUUID() -> String {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("IOPlatformExpertDevice"))
        guard service != 0 else { return "unknown" }
        defer { IOObjectRelease(service) }
        guard let property = IORegistryEntryCreateCFProperty(service, "IOPlatformUUID" as CFString, kCFAllocatorDefault, 0) else {
            return "unknown"
        }
        return (property.takeRetainedValue() as? String) ?? "unknown"
    }

    // MARK: Activation

    // NOTE (Flashcard Creator Suite deviation from the upstream reference file):
    // the return type was widened from `LicenseStatus` to also surface
    // `machinesUsed`/`machineQuota` from the activate response, so the
    // activation UI can show "device N of Q" per design.md/INTEGRATION.md
    // without a second network round trip. Everything else in this file is
    // unmodified from the reference client.
    public func activate(licenseKey: String, machineLabel: String) async throws -> (status: LicenseStatus, machinesUsed: Int, machineQuota: Int) {
        struct ActivateRequest: Encodable {
            let product_code: String
            let license_key: String
            let machine_fingerprint: String
            let machine_label: String
            let platform: String
            let app_version: String
        }
        struct ActivateResponse: Decodable {
            let certificate: String
            let activation_id: Int
            let machines_used: Int
            let machine_quota: Int
        }

        let normalizedKey = Self.normalize(licenseKey)
        let request = ActivateRequest(
            product_code: productCode,
            license_key: normalizedKey,
            machine_fingerprint: machineFingerprint(),
            machine_label: machineLabel,
            platform: "macos",
            app_version: Self.appVersion()
        )
        let response: ActivateResponse = try await post(path: "/api/v1/activate", body: request)

        guard let payload = verify(certificate: response.certificate) else {
            throw LicenseError.invalidResponse
        }
        guard let expiresAt = Self.parseDate(payload.expires_at), let issuedAt = Self.parseDate(payload.issued_at) else {
            throw LicenseError.invalidResponse
        }
        try store(StoredLicense(
            certificate: response.certificate,
            activationId: response.activation_id,
            licenseKey: normalizedKey,
            lastIssuedAt: issuedAt
        ))
        return (.licensed(plan: payload.plan, expiresAt: expiresAt), response.machines_used, response.machine_quota)
    }

    // MARK: Status

    /// Loads the stored certificate (if any), verifies its signature, and checks that it
    /// matches this device and product and has not expired.
    public func currentStatus() -> LicenseStatus {
        guard let stored = loadStored() else { return .notActivated }
        guard let payload = verify(certificate: stored.certificate) else {
            return .invalid(reason: "This license certificate failed signature verification.")
        }
        guard payload.product_code == productCode else {
            return .invalid(reason: "This license certificate is for a different product.")
        }
        guard payload.machine_fingerprint_hash == machineFingerprint() else {
            return .invalid(reason: "This license certificate belongs to a different device.")
        }
        guard let expiresAt = Self.parseDate(payload.expires_at) else {
            return .invalid(reason: "This license certificate's expiry could not be read.")
        }

        let now = Date()
        if now >= expiresAt {
            return .invalid(reason: "Your license certificate has expired. Reconnect to the internet to renew it.")
        }
        // Clock-tamper check (PLAN.md §3.7): a system clock that moved backwards past the
        // last known server timestamp can't be trusted to judge expiry, so force a check-in.
        if now < stored.lastIssuedAt {
            return .checkInDue(plan: payload.plan, expiresAt: expiresAt)
        }
        return .licensed(plan: payload.plan, expiresAt: expiresAt)
    }

    // MARK: Check-in

    /// Silently contacts the server when the certificate's check-in window has passed (or the
    /// clock looks tampered with). Fails open: any network error, or any non-terminal server
    /// error, leaves the existing certificate in place and returns `currentStatus()` — the app
    /// stays licensed until `expires_at`. A terminal server response (refunded/revoked/expired/
    /// suspended/canceled) deletes the stored certificate and returns `.invalid`.
    public func checkInIfNeeded() async -> LicenseStatus {
        guard let stored = loadStored() else { return .notActivated }
        guard let payload = verify(certificate: stored.certificate) else {
            return .invalid(reason: "This license certificate failed signature verification.")
        }

        let now = Date()
        let clockSuspect = now < stored.lastIssuedAt
        let nextCheckInBy = Self.parseDate(payload.next_check_in_by) ?? now
        guard clockSuspect || now >= nextCheckInBy else {
            return currentStatus()
        }

        struct CheckInRequest: Encodable {
            let license_key: String
            let activation_id: Int
            let machine_fingerprint: String
        }
        struct CheckInResponse: Decodable {
            let certificate: String
            let activation_id: Int
        }

        do {
            let request = CheckInRequest(
                license_key: stored.licenseKey,
                activation_id: stored.activationId,
                machine_fingerprint: machineFingerprint()
            )
            let response: CheckInResponse = try await post(path: "/api/v1/check-in", body: request)
            guard let newPayload = verify(certificate: response.certificate),
                  let expiresAt = Self.parseDate(newPayload.expires_at),
                  let issuedAt = Self.parseDate(newPayload.issued_at) else {
                return currentStatus()
            }
            try? store(StoredLicense(
                certificate: response.certificate,
                activationId: response.activation_id,
                licenseKey: stored.licenseKey,
                lastIssuedAt: issuedAt
            ))
            return .licensed(plan: newPayload.plan, expiresAt: expiresAt)
        } catch let error as LicenseError {
            if error.isTerminalLicenseState {
                deleteStored()
                return .invalid(reason: error.errorDescription ?? "This license is no longer active.")
            }
            return currentStatus()
        } catch {
            return currentStatus()
        }
    }

    // MARK: Deactivation

    public func deactivate() async throws {
        guard let stored = loadStored() else { throw LicenseError.invalidActivation }
        struct DeactivateRequest: Encodable {
            let license_key: String
            let activation_id: Int
            let machine_fingerprint: String
        }
        struct DeactivateResponse: Decodable { let ok: Bool }

        let request = DeactivateRequest(
            license_key: stored.licenseKey,
            activation_id: stored.activationId,
            machine_fingerprint: machineFingerprint()
        )
        let _: DeactivateResponse = try await post(path: "/api/v1/deactivate", body: request)
        deleteStored()
    }

    // MARK: - Networking

    private struct ServerErrorBody: Decodable { let error: String }

    private func post<Body: Encodable, Response: Decodable>(path: String, body: Body) async throws -> Response {
        var request = URLRequest(url: serverURL.appendingPathComponent(path))
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.httpBody = try JSONEncoder().encode(body)

        let data: Data
        let response: URLResponse
        do {
            (data, response) = try await session.data(for: request)
        } catch {
            throw LicenseError.network(underlying: error)
        }

        guard let http = response as? HTTPURLResponse else { throw LicenseError.invalidResponse }
        guard (200..<300).contains(http.statusCode) else {
            if let errorBody = try? JSONDecoder().decode(ServerErrorBody.self, from: data) {
                throw LicenseError.from(code: errorBody.error, status: http.statusCode)
            }
            throw LicenseError.server(status: http.statusCode, code: "unknown")
        }
        guard let decoded = try? JSONDecoder().decode(Response.self, from: data) else {
            throw LicenseError.invalidResponse
        }
        return decoded
    }

    // MARK: - Certificate verification

    /// Certificate payload shape signed by the server (src/routes/app.ts `issueCertificatePayload`).
    private struct CertificatePayload: Decodable {
        let license_id: Int
        let activation_id: Int
        let product_code: String
        let machine_fingerprint_hash: String
        let plan: String
        let issued_at: String
        let expires_at: String
        let next_check_in_by: String
    }

    /// Verifies `base64url(payload).base64url(signature)` against the embedded public key and,
    /// if valid, decodes the payload. Verification runs against the raw decoded payload bytes
    /// (not a re-serialized copy), matching the server's `signCertificate`/`verifyCertificate`.
    private func verify(certificate: String) -> CertificatePayload? {
        let parts = certificate.split(separator: ".", maxSplits: 1, omittingEmptySubsequences: false)
        guard parts.count == 2,
              let payloadData = Self.base64URLDecode(String(parts[0])),
              let signatureData = Self.base64URLDecode(String(parts[1])) else {
            return nil
        }
        guard publicKey.isValidSignature(signatureData, for: payloadData) else { return nil }
        return try? JSONDecoder().decode(CertificatePayload.self, from: payloadData)
    }

    private static func base64URLDecode(_ s: String) -> Data? {
        var b64 = s.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        while b64.count % 4 != 0 { b64 += "=" }
        return Data(base64Encoded: b64)
    }

    // MARK: - Local storage

    /// Mirrors src/crypto.ts `normalizeKey`: uppercase, strip dashes/whitespace, strip the
    /// leading "GGA" prefix. The server normalizes independently, so sending either form works;
    /// this keeps the locally stored key consistent for check-in/deactivate calls.
    private static func normalize(_ key: String) -> String {
        var stripped = String(key.uppercased().filter { !$0.isWhitespace && $0 != "-" })
        if stripped.hasPrefix("GGA") { stripped.removeFirst(3) }
        return stripped
    }

    private static func appVersion() -> String {
        (Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String) ?? "0.0.0"
    }

    private nonisolated(unsafe) static let iso8601WithFraction: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        return formatter
    }()
    private nonisolated(unsafe) static let iso8601Plain: ISO8601DateFormatter = {
        let formatter = ISO8601DateFormatter()
        formatter.formatOptions = [.withInternetDateTime]
        return formatter
    }()

    private static func parseDate(_ s: String) -> Date? {
        iso8601WithFraction.date(from: s) ?? iso8601Plain.date(from: s)
    }

    private struct StoredLicense: Codable {
        var certificate: String
        var activationId: Int
        var licenseKey: String
        var lastIssuedAt: Date
    }

    private func storageURL() throws -> URL {
        let fileManager = FileManager.default
        let appSupport = try fileManager.url(
            for: .applicationSupportDirectory, in: .userDomainMask, appropriateFor: nil, create: true
        )
        let dir = appSupport.appendingPathComponent("GoodGaryApps/\(productCode)", isDirectory: true)
        try fileManager.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir.appendingPathComponent("license.json")
    }

    private func store(_ stored: StoredLicense) throws {
        let url = try storageURL()
        let data = try JSONEncoder().encode(stored)
        try data.write(to: url, options: .atomic)
        try FileManager.default.setAttributes([.posixPermissions: 0o600], ofItemAtPath: url.path)
    }

    private func loadStored() -> StoredLicense? {
        guard let url = try? storageURL(), let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(StoredLicense.self, from: data)
    }

    private func deleteStored() {
        guard let url = try? storageURL() else { return }
        try? FileManager.default.removeItem(at: url)
    }
}
