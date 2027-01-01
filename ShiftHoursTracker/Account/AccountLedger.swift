import CryptoKit
import FirebaseAuth
import FirebaseCore
import Foundation
import SwiftData
import SwiftUI

// This model exists ONLY in per-account stores. Shift and the original guest schema
// are unchanged. A tombstone survives deletion of its associated Shift.
@Model final class AccountShiftMetadata {
    var recordID: String = UUID().uuidString.lowercased()
    var revision: Int = 0
    var operationID: String = UUID().uuidString.lowercased()
    var dirty: Bool = true
    var deleted: Bool = false
    var conflict: Bool = false
    var remoteConflict: Data? = nil
    var shift: Shift?

    init(recordID: String = UUID().uuidString.lowercased(), shift: Shift?) {
        self.recordID = recordID
        self.shift = shift
    }

    func changed(deleted: Bool = false) {
        self.deleted = deleted
        dirty = true
        operationID = UUID().uuidString.lowercased()
        // A conflicting remote version must still be explicitly resolved.
    }
}

@Model final class LegacyImportReceipt {
    var copiedCount: Int = 0
    var completedAt: Date = Date.now
    init(copiedCount: Int) { self.copiedCount = copiedCount }
}

@Model final class LedgerConflictArchive {
    var recordID: String = ""
    var local: Data = Data()
    var remote: Data = Data()
    var keptLocal: Bool = false
    var resolvedAt: Date = Date.now
    init(recordID: String, local: Data, remote: Data, keptLocal: Bool) {
        self.recordID = recordID; self.local = local; self.remote = remote
        self.keptLocal = keptLocal
    }
}

enum LedgerFailure: LocalizedError {
    case identityChanged, unableToOpen, importClaimed, inconsistentMetadata, syncing
    var errorDescription: String? {
        switch self {
        case .identityChanged: return NSLocalizedString("Your account changed. Reopen the shift log.", comment: "Storage")
        case .unableToOpen: return NSLocalizedString("Couldn’t open this shift log. No records were erased.", comment: "Storage")
        case .importClaimed: return NSLocalizedString("The original log is reserved for another account.", comment: "Storage")
        case .inconsistentMetadata: return NSLocalizedString("Shift metadata needs attention. No records were erased.", comment: "Storage")
        case .syncing: return NSLocalizedString("Sync is in progress. Try again shortly.", comment: "Storage")
        }
    }
}

struct LegacyShiftValue: Codable {
    let start: Date
    let end: Date
    let unpaidBreak: Int
    let shiftName: String?
    let hourlyRateCents: Int?
    let rateUpdatedAt: Date?
    init(_ row: Shift) {
        start = row.start
        end = row.end
        unpaidBreak = row.unpaidBreak
        shiftName = row.shiftName
        hourlyRateCents = row.hourlyRateCents
        rateUpdatedAt = row.rateUpdatedAt
    }

    func digest() throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.sortedKeys]
        let data = try encoder.encode(self)
        return SHA256.hash(data: data).map { String(format: "%02x", $0) }.joined()
    }
}

struct LegacyImportClaim: Codable {
    let owner: String
    let completed: Bool
}

@MainActor final class LedgerSession: ObservableObject {
    let uid: String?
    let key: String
    let legacyGuest: Bool
    let container: ModelContainer
    let defaults: UserDefaults
    let directory: URL
    @Published private(set) var importMessage: String?
    @Published private(set) var canImportLegacy = false
    @Published var isSyncing = false
    @Published var syncEnabled = false
    @Published var syncMessage = "Cloud sync is off."
    @Published var lastSync: Date?
    @Published var conflicts: [LedgerConflict] = []
    @Published var pendingCount = 0
    var syncTask: Task<Void, Never>?
    private(set) var active = true

    init(uid: String?, key: String, legacyGuest: Bool, container: ModelContainer,
         defaults: UserDefaults, directory: URL) {
        self.uid = uid
        self.key = key
        self.legacyGuest = legacyGuest
        self.container = container
        self.defaults = defaults
        self.directory = directory
        refreshImportAvailability()
        syncEnabled = uid != nil && defaults.bool(forKey: "accountSyncEnabled")
        lastSync = defaults.object(forKey: "accountLastSync") as? Date
        syncMessage = syncEnabled ? "Ready to sync." : "Cloud sync is off."
        if uid != nil { refreshSyncCounts() }
    }

    var isCurrent: Bool {
        guard active else { return false }
        let actual = FirebaseApp.app() == nil ? nil : Auth.auth().currentUser?.uid
        guard actual == uid else { return false }
        if let uid {
            guard let project = FirebaseApp.app()?.options.projectID else { return false }
            return key == LedgerRouter.scopeKey(project: project, uid: uid)
        }
        return true
    }

    func deactivate() {
        active = false
        syncTask?.cancel()
    }

