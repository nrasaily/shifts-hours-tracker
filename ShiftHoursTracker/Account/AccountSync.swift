import FirebaseAuth
import FirebaseCore
import FirebaseFirestore
import Foundation
import SwiftData
import SwiftUI

enum AccountSyncFailure: LocalizedError {
    case invalidRecord, remoteMissing, versionChanged, retiring
    var errorDescription: String? {
        NSLocalizedString("Couldn’t sync. Your local shifts were kept. Try again.", comment: "Sync error")
    }
}

/// Wire timestamps are integer milliseconds to keep retries deterministic.
struct ShiftWire: Codable, Equatable {
    let revision: Int
    let operationID: String
    let deleted: Bool
    let startMS: Int?
    let endMS: Int?
    let breakMinutes: Int?
    let name: String?
    let rateCents: Int?
    let rateUpdatedMS: Int?

    static let fields: Set<String> = ["revision", "operationID", "deleted", "startMS",
                                     "endMS", "breakMinutes", "name", "rateCents", "rateUpdatedMS"]

    static func milliseconds(_ date: Date) throws -> Int {
        let value = (date.timeIntervalSince1970 * 1000).rounded()
        guard value.isFinite, abs(value) <= 253_402_300_799_999 else { throw AccountSyncFailure.invalidRecord }
        return Int(value)
    }

    init(entry: AccountShiftMetadata) throws {
        revision = entry.revision
        operationID = entry.operationID
        deleted = entry.deleted
        if deleted {
            startMS = nil; endMS = nil; breakMinutes = nil
            name = nil; rateCents = nil; rateUpdatedMS = nil
        } else {
            guard let row = entry.shift else { throw AccountSyncFailure.invalidRecord }
            startMS = try Self.milliseconds(row.start)
            endMS = try Self.milliseconds(row.end)
            breakMinutes = row.unpaidBreak
            name = row.shiftName
            rateCents = row.hourlyRateCents
            rateUpdatedMS = try row.rateUpdatedAt.map(Self.milliseconds)
        }
        try validate()
    }

    init(data: [String: Any]) throws {
        guard Set(data.keys) == Self.fields,
              let revision = data["revision"] as? Int, revision > 0,
              let operationID = data["operationID"] as? String,
              let deleted = data["deleted"] as? Bool else { throw AccountSyncFailure.invalidRecord }
        self.revision = revision; self.operationID = operationID; self.deleted = deleted
        func number(_ key: String) throws -> Int? {
            if data[key] is NSNull { return nil }
            guard let value = data[key] as? Int else { throw AccountSyncFailure.invalidRecord }
            return value
        }
        startMS = try number("startMS")
        endMS = try number("endMS")
        breakMinutes = try number("breakMinutes")
        rateCents = try number("rateCents")
        rateUpdatedMS = try number("rateUpdatedMS")
        if data["name"] is NSNull { name = nil }
        else if let value = data["name"] as? String { name = value }
        else { throw AccountSyncFailure.invalidRecord }
        try validate()
    }

    func validate() throws {
        guard (0...1_000_000_000).contains(revision), UUID(uuidString: operationID) != nil else { throw AccountSyncFailure.invalidRecord }
        if deleted {
            guard startMS == nil, endMS == nil, breakMinutes == nil, name == nil,
                  rateCents == nil, rateUpdatedMS == nil else { throw AccountSyncFailure.invalidRecord }
            return
        }
        let maximum = 253_402_300_799_999
        guard let startMS, let endMS, let breakMinutes,
              (-maximum...maximum).contains(startMS), (-maximum...maximum).contains(endMS),
              endMS - startMS >= 60_000, breakMinutes >= 0,
              breakMinutes <= (endMS - startMS) / 60_000,
              name.map({ $0.utf8.count <= 4096 }) ?? true,
              rateCents.map({ (0...999_999_999).contains($0) }) ?? true,
              rateUpdatedMS.map({ (-maximum...maximum).contains($0) }) ?? true
        else { throw AccountSyncFailure.invalidRecord }
    }

