import Darwin
import Foundation
import UIKit

/// Dedicated container discovery & path-resolution pipeline isolated exclusively
/// for iOS 14.0–16.7.x ("low iOS"), leaving iOS 17–27 paths untouched.
enum LegacyIOS14To16ContainerAccess {
    static var isLegacyIOSRange: Bool {
        let major = ProcessInfo.processInfo.operatingSystemVersion.majorVersion
        return major >= 14 && major <= 16
    }

    static let candidateAppDataRoots: [String] = [
        "/private/var/mobile/Containers/Data/Application",
        "/var/mobile/Containers/Data/Application",
        "/private/var/jb/var/mobile/Containers/Data/Application"
    ]

    private static let cacheLock = NSLock()
    private static var resolvedPathCache: [String: String] = [:]

    static func isApplicationContainerPath(_ path: String) -> Bool {
        let canonicalPath = ContainerDiscoveryMerger.canonicalPath(path)
        guard UUID(uuidString: (canonicalPath as NSString).lastPathComponent) != nil else {
            return false
        }
        return candidateAppDataRoots.contains { root in
            let canonicalRoot = ContainerDiscoveryMerger.canonicalPath(root)
            return canonicalPath.hasPrefix(canonicalRoot + "/")
        }
    }

    static func isContainerReadable(_ path: String) -> Bool {
        if canOpenDirectory(path) || access(path, R_OK) == 0 {
            return true
        }
        for sub in ["Documents", "Library"] {
            let subPath = (path as NSString).appendingPathComponent(sub)
            if canOpenDirectory(subPath) || access(subPath, R_OK) == 0 {
                return true
            }
        }
        return false
    }

    static func resolveAppContainerPath(bundleID: String) -> String? {
        guard isLegacyIOSRange,
              (try? PatchPathValidator.canonicalBundleIdentifier(bundleID)) == bundleID else {
            return nil
        }

        if let cached = cachedPath(for: bundleID) {
            if isApplicationContainerPath(cached), isContainerReadable(cached) {
                return cached
            }
            removeCachedPath(for: bundleID)
        }

        // Tier 1: ObjC Legacy MCM + alternative containermanagerd flags +
        // Private Frameworks (MCMAppDataContainer / LSApplicationProxy /
        // LSApplicationWorkspace / MobileInstallationLookup).
        var mcmError: NSString?
        if let resolved = MCMLegacyResolveContainerPathForIOS14To16(2, bundleID, false, &mcmError) {
            let canonical = canonicalReadablePath(resolved)
            if let canonical, isApplicationContainerPath(canonical) {
                storeCachedPath(canonical, for: bundleID)
                log("patch[ios14-16]: legacy MCM/framework resolved \(bundleID) -> \(canonical)")
                return canonical
            }
        }
        let mcmDetail = mcmError.map(String.init) ?? "unavailable"
        log("patch[ios14-16]: native lookup failed for \(bundleID), detail=\(mcmDetail)")

        // Tier 2: Check LocalDevBridge cache & installedAppInfo() containers directly.
        if let directCandidate = lookupCandidateContainerPath(for: bundleID) {
            if let readable = ensureReadableByGrantIfNeeded(directCandidate) {
                storeCachedPath(readable, for: bundleID)
                log("patch[ios14-16]: direct API/LocalDev resolved \(bundleID) -> \(readable)")
                return readable
            }
        }

        // Tier 3: Peek raw installed path (even when open failed) and attempt bad_query grant.
        if let peeked = MCMLegacyPeekInstalledContainerPathForIOS14To16(bundleID, nil) {
            if let readable = ensureReadableByGrantIfNeeded(peeked) {
                storeCachedPath(readable, for: bundleID)
                log("patch[ios14-16]: peek+grant resolved \(bundleID) -> \(readable)")
                return readable
            }
        }

        // Tier 4: Deep scan across candidate iOS 14-16 container roots using FileManager
        // + reverse dynamic APFS volume inode walk (covering inodes > 2M) +
        // metadata plist / Saved Application State / Preferences / Snapshot artifacts.
        if let scanned = deepScanContainerPath(for: bundleID) {
            storeCachedPath(scanned, for: bundleID)
            log("patch[ios14-16]: deep container scan resolved \(bundleID) -> \(scanned)")
            return scanned
        }

        return nil
    }

