import Foundation

enum ExploitSupportPolicy {
    static let verifiedIOS14Range = "14.0–14.8.1"
    static let verifiedIOS15Range = "15.0–15.8.x"
    static let verifiedIOS16Range = "16.0–16.7.x"
    static let verifiedIOS17Range = "17.0–17.7.x"
    static let verifiedIOS18Range = "18.0–18.7.10"
    static let verifiedIOS26Range = "26.0–26.7.x"
    static let verifiedIOS27Range = "27.0–27.3 beta 1"

    static let verifiedIOS27Builds: [(beta: Int, publicBeta: Int?, build: String)] = [
        (1, nil, "24A5355q"),
        (2, nil, "24A5370h"),
        (3, 1, "24A5380h"),
        (4, 2, "24A5390f")
    ]

    static func iOS27BetaNumber(for build: String) -> Int? {
        verifiedIOS27Builds.first { $0.build == build }?.beta
    }

    static func iOS27PublicBetaNumber(for build: String) -> Int? {
        verifiedIOS27Builds.first { $0.build == build }?.publicBeta
    }

    /// Determines if the physical kernel exploit (kexploit_opa334) can safely run on this kernel.
    /// ONLY enabled on iOS 17.0–17.7.x and iOS 18.0–18.7.1.
    /// MUST be false for iOS 26.x, 27.x, 16.x to prevent kernel panic / reboot!
    static func supportsKernelExploit(major: Int, minor: Int, patch: Int) -> Bool {
        guard minor >= 0, patch >= 0 else { return false }

        if major == 17 {
            return minor <= 7
        }

        if major == 18 {
            return minor < 7 || (minor == 7 && patch <= 1)
        }

        return false
    }

    /// Returns true when the iOS build has the worse_query technique patched
    /// (iOS 27.3 beta 2 build 24C5049d and later).
    static func isWorseQueryPatched(build: String) -> Bool {
        return WQBridgeIsWorseQueryPatched(build)
    }

    /// Returns true when worse_query grants are available on this device:
    /// iOS 26+ with an App Group entitlement and unpatched build.
    static var worseQueryAvailable: Bool {
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        guard major >= 26 else { return false }
        return WQBridgeAvailable()
    }

    static func isSupported(major: Int, minor: Int, patch: Int, build: String) -> Bool {
        if major >= 14 && major <= 27 {
            if major == 27 {
                // iOS 27.0–27.3 beta 1 (24C5037i): supported.
                // iOS 27.3 beta 2 (24C5049d) and later: worse_query patched.
                if minor <= 2 { return true }
                if minor == 3 {
                    return !isWorseQueryPatched(build: build)
                }
                return false
            }
            return true
        }

        return false
    }
}
