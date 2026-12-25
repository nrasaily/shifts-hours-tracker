import CloudKit
import SwiftUI

enum CloudSyncSettings {
    static let preference = "cloudSyncRequested"

    static var containerID: String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "ShiftCloudKitContainer") as? String,
              value.hasPrefix("iCloud."), !value.contains("$(") else { return nil }
        return value
    }

    // SwiftData selects the same default local store URL in both configurations.
    static func requested(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: preference) && containerID != nil
    }
}

struct CloudSyncSettingsView: View {
    @AppStorage(CloudSyncSettings.preference) private var requested = false
    @State private var status = "Checking iCloud availability…"
    @State private var available = false
    @State private var showRestart = false

    var body: some View {
        Section {
            Toggle("Sync shifts with iCloud", isOn: Binding(
                get: { requested },
                set: { value in requested = value; showRestart = true }
            ))
            .disabled(!requested && !available)
            Text(status).font(.footnote).foregroundStyle(.secondary)
            Text("Changes take effect the next time you open the app. Sync uses the Apple Account signed into iCloud on this device, independently of your app account.")
                .font(.footnote).foregroundStyle(.secondary)
            Text("Local shifts remain on this device after signing out of the app. Before switching iCloud accounts, turn sync off and reopen the app.")
                .font(.footnote).foregroundStyle(.secondary)
            if showRestart {
                Label("Close and reopen the app to apply this change.", systemImage: "arrow.clockwise")
                    .font(.footnote)
            }
        } header: {
            Text("iCloud")
        }
        .task {
            guard let id = CloudSyncSettings.containerID else {
                status = "iCloud sync requires developer configuration for this build."
                return
            }
            do {
                let accountStatus = try await CKContainer(identifier: id).accountStatus()
                available = accountStatus == .available
                switch accountStatus {
                case .available: status = "Your iCloud account is available."
                case .noAccount: status = "Sign into iCloud in Settings to enable sync."
                case .restricted: status = "iCloud access is restricted on this device."
                case .temporarilyUnavailable: status = "iCloud is temporarily unavailable. Try again later."
                case .couldNotDetermine: status = "Couldn’t determine iCloud availability."
                @unknown default: status = "Couldn’t determine iCloud availability."
                }
            } catch {
                status = "Couldn’t check iCloud availability. Try again later."
            }
        }
    }
}