    static func discoverInstalledApps(knownApps: [InstalledApp]) -> [InstalledApp] {
        guard isLegacyIOSRange else { return [] }

        var result: [InstalledApp] = []
        var seenBundleIDs = Set(knownApps.map(\.bundleID))
        var seenPaths = Set(knownApps.map { ContainerDiscoveryMerger.canonicalPath($0.containerPath) })

        let rawInfo = installedAppInfo() as? [String: [String: Any]] ?? [:]
        for (bundleID, info) in rawInfo {
            guard !seenBundleIDs.contains(bundleID) else { continue }
            var displayNameOut: NSString?
            let rawContainer = (info["container"] as? String ?? "").isEmpty
                ? MCMLegacyPeekInstalledContainerPathForIOS14To16(bundleID, &displayNameOut)
                : info["container"] as? String
            guard let rawContainer,
                  let readable = ensureReadableByGrantIfNeeded(rawContainer),
                  isApplicationContainerPath(readable) else {
                continue
            }
            seenBundleIDs.insert(bundleID)
            seenPaths.insert(readable)
            result.append(InstalledApp(
                bundleID: bundleID,
                name: AppDisplayNamePolicy.resolve(
                    bundleID: bundleID,
                    candidates: [info["name"] as? String, displayNameOut.map(String.init)]
                ),
                containerPath: readable,
                version: info["version"] as? String ?? "",
                icon: info["icon"] as? UIImage
            ))
        }

        for dir in enumerateLegacyContainerDirectories() {
            let canonical = ContainerDiscoveryMerger.canonicalPath(dir)
            guard !seenPaths.contains(canonical),
                  isApplicationContainerPath(canonical),
                  let readable = ensureReadableByGrantIfNeeded(canonical) else {
                continue
            }
            if let metadata = ContainerStore.readContainerMetadata(containerPath: readable),
               ContainerBundleCandidateResolver.isValidBundleIdentifier(metadata.bundleID),
               !metadata.bundleID.hasPrefix("systemgroup."),
               !seenBundleIDs.contains(metadata.bundleID) {
                let info = appInfoForBundleID(metadata.bundleID) as? [String: Any] ?? [:]
                seenBundleIDs.insert(metadata.bundleID)
                seenPaths.insert(readable)
                result.append(InstalledApp(
                    bundleID: metadata.bundleID,
                    name: AppDisplayNamePolicy.resolve(
                        bundleID: metadata.bundleID,
                        candidates: [metadata.displayName, info["name"] as? String]
                    ),
                    containerPath: readable,
                    version: info["version"] as? String ?? "",
                    icon: info["icon"] as? UIImage
                ))
            }
        }

        return result
    }