    func data(revision: Int) -> [String: Any] {
        ["revision": revision, "operationID": operationID, "deleted": deleted,
         "startMS": startMS.map { $0 as Any } ?? NSNull(),
         "endMS": endMS.map { $0 as Any } ?? NSNull(),
         "breakMinutes": breakMinutes.map { $0 as Any } ?? NSNull(),
         "name": name.map { $0 as Any } ?? NSNull(),
         "rateCents": rateCents.map { $0 as Any } ?? NSNull(),
         "rateUpdatedMS": rateUpdatedMS.map { $0 as Any } ?? NSNull()]
    }

    func samePayload(as other: ShiftWire) -> Bool {
        deleted == other.deleted && startMS == other.startMS && endMS == other.endMS &&
        breakMinutes == other.breakMinutes && name == other.name && rateCents == other.rateCents &&
        rateUpdatedMS == other.rateUpdatedMS
    }

    var summary: String {
        if deleted { return NSLocalizedString("Deleted shift", comment: "Conflict review") }
        guard let startMS, let endMS else { return NSLocalizedString("Shift", comment: "Conflict review") }
        let start = Date(timeIntervalSince1970: Double(startMS) / 1000)
        let end = Date(timeIntervalSince1970: Double(endMS) / 1000)
        let rate = rateCents.map { (Decimal($0) / 100).formatted(.currency(code: "USD")) } ?? "—"
        return [name ?? NSLocalizedString("Shift", comment: "Conflict review"),
                "\(start.formatted(date: .abbreviated, time: .shortened)) – \(end.formatted(date: .abbreviated, time: .shortened))",
                "\(breakMinutes ?? 0) min · \(rate)/h"].joined(separator: "\n")
    }
}

struct LedgerConflict: Identifiable {
    let id: String
    let local: ShiftWire
    let remote: ShiftWire
}

@MainActor enum AccountCloud {
    private static var configured: Firestore?

    static func database() -> Firestore {
        if let configured { return configured }
        let db = Firestore.firestore()
        let settings = FirestoreSettings()
        // SwiftData is the durable per-account offline store. Never read a
        // shared Firestore disk cache or enqueue unguarded offline writes.
        settings.cacheSettings = MemoryCacheSettings(garbageCollectorSettings: MemoryLRUGCSettings())
        db.settings = settings
        configured = db
        return db
    }

    static func collection(_ db: Firestore, uid: String) -> CollectionReference {
        db.collection("shiftTrackerUsers").document(uid).collection("shifts")
    }

    static func retirement(_ db: Firestore, uid: String) -> DocumentReference {
        db.collection("shiftTrackerRetirements").document(uid)
    }

    static func validID(_ value: String) -> Bool {
        UUID(uuidString: value) != nil ||
            value.range(of: #"^legacy-[0-9a-f]{64}-[0-9]{1,10}$"#, options: .regularExpression) != nil
    }

    /// Compare-and-set transaction. A crash after a successful upload is safe:
    /// the same operation ID is recognized on the next attempt.
    static func upload(_ wire: ShiftWire, to document: DocumentReference, db: Firestore) async throws -> Int {
        let expected = wire.revision
        let op = wire.operationID
        let payload = wire.data(revision: expected + 1)
        return try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<Int, Error>) in
            db.runTransaction(with: nil, block: { transaction, errorPointer in
                do {
                    let snapshot = try transaction.getDocument(document)
                    if snapshot.exists {
                        guard let data = snapshot.data(),
                              let revision = data["revision"] as? Int else { throw AccountSyncFailure.invalidRecord }
                        if data["operationID"] as? String == op {
                            let existing = try ShiftWire(data: data)
                            guard existing.samePayload(as: wire) else { throw AccountSyncFailure.versionChanged }
                            return NSNumber(value: revision)
                        }
                        guard expected == revision else { throw AccountSyncFailure.versionChanged }
                    } else {
                        guard expected == 0 else { throw AccountSyncFailure.remoteMissing }
                    }
                    transaction.setData(payload, forDocument: document)
                    return NSNumber(value: expected + 1)
                } catch {
                    errorPointer?.pointee = error as NSError
                    return nil
                }
            }, completion: { result, error in
                if let error { continuation.resume(throwing: error) }
                else if let number = result as? NSNumber { continuation.resume(returning: number.intValue) }
                else { continuation.resume(throwing: AccountSyncFailure.invalidRecord) }
            })
        }
    }

    /// Run only after explicit account-deletion confirmation and reauthentication.
    /// The owner-only retirement marker blocks every device from writing again.
    /// If deletion fails, the auth account still exists and the user can retry.
    static func purgeForDeletion(uid: String) async throws {
        guard Auth.auth().currentUser?.uid == uid else { throw LedgerFailure.identityChanged }
        let db = database()
        try await retirement(db, uid: uid).setData(["retiring": true])
        while true {
            guard Auth.auth().currentUser?.uid == uid else { throw LedgerFailure.identityChanged }
            let page = try await collection(db, uid: uid).limit(to: 200).getDocuments(source: .server)
            if page.documents.isEmpty { break }
            let batch = db.batch()
            for doc in page.documents { batch.deleteDocument(doc.reference) }
            try await batch.commit()
        }
    }
}

