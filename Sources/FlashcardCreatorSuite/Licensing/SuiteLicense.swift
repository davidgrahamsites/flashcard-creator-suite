import Foundation

/// Thin app-level wrapper around `LicenseClient`, configured once for this
/// product. The UI (`SuiteApp.swift`) talks to `SuiteLicense.shared` only —
/// nothing else in the app touches `LicenseClient` directly.
@MainActor
final class SuiteLicense {
    static let shared = SuiteLicense()

    static let productDisplayName = "Flashcard Creator Suite"
    private static let productCode = "flashcard_creator_suite_mac"
    private static let serverURL = URL(string: "https://license.goodgaryapps.com")!
    private static let publicKeyBase64SPKI = "MCowBQYDK2VwAyEA5V98pGRGnJZ4gbTp10YRP/AVgX99cE6eIZANt9VNszc="
    private static let lastKeyDefaultsKey = "com.goodgaryapps.license.\(productCode).lastKeyLast4"

    private let client: LicenseClient

    private init() {
        do {
            client = try LicenseClient(
                serverURL: Self.serverURL,
                productCode: Self.productCode,
                publicKeyBase64SPKI: Self.publicKeyBase64SPKI
            )
        } catch {
            // The embedded config above is fixed at build time; a failure here
            // means the public key literal itself is malformed.
            fatalError("Invalid embedded license configuration: \(error)")
        }
    }

    /// Synchronous, local-only check — safe to call on every launch/appear.
    func currentStatus() -> LicenseStatus {
        client.currentStatus()
    }

    /// Activates `licenseKey` on this device. On success, remembers the last
    /// 4 characters for the masked display in the License window.
    func activate(licenseKey: String) async throws -> (status: LicenseStatus, machinesUsed: Int, machineQuota: Int) {
        let result = try await client.activate(licenseKey: licenseKey, machineLabel: Self.machineLabel())
        rememberDisplayKey(licenseKey)
        return result
    }

    /// Silently refreshes the certificate if the check-in window has passed.
    /// Fails open — non-fatal on any error, per `LicenseClient` contract.
    func checkInIfNeeded() async -> LicenseStatus {
        await client.checkInIfNeeded()
    }

    /// Deactivates this device's activation and clears the local display key.
    func deactivate() async throws {
        try await client.deactivate()
        forgetDisplayKey()
    }

    /// "GGA-XXXX…last4", or nil if no key has been entered on this device.
    var maskedLicenseKey: String? {
        guard let last4 = UserDefaults.standard.string(forKey: Self.lastKeyDefaultsKey) else { return nil }
        return "GGA-XXXX\u{2026}\(last4)"
    }

    private func rememberDisplayKey(_ rawKey: String) {
        var stripped = rawKey.uppercased().filter { !$0.isWhitespace && $0 != "-" }
        if stripped.hasPrefix("GGA") { stripped.removeFirst(3) }
        guard !stripped.isEmpty else { return }
        UserDefaults.standard.set(String(stripped.suffix(4)), forKey: Self.lastKeyDefaultsKey)
    }

    private func forgetDisplayKey() {
        UserDefaults.standard.removeObject(forKey: Self.lastKeyDefaultsKey)
    }

    private static func machineLabel() -> String {
        Host.current().localizedName ?? ProcessInfo.processInfo.hostName
    }
}
