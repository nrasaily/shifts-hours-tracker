import SwiftData
import SwiftUI

@main
struct ShiftHoursTrackerApp: App {
    @StateObject private var proStore = ProStore()
    private let container: ModelContainer?

    init() {
        do {
            let config = ModelConfiguration(cloudKitDatabase: .none)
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
                    .tint(TrackerTheme.accent)
                    .task { await proStore.observeTransactions() }
            } else {
                ContentUnavailableView(
                    "Couldn’t Open Shift Log",
                    systemImage: "externaldrive.badge.exclamationmark",
                    description: Text("Close and reopen the app to try again. No shifts were erased.")
                )
            }
        }
    }
}