@MainActor extension LedgerSession {
    func setSyncEnabled(_ enabled: Bool) {
        guard uid != nil, isCurrent, !isSyncing else { return }
        syncEnabled = enabled
        defaults.set(enabled, forKey: "accountSyncEnabled")
        syncMessage = enabled ? "Ready to sync." : "Cloud sync is off."
        if enabled { queueSync() } else { syncTask?.cancel() }
    }

    func queueSync() {
        guard uid != nil, isCurrent, syncEnabled, !isSyncing else { return }
        syncTask?.cancel()
        syncTask = Task { @MainActor [weak self] in
            do { try await Task.sleep(for: .milliseconds(500)) } catch { return }
            await self?.syncNow()
        }
    }

    func refreshSyncCounts() {
        guard uid != nil else { return }
        do {
            let entries = try container.mainContext.fetch(FetchDescriptor<AccountShiftMetadata>())
            pendingCount = entries.filter(\.dirty).count
            conflicts = try entries.filter(\.conflict).map { entry in
                guard let data = entry.remoteConflict else { throw AccountSyncFailure.invalidRecord }
                return LedgerConflict(id: entry.recordID, local: try ShiftWire(entry: entry),
                                      remote: try JSONDecoder().decode(ShiftWire.self, from: data))
            }
        } catch {
            syncMessage = "Couldn’t sync. Your local shifts were kept. Try again."
        }
    }

