import Foundation

enum DevicePatchService {
    private struct CachedReceipt {
        let receipt: PatchTransactionReceipt?
    }

    private enum ReceiptCache {
        static let lock = NSLock()
        static var entries: [UUID: CachedReceipt] = [:]

        static func lookup(_ projectID: UUID, loader: () -> PatchTransactionReceipt?) -> PatchTransactionReceipt? {
            lock.lock()
            if let cached = entries[projectID] {
                lock.unlock()
                return cached.receipt
            }
            lock.unlock()

            let loaded = loader()
            lock.lock()
            let result = entries[projectID]?.receipt ?? loaded
            if entries[projectID] == nil {
                entries[projectID] = CachedReceipt(receipt: loaded)
            }
            lock.unlock()
            return result
        }

        static func invalidate(projectID: UUID?) {
            lock.lock()
            if let projectID {
                entries.removeValue(forKey: projectID)
            } else {
                entries.removeAll()
            }
            lock.unlock()
        }

        static func warm(projectIDs: [UUID], backupRoot: URL) {
            lock.lock()
            let missing = projectIDs.filter { entries[$0] == nil }
            lock.unlock()
            guard !missing.isEmpty else { return }

            var batch: [UUID: CachedReceipt] = [:]
            for id in missing {
                batch[id] = CachedReceipt(
                    receipt: PatchTransaction.latestReceipt(projectID: id, backupRoot: backupRoot)
                )
            }

            lock.lock()
            for (id, entry) in batch where entries[id] == nil {
                entries[id] = entry
            }
            lock.unlock()
        }
    }

    static func invalidateReceiptCache(for projectID: UUID? = nil) {
        ReceiptCache.invalidate(projectID: projectID)
    }

    static func preloadReceipts(for projectIDs: [UUID]) {
        guard let backupRoot = try? PatchProjectLibrary.backupRootURL() else { return }
        ReceiptCache.warm(projectIDs: projectIDs, backupRoot: backupRoot)
    }

    static func apply(project: PatchProject) throws -> PatchTransactionReceipt {
        defer { ReceiptCache.invalidate(projectID: project.id) }
        let bundleIDs = orderedBundleIdentifiers(in: project)
        return try withResolvedContainers(bundleIDs: bundleIDs) { roots in
            try PatchTransaction.apply(
                project: project,
                backupRoot: try PatchProjectLibrary.backupRootURL(),
                containerResolver: { bundleID in
                    guard let root = roots[bundleID] else {
                        throw PatchPackageError.targetAppUnavailable(bundleID)
                    }
                    return root
                }
            )
        }
    }

    static func inspectRestore(receipt: PatchTransactionReceipt) throws -> PatchRestoreInspection {
        let bundleIDs = try PatchTransaction.requiredBundleIdentifiers(for: receipt)
        return try withResolvedContainers(bundleIDs: bundleIDs) { roots in
            try PatchTransaction.inspectRestore(
                receipt: receipt,
                containerResolver: { bundleID in
                    guard let root = roots[bundleID] else {
                        throw PatchPackageError.targetAppUnavailable(bundleID)
                    }
                    return root
                }
            )
        }
    }

    static func restore(
        receipt: PatchTransactionReceipt,
        allowChangedTargets: Bool = false
    ) throws {
        defer { ReceiptCache.invalidate(projectID: receipt.projectID) }
        let bundleIDs = try PatchTransaction.requiredBundleIdentifiers(for: receipt)
        try withResolvedContainers(bundleIDs: bundleIDs) { roots in
            try PatchTransaction.restore(
                receipt: receipt,
                allowChangedTargets: allowChangedTargets,
                containerResolver: { bundleID in
                    guard let root = roots[bundleID] else {
                        throw PatchPackageError.targetAppUnavailable(bundleID)
                    }
                    return root
                }
            )
        }
    }

    static func resetToAppliedState(
        receipt: PatchTransactionReceipt,
        project: PatchProject
    ) throws {
        defer { ReceiptCache.invalidate(projectID: project.id) }
        let bundleIDs = try PatchTransaction.requiredBundleIdentifiers(for: receipt)
        try withResolvedContainers(bundleIDs: bundleIDs) { roots in
            try PatchTransaction.resetToAppliedState(
                receipt: receipt,
                fallbackProject: project,
                containerResolver: { bundleID in
                    guard let root = roots[bundleID] else {
                        throw PatchPackageError.targetAppUnavailable(bundleID)
                    }
                    return root
                }
            )
        }
    }

    static func latestReceipt(projectID: UUID) -> PatchTransactionReceipt? {
        ReceiptCache.lookup(projectID) {
            guard let backupRoot = try? PatchProjectLibrary.backupRootURL() else { return nil }
            return PatchTransaction.latestReceipt(projectID: projectID, backupRoot: backupRoot)
        }
    }

    private static func orderedBundleIdentifiers(in project: PatchProject) -> [String] {
        project.allBundleIdentifiers
    }

    private static func withResolvedContainers<T>(
        bundleIDs: [String],
        operation: ([String: URL]) throws -> T
    ) throws -> T {
        var roots: [String: URL] = [:]

        for bundleID in bundleIDs {
            guard let path = ContainerStore.resolveAppContainerPath(bundleID: bundleID),
                  ContainerStore.isApplicationContainerPath(path) else {
                if LegacyIOS14To16ContainerAccess.isLegacyIOSRange,
                   let deniedDetail = LegacyIOS14To16ContainerAccess.diagnoseUnavailableTarget(bundleID: bundleID) {
                    throw PatchPackageError.targetAppAccessDenied(bundleID, deniedDetail)
                }
                throw PatchPackageError.targetAppUnavailable(bundleID)
            }
            if ExploitSupportPolicy.worseQueryAvailable {
                WQBridgeGrant(path)
            }
            roots[bundleID] = PatchPathValidator.canonicalFileURL(URL(fileURLWithPath: path, isDirectory: true))
        }
        return try operation(roots)
    }
}