    static func diagnoseUnavailableTarget(bundleID: String) -> String? {
        guard isLegacyIOSRange else { return nil }

        var mcmError: NSString?
        _ = MCMLegacyResolveContainerPathForIOS14To16(2, bundleID, false, &mcmError)
        let detail = mcmError.map(String.init) ?? "sandbox EPERM / lookup denied"

        var displayNameOut: NSString?
        let peekedPath = MCMLegacyPeekInstalledContainerPathForIOS14To16(bundleID, &displayNameOut)
        let info = appInfoForBundleID(bundleID) as? [String: Any] ?? [:]
        let apiCatalog = installedAppInfo() as? [String: [String: Any]] ?? [:]
        let localDevApp = LocalDevBridge.shared.installedApps.first { $0.bundle_id == bundleID }

        let appInstalled = peekedPath != nil
            || (info["found"] as? Bool == true)
            || apiCatalog[bundleID] != nil
            || localDevApp != nil

        if appInstalled {
            let appName = (displayNameOut as String?)
                ?? (info["name"] as? String)
                ?? (apiCatalog[bundleID]?["name"] as? String)
                ?? localDevApp?.display_name
                ?? bundleID
            let currentBundleID = Bundle.main.bundleIdentifier ?? "unknown"
            if currentBundleID != "com.apple.mobile.MobileHouseArrest" {
                return "Đã phát hiện \(appName) (\(bundleID)) trên thiết bị, nhưng ứng dụng 3105 đang mang Bundle ID '\(currentBundleID)' thay vì 'com.apple.mobile.MobileHouseArrest' nên iOS \(AppInfo.osVersion) chặn quyền truy cập thư mục game.\n\nHãy ký lại file IPA giữ nguyên Bundle ID là com.apple.mobile.MobileHouseArrest (chứng chỉ Enterprise) hoặc cài qua TrollStore / Jailbreak."
            }
            return "Đã phát hiện \(appName) (\(bundleID)) trên iOS \(AppInfo.osVersion), nhưng hệ thống từ chối cấp quyền mở thư mục game (\(detail)).\n\nTrên iOS 14–16 chưa jailbreak / không có TrollStore, Apple chặn quyền truy cập chéo container. Hãy cài qua TrollStore hoặc thiết bị đã Jailbreak."
        }

        if bundleID == "com.dts.freefireth" {
            let maxInfo = appInfoForBundleID("com.dts.freefiremax") as? [String: Any] ?? [:]
            let hasMax = (maxInfo["found"] as? Bool == true)
                || apiCatalog["com.dts.freefiremax"] != nil
                || MCMLegacyPeekInstalledContainerPathForIOS14To16("com.dts.freefiremax", nil) != nil
                || LocalDevBridge.shared.installedApps.contains { $0.bundle_id == "com.dts.freefiremax" }
            if hasMax {
                return "Thiết bị đang cài Free Fire MAX (com.dts.freefiremax), không phải Free Fire thường/FFVN (com.dts.freefireth) nên không áp được gói mod FFVN."
            }
        }

        return nil
    }

    // MARK: - Private Helpers

    private static func canOpenDirectory(_ path: String) -> Bool {
        let fd = Darwin.open(path, O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW)
        if fd >= 0 {
            Darwin.close(fd)
            return true
        }
        return false
    }

    private static func canonicalReadablePath(_ path: String) -> String? {
        let variants = [
            ContainerDiscoveryMerger.canonicalPath(path),
            path
        ]
        for candidate in variants where isContainerReadable(candidate) {
            return ContainerDiscoveryMerger.canonicalPath(candidate)
        }
        return nil
    }

    private static func lookupCandidateContainerPath(for bundleID: String) -> String? {
        let apiCatalog = installedAppInfo() as? [String: [String: Any]] ?? [:]
        if let container = apiCatalog[bundleID]?["container"] as? String, !container.isEmpty {
            return container
        }
        if let localApp = LocalDevBridge.shared.installedApps.first(where: { $0.bundle_id == bundleID }),
           let path = localApp.container_path, !path.isEmpty {
            return path
        }
        return nil
    }

    private static func ensureReadableByGrantIfNeeded(_ path: String) -> String? {
        let canonical = ContainerDiscoveryMerger.canonicalPath(path)
        guard isApplicationContainerPath(canonical) else { return nil }
        if isContainerReadable(canonical) {
            return canonical
        }
        var pathC = canonical.utf8CString.map { Int8($0) }
        _ = bad_query(&pathC, true, nil, false)
        if isContainerReadable(canonical) {
            return canonical
        }
        let docs = (canonical as NSString).appendingPathComponent("Documents")
        var docsC = docs.utf8CString.map { Int8($0) }
        _ = bad_query(&docsC, true, nil, false)
        if isContainerReadable(canonical) {
            return canonical
        }
        return nil
    }

