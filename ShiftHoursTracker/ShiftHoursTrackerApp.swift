import SwiftData
import SwiftUI

@main
struct ShiftHoursTrackerApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var proStore = ProStore()
    @StateObject private var account = AccountService()
    @StateObject private var router = LedgerRouter()
    @State private var signOutError = false
    @State private var confirmRecoverySignOut = false

    var body: some Scene {
        WindowGroup {
            Group {
                if let session = router.session, session.uid == account.user?.uid, session.isCurrent {
                    ContentView()
                        .modelContainer(session.container)
                        .defaultAppStorage(session.defaults)
                        .environment(\.ledgerSession, session)
                        .id(session.key)
                        .task(id: session.key) { session.queueSync() }
                } else if router.failed {
                    VStack(spacing: 16) {
                        ContentUnavailableView(
                            "Couldn’t Open Shift Log",
                            systemImage: "externaldrive.badge.exclamationmark",
                            description: Text("Couldn’t open this shift log. No records were erased.")
                        )
                        Button("Try again") { router.select(uid: account.user?.uid) }
                        if account.user != nil {
                            Button("Sign out", role: .destructive) { confirmRecoverySignOut = true }
                        } else if CloudSyncSettings.requested() {
                            Button("Use local storage on next launch") {
                                UserDefaults.standard.set(false, forKey: CloudSyncSettings.preference)
                            }
                            Text("Then close and reopen the app.")
                                .font(.footnote).foregroundStyle(.secondary)
                        }
                    }
                } else {
                    ProgressView("Opening your shift log…")
                }
            }
            .environmentObject(proStore)
            .environmentObject(account)
            .onOpenURL { account.handleURL($0) }
            .tint(TrackerTheme.accent)
            .task(id: account.user?.uid) { router.select(uid: account.user?.uid) }
            .task { await proStore.observeTransactions() }
            .onChange(of: scenePhase) { _, phase in
                if phase == .active {
                    Task { await proStore.refreshEntitlements(); await account.refreshUser() }
                    router.session?.queueSync()
                }
            }
            .confirmationDialog("Sign out of your account?", isPresented: $confirmRecoverySignOut) {
                Button("Sign out", role: .destructive) {
                    do { try account.signOut() } catch { signOutError = true }
                }
                Button("Cancel", role: .cancel) {}
            }
            .alert("Account", isPresented: $signOutError) {
                Button("OK", role: .cancel) {}
            }
        }
    }
}
