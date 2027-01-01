import SwiftUI

struct AccountSyncView: View {
    @ObservedObject var ledger: LedgerSession
    @State private var showConflicts = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "Account sync", icon: "arrow.triangle.2.circlepath")
            Toggle("Sync shifts to this account", isOn: Binding(
                get: { ledger.syncEnabled }, set: ledger.setSyncEnabled
            ))
            .tint(TrackerTheme.cobalt)
            .disabled(ledger.isSyncing)
            Note(text: "Use the same app account on both iPhones. Local changes are retained offline; no guest shifts are uploaded automatically.")
            Label {
                Text(LocalizedStringKey(ledger.syncMessage))
            } icon: {
                Image(systemName: ledger.isSyncing ? "arrow.triangle.2.circlepath" : "info.circle")
            }
            .font(.footnote)
            if let date = ledger.lastSync {
                Text(date, format: .dateTime.year().month().day().hour().minute())
                    .font(.caption)
                    .foregroundStyle(TrackerTheme.muted)
            }
            if ledger.pendingCount > 0 {
                LabeledContent("Pending changes", value: ledger.pendingCount.formatted())
                    .font(.subheadline)
            }
            if ledger.isSyncing { ProgressView() }
            Button("Sync now") { Task { await ledger.syncNow() } }
                .buttonStyle(.borderedProminent)
                .tint(TrackerTheme.cobalt)
                .disabled(!ledger.syncEnabled || ledger.isSyncing)
            if !ledger.conflicts.isEmpty {
                Button("Review conflicting shifts") { showConflicts = true }
                    .disabled(ledger.isSyncing)
            }
        }
        .panel()
        .sheet(isPresented: $showConflicts) { ConflictReviewView(ledger: ledger) }
    }
}

private struct ConflictReviewView: View {
    @ObservedObject var ledger: LedgerSession
    @Environment(\.dismiss) private var dismiss
    @State private var pending: LedgerConflict?
    @State private var useLocal = true
    @State private var failed = false

    var body: some View {
        NavigationStack {
            List {
                if ledger.conflicts.isEmpty {
                    Text("No conflicting shifts.")
                }
                ForEach(ledger.conflicts) { conflict in
                    Section {
                        Text("On this device").font(.headline)
                        Text(verbatim: conflict.local.summary)
                        Text("In your account cloud").font(.headline)
                        Text(verbatim: conflict.remote.summary)
                        Button("Keep this device’s version") { useLocal = true; pending = conflict }
                        Button("Use cloud version") { useLocal = false; pending = conflict }
                    }
                }
            }
            .navigationTitle("Review conflicting shifts")
            .toolbar { ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } } }
            .confirmationDialog("Apply selected version?", isPresented: Binding(
                get: { pending != nil }, set: { if !$0 { pending = nil } }
            ), titleVisibility: .visible) {
                Button("Apply") {
                    if let pending {
                        do { try ledger.resolve(pending.id, keepLocal: useLocal) }
                        catch { failed = true }
                    }
                    pending = nil
                }
                Button("Cancel", role: .cancel) { pending = nil }
            } message: {
                Text("Review both versions first. The unselected version will no longer be the active shift.")
            }
            .alert("Couldn’t sync. Your local shifts were kept. Try again.", isPresented: $failed) {
                Button("OK", role: .cancel) {}
            }
        }
    }
}