    func requireCurrent(_ context: ModelContext? = nil) throws {
        guard isCurrent else { throw LedgerFailure.identityChanged }
        if let context, context.container !== container { throw LedgerFailure.identityChanged }
    }

    func requireWritable(_ context: ModelContext) throws {
        try requireCurrent(context)
        guard !isSyncing else { throw LedgerFailure.syncing }
    }

    // All changes and metadata are saved by the caller in one ModelContext transaction.
    func markChanged(_ shift: Shift, in context: ModelContext) throws {
        try requireWritable(context)
        guard uid != nil else { return }
        let entries = try context.fetch(FetchDescriptor<AccountShiftMetadata>())
        let matches = entries.filter { $0.shift === shift }
        guard matches.count <= 1 else { throw LedgerFailure.inconsistentMetadata }
        if let entry = matches.first {
            entry.changed()
        } else {
            context.insert(AccountShiftMetadata(shift: shift))
        }
    }

    func markDeleted(_ shift: Shift, in context: ModelContext) throws {
        try requireWritable(context)
        guard uid != nil else { return }
        let entries = try context.fetch(FetchDescriptor<AccountShiftMetadata>())
        let matches = entries.filter { $0.shift === shift }
        guard matches.count == 1, let entry = matches.first else {
            throw LedgerFailure.inconsistentMetadata
        }
        entry.changed(deleted: true)
        entry.shift = nil
    }

    private var claimURL: URL { directory.appendingPathComponent("legacy-import-claim.json") }

    private func readClaim() throws -> LegacyImportClaim? {
        guard FileManager.default.fileExists(atPath: claimURL.path) else { return nil }
        return try JSONDecoder().decode(LegacyImportClaim.self, from: Data(contentsOf: claimURL))
    }

    private func writeClaim(_ claim: LegacyImportClaim) throws {
        try JSONEncoder().encode(claim).write(to: claimURL, options: .atomic)
    }

    func refreshImportAvailability() {
        guard uid != nil else { canImportLegacy = false; return }
        do {
            let claim = try readClaim()
            canImportLegacy = claim == nil || (claim?.owner == key && claim?.completed == false)
        } catch {
            // Corrupt ownership information is never treated as permission to copy.
            canImportLegacy = false
        }
    }

    /// The user must explicitly confirm this copy in the account screen. The
    /// original default store and its records are never deleted or modified.
    func importLegacy() throws {
        let target = container.mainContext
        try requireWritable(target)
        guard uid != nil, canImportLegacy else { throw LedgerFailure.importClaimed }
        let oldClaim = try readClaim()
        guard oldClaim == nil || oldClaim?.owner == key else { throw LedgerFailure.importClaimed }
        // Reserve the source before modifying the target. If the app exits,
        // only this same account may retry.
        try writeClaim(LegacyImportClaim(owner: key, completed: false))
        do {
            let existing = try target.fetch(FetchDescriptor<LegacyImportReceipt>())
            if existing.isEmpty {
                let rows = try LedgerRouter.readLegacy()
                var counts: [String: Int] = [:]
                var ids = Set(try target.fetch(FetchDescriptor<AccountShiftMetadata>()).map(\.recordID))
                var copied = 0
                let originalDefault = ShiftRateRules.cents(from: UserDefaults.standard.string(forKey: "hourlyRateUSD") ?? "")
                for row in rows {
                    let digest = try row.digest()
                    let occurrence = counts[digest, default: 0]
                    counts[digest] = occurrence + 1
                    // Stable ID across identical legacy exports, preserving
                    // duplicate shifts through an occurrence suffix.
                    let id = "legacy-" + digest + "-" + String(occurrence)
                    guard ids.insert(id).inserted else { continue }
                    let copy = Shift(start: row.start, end: row.end, unpaidBreak: row.unpaidBreak)
                    copy.shiftName = row.shiftName
                    // Preserve the prior effective estimate for older records without a saved rate.
                    copy.hourlyRateCents = row.hourlyRateCents ?? originalDefault
                    copy.rateUpdatedAt = row.rateUpdatedAt
                    target.insert(copy)
                    target.insert(AccountShiftMetadata(recordID: id, shift: copy))
                    copied += 1
                }
                target.insert(LegacyImportReceipt(copiedCount: copied))
                try target.save()
            }
            // Preserve the account's explicit preferences; only copy absent keys.
            for name in LedgerRouter.preferenceKeys {
                if defaults.object(forKey: name) == nil,
                   let value = UserDefaults.standard.object(forKey: name) {
                    defaults.set(value, forKey: name)
                }
            }
            // The receipt was saved with the copies. A repeat after an interrupted
            // final step completes the claim without duplicating any records.
            try writeClaim(LegacyImportClaim(owner: key, completed: true))
            importMessage = "Original shifts copied. The original log is retained."
            refreshImportAvailability()
            refreshSyncCounts()
            queueSync()
        } catch {
            target.rollback()
            refreshImportAvailability()
            throw error
        }
    }
}

