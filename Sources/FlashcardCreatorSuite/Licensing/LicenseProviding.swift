import Foundation

/// Seam between the app UI and whatever validates a license. Today that's the
/// offline machine-fingerprint gate (`LicenseManager`); a future license
/// server can conform without touching call sites.
protocol LicenseProviding {
    var isLicensed: Bool { get }
    var machineFingerprint: String { get }
    func activate(_ key: String) -> Bool
}

/// Wraps the existing static `LicenseManager` behind `LicenseProviding`.
struct OfflineLicenseProvider: LicenseProviding {
    var isLicensed: Bool { LicenseManager.isLicensed }
    var machineFingerprint: String { LicenseManager.machineFingerprint }

    func activate(_ key: String) -> Bool {
        LicenseManager.activate(key)
    }
}

@MainActor
enum AppLicense {
    static var current: any LicenseProviding = OfflineLicenseProvider()
}
