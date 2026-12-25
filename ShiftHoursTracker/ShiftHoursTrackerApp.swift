import SwiftData
import SwiftUI

@main
struct ShiftHoursTrackerApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @StateObject private var proStore = ProStore()
    @StateObject private var account = AccountService()
    private let container: ModelContainer?

    init() {
        do {
            let cloudDatabase: ModelConfiguration.CloudKitDatabase
            if CloudSyncSettings.activeAtLaunch, let id = CloudSyncSettings.containerID {
                cloudDatabase = .private(id)
            } else {
                cloudDatabase = .none
            }
            let config = ModelConfiguration(cloudKitDatabase: cloudDatabase)
            container = try ModelContainer(for: Shift.self, configurations: config)
        } catch {
            container = nil
        }
    }

    var body: some Scene {
        WindowGroup {
            if let container {
                ContentView()
                    .modelContainer(container)
                    .environmentObject(proStore)
                    .environmentObject(account)
                    .onOpenURL { account.handleURL($0) }
                    .tint(TrackerTheme.accent)
                    .task { await proStore.observeTransactions() }
                    .onChange(of: scenePhase) { _, phase in
                        if phase == .active { Task { await proStore.refreshEntitlements() } }
                    }
            } else {
                VStack(spacing: 16) {
                    ContentUnavailableView(
                        "Couldn’t Open Shift Log",
                        systemImage: "externaldrive.badge.exclamationmark",
                        description: Text("Close and reopen the app to try again. No shifts were erased.")
                    )
                    if CloudSyncSettings.requested() {
                        Button("Use local storage on next launch") {
                            UserDefaults.standard.set(false, forKey: CloudSyncSettings.preference)
                        }
                        Text("Then close and reopen the app.")
                            .font(.footnote).foregroundStyle(.secondary)
                    }
                }
            }
        }
    }
}