private struct LedgerSessionKey: EnvironmentKey {
    static let defaultValue: LedgerSession? = nil
}

extension EnvironmentValues {
    var ledgerSession: LedgerSession? {
        get { self[LedgerSessionKey.self] }
        set { self[LedgerSessionKey.self] = newValue }
    }
}

@MainActor final class LedgerRouter: ObservableObject {
    @Published private(set) var session: LedgerSession?
    @Published private(set) var failed = false

    static let preferenceKeys = ["hourlyRateUSD", "recurringDays", "recurringAnchorDay",
                                 "payPeriodMode", ShiftReminderDefaults.enabled,
                                 ShiftReminderDefaults.weekdayMask, ShiftReminderDefaults.minuteOfDay]

    static func scopeKey(project: String, uid: String) -> String {
        SHA256.hash(data: Data((project + "\u{0}" + uid).utf8))
            .map { String(format: "%02x", $0) }.joined()
    }

    static func openLegacy() throws -> ModelContainer {
        // Preserve the exact previous store configuration and model schema.
        let cloud: ModelConfiguration.CloudKitDatabase
        if CloudSyncSettings.activeAtLaunch, let id = CloudSyncSettings.containerID {
            cloud = .private(id)
        } else {
            cloud = .none
        }
        return try ModelContainer(for: Shift.self, configurations: ModelConfiguration(cloudKitDatabase: cloud))
    }

    static func readLegacy() throws -> [LegacyShiftValue] {
        let schema = Schema([Shift.self])
        let originalURL = ModelConfiguration(cloudKitDatabase: .none).url
        guard FileManager.default.fileExists(atPath: originalURL.path) else { return [] }
        let config = ModelConfiguration(schema: schema, url: originalURL, allowsSave: false,
                                        cloudKitDatabase: .none)
        let original = try ModelContainer(for: schema, configurations: [config])
        let source = ModelContext(original)
        return try source.fetch(FetchDescriptor<Shift>()).map(LegacyShiftValue.init)
    }

    func select(uid: String?) {
        if let session, session.uid == uid, session.isCurrent { return }
        session?.deactivate()
        session = nil
        failed = false
        do {
            let support = try FileManager.default.url(for: .applicationSupportDirectory,
                                                     in: .userDomainMask, appropriateFor: nil, create: true)
            let directory = support.appendingPathComponent("PrivateShiftLedgers", isDirectory: true)
            try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)
            if let uid {
                guard let project = FirebaseApp.app()?.options.projectID,
                      Auth.auth().currentUser?.uid == uid else { throw LedgerFailure.identityChanged }
                let key = Self.scopeKey(project: project, uid: uid)
                let folder = directory.appendingPathComponent(key, isDirectory: true)
                try FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
                guard let defaults = UserDefaults(suiteName: "com.shiftandhours.ledger." + key) else {
                    throw LedgerFailure.unableToOpen
                }
                let schema = Schema([Shift.self, AccountShiftMetadata.self, LegacyImportReceipt.self, LedgerConflictArchive.self])
                let config = ModelConfiguration(schema: schema, url: folder.appendingPathComponent("shifts.store"),
                                                cloudKitDatabase: .none)
                let container = try ModelContainer(for: schema, configurations: [config])
                session = LedgerSession(uid: uid, key: key, legacyGuest: false, container: container,
                                        defaults: defaults, directory: directory)
            } else {
                let claim = directory.appendingPathComponent("legacy-import-claim.json")
                if FileManager.default.fileExists(atPath: claim.path) {
                    let owner = try JSONDecoder().decode(LegacyImportClaim.self, from: Data(contentsOf: claim))
                    if owner.completed {
                        // After an explicit copy, keep the legacy backup unavailable
                        // to signed-out users; new guest work uses a different store.
                        guard let defaults = UserDefaults(suiteName: "com.shiftandhours.ledger.guest.v2") else {
                            throw LedgerFailure.unableToOpen
                        }
                        let config = ModelConfiguration(url: directory.appendingPathComponent("guest.store"),
                                                        cloudKitDatabase: .none)
                        let container = try ModelContainer(for: Shift.self, configurations: config)
                        session = LedgerSession(uid: nil, key: "guest-v2", legacyGuest: false,
                                                container: container, defaults: defaults, directory: directory)
                        return
                    }
                }
                session = LedgerSession(uid: nil, key: "legacy-guest", legacyGuest: true,
                                        container: try Self.openLegacy(), defaults: .standard, directory: directory)
            }
        } catch {
            // Fail closed; never substitute a different account's store.
            failed = true
        }
    }
}