    func syncNow() async {
        guard let uid, syncEnabled, isCurrent, !isSyncing else { return }
        isSyncing = true
        syncMessage = "Synchronizing…"
        let context = container.mainContext
        defer { isSyncing = false; refreshSyncCounts() }
        do {
            try requireCurrent(context)
            let db = AccountCloud.database()
            let collection = AccountCloud.collection(db, uid: uid)
            let marker = try await AccountCloud.retirement(db, uid: uid).getDocument(source: .server)
            try requireCurrent(context)
            guard !marker.exists, !Task.isCancelled else { throw AccountSyncFailure.retiring }
            let result = try await collection.getDocuments(source: .server)
            try requireCurrent(context)
            try Task.checkCancellation()
            // Validate the entire remote snapshot first. A missing document never
            // means a local shift should be deleted.
            var remote: [String: ShiftWire] = [:]
            for doc in result.documents {
                guard AccountCloud.validID(doc.documentID) else { throw AccountSyncFailure.invalidRecord }
                remote[doc.documentID] = try ShiftWire(data: doc.data())
            }
            var entries: [String: AccountShiftMetadata] = [:]
            for item in try context.fetch(FetchDescriptor<AccountShiftMetadata>()) {
                guard AccountCloud.validID(item.recordID), entries[item.recordID] == nil else {
                    throw AccountSyncFailure.invalidRecord
                }
                entries[item.recordID] = item
            }
            // A local record already confirmed on the server must not silently
            // reappear if an administrator removed a document.
            for item in entries.values where item.revision > 0 && remote[item.recordID] == nil {
                throw AccountSyncFailure.remoteMissing
            }
            for (id, wire) in remote {
                if let item = entries[id] {
                    let current = try ShiftWire(entry: item)
                    if item.dirty {
                        if wire.operationID == item.operationID && wire.samePayload(as: current) {
                            try apply(wire, to: item, context: context)
                        } else if item.revision == 0 && wire.samePayload(as: current) {
                            // Identical deterministic legacy import on a second device.
                            try apply(wire, to: item, context: context)
                        } else if wire.revision != item.revision {
                            item.conflict = true
                            item.remoteConflict = try JSONEncoder().encode(wire)
                        }
                    } else if wire.revision > item.revision {
                        try apply(wire, to: item, context: context)
                    } else if wire.revision < item.revision || wire.operationID != item.operationID || !wire.samePayload(as: current) {
                        throw AccountSyncFailure.versionChanged
                    }
                } else {
                    let item = AccountShiftMetadata(recordID: id, shift: nil)
                    context.insert(item)
                    entries[id] = item
                    try apply(wire, to: item, context: context)
                }
            }
            try context.save()
            for item in entries.values.filter({ $0.dirty && !$0.conflict }) {
                try requireCurrent(context)
                try Task.checkCancellation()
                let wire = try ShiftWire(entry: item)
                let version = try await AccountCloud.upload(wire, to: collection.document(item.recordID), db: db)
                try requireCurrent(context)
                try Task.checkCancellation()
                item.revision = version
                item.dirty = false
                try context.save()
            }
            refreshSyncCounts()
            lastSync = .now
            defaults.set(lastSync, forKey: "accountLastSync")
            syncMessage = conflicts.isEmpty ? "Sync complete." : "Review conflicting shifts."
        } catch {
            context.rollback()
            if isCurrent { syncMessage = "Couldn’t sync. Your local shifts were kept. Try again." }
        }
    }

    private func apply(_ wire: ShiftWire, to item: AccountShiftMetadata, context: ModelContext) throws {
        try wire.validate()
        if wire.deleted {
            if let shift = item.shift { item.shift = nil; context.delete(shift) }
        } else {
            guard let startMS = wire.startMS, let endMS = wire.endMS, let unpaid = wire.breakMinutes else {
                throw AccountSyncFailure.invalidRecord
            }
            let start = Date(timeIntervalSince1970: Double(startMS) / 1000)
            let end = Date(timeIntervalSince1970: Double(endMS) / 1000)
            let shift = item.shift ?? Shift(start: start, end: end, unpaidBreak: unpaid)
            if item.shift == nil { context.insert(shift); item.shift = shift }
            shift.start = start; shift.end = end; shift.unpaidBreak = unpaid
            shift.shiftName = wire.name; shift.hourlyRateCents = wire.rateCents
            shift.rateUpdatedAt = wire.rateUpdatedMS.map { Date(timeIntervalSince1970: Double($0) / 1000) }
        }
        item.revision = wire.revision
        item.operationID = wire.operationID
        item.deleted = wire.deleted
        item.dirty = false
        item.conflict = false
        item.remoteConflict = nil
    }

    /// Preserve both candidate versions until the user chooses.
    func resolve(_ id: String, keepLocal: Bool) throws {
        let context = container.mainContext
        try requireWritable(context)
        guard let item = try context.fetch(FetchDescriptor<AccountShiftMetadata>())
            .first(where: { $0.recordID == id && $0.conflict }),
              let data = item.remoteConflict else { throw AccountSyncFailure.invalidRecord }
        let remote = try JSONDecoder().decode(ShiftWire.self, from: data)
        do {
            let prior = try JSONEncoder().encode(ShiftWire(entry: item))
            context.insert(LedgerConflictArchive(recordID: id, local: prior, remote: data, keptLocal: keepLocal))
            if keepLocal {
                item.revision = remote.revision
                item.conflict = false
                item.remoteConflict = nil
                item.changed(deleted: item.deleted)
            } else {
                try apply(remote, to: item, context: context)
            }
            try context.save()
            refreshSyncCounts()
            queueSync()
        } catch { context.rollback(); throw error }
    }
}