    private static func enumerateLegacyContainerDirectories() -> [String] {
        var collected: [String] = []
        var seen = Set<String>()
        let fm = FileManager.default

        for root in candidateAppDataRoots {
            var isDir: ObjCBool = false
            let fmExists = fm.fileExists(atPath: root, isDirectory: &isDir) && isDir.boolValue
            if fmExists, let names = try? fm.contentsOfDirectory(atPath: root), !names.isEmpty {
                for name in names where UUID(uuidString: name) != nil {
                    let full = ContainerDiscoveryMerger.canonicalPath((root as NSString).appendingPathComponent(name))
                    if seen.insert(full).inserted { collected.append(full) }
                }
                continue
            }

            // Dynamic reverse inode walk catches high APFS inodes (> 2,000,000) missed by fixed cap
            let reverseDirs = MCMLegacyEnumerateContainerDirectoriesForIOS14To16(root, 1_500)
            for dir in reverseDirs {
                let full = ContainerDiscoveryMerger.canonicalPath(dir)
                if UUID(uuidString: (full as NSString).lastPathComponent) != nil,
                   seen.insert(full).inserted {
                    collected.append(full)
                }
            }

            if reverseDirs.isEmpty {
                var rootC = root.utf8CString.map { Int8($0) }
                if let ptr = bad_query_list(&rootC, 2_000_000) {
                    defer { free(ptr) }
                    for raw in String(cString: ptr).components(separatedBy: "\n") where !raw.isEmpty {
                        let full = ContainerDiscoveryMerger.canonicalPath(raw)
                        if UUID(uuidString: (full as NSString).lastPathComponent) != nil,
                           seen.insert(full).inserted {
                            collected.append(full)
                        }
                    }
                }
            }
        }
        return collected
    }

    private static func deepScanContainerPath(for bundleID: String) -> String? {
        let dirs = enumerateLegacyContainerDirectories()
        guard !dirs.isEmpty else { return nil }

        for dir in dirs {
            if let metadata = ContainerStore.readContainerMetadata(containerPath: dir),
               metadata.bundleID == bundleID {
                if let readable = ensureReadableByGrantIfNeeded(dir) {
                    return readable
                }
            }
            if matchesContainerArtifacts(dir, bundleID: bundleID) {
                if let readable = ensureReadableByGrantIfNeeded(dir) {
                    return readable
                }
            }
        }
        return nil
    }

    private static func matchesContainerArtifacts(_ containerPath: String, bundleID: String) -> Bool {
        let fm = FileManager.default
        let lib = (containerPath as NSString).appendingPathComponent("Library")
        let savedState = ((lib as NSString).appendingPathComponent("Saved Application State") as NSString)
            .appendingPathComponent("\(bundleID).savedState")
        if fm.fileExists(atPath: savedState) { return true }

        let pref = ((lib as NSString).appendingPathComponent("Preferences") as NSString)
            .appendingPathComponent("\(bundleID).plist")
        if fm.fileExists(atPath: pref) { return true }

        let cookie = ((lib as NSString).appendingPathComponent("Cookies") as NSString)
            .appendingPathComponent("\(bundleID).binarycookies")
        if fm.fileExists(atPath: cookie) { return true }

        for snapRel in ["SplashBoard/Snapshots", "Caches/Snapshots"] {
            let snapDir = (lib as NSString).appendingPathComponent(snapRel)
            let entries = (try? fm.contentsOfDirectory(atPath: snapDir)) ?? []
            if entries.contains(where: { $0 == bundleID || $0.hasPrefix("\(bundleID) - ") }) {
                return true
            }
        }
        return false
    }

    private static func cachedPath(for bundleID: String) -> String? {
        cacheLock.lock()
        defer { cacheLock.unlock() }
        return resolvedPathCache[bundleID]
    }

    private static func storeCachedPath(_ path: String, for bundleID: String) {
        cacheLock.lock()
        resolvedPathCache[bundleID] = path
        cacheLock.unlock()
    }

    private static func removeCachedPath(for bundleID: String) {
        cacheLock.lock()
        resolvedPathCache.removeValue(forKey: bundleID)
        cacheLock.unlock()
    }
}
