import CloudKit
import SwiftUI

enum CloudSyncSettings {
    static let preference = "cloudSyncRequested"

    static var containerID: String? {
        guard let value = Bundle.main.object(forInfoDictionaryKey: "ShiftCloudKitContainer") as? String,
              value.hasPrefix("iCloud."), !value.contains("$(") else { return nil }
        return value
    }

    // Capture the configuration used by the current app session.
    static let activeAtLaunch = requested()

    // SwiftData selects the same default local store URL in both configurations.
    static func requested(defaults: UserDefaults = .standard) -> Bool {
        defaults.bool(forKey: preference) && containerID != nil
    }
}

struct CloudSyncSettingsView: View {
    @AppStorage(CloudSyncSettings.preference) private var requested = false
    @State private var status = "Checking iCloud availability…"
    @State private var available = false
    private var showRestart: Bool { requested != CloudSyncSettings.activeAtLaunch }

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            SectionTitle(title: "iCloud sync", icon: "icloud")
            Toggle(isOn: Binding(
                get: { requested },
                set: { requested = $0 }
            )) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("Sync shifts with iCloud").font(.subheadline.weight(.semibold))
                    Text("Private to your iCloud account")
                        .font(.footnote).foregroundStyle(TrackerTheme.muted)
                }
            }
            .tint(TrackerTheme.cobalt)
            .disabled(!requested && !available)
            Label { Text(LocalizedStringKey(status)) } icon: { Image(systemName: available ? "checkmark.icloud" : "info.circle") }
                .font(.footnote)
                .foregroundStyle(TrackerTheme.muted)
                .fixedSize(horizontal: false, vertical: true)
            Divider()
            Note(text: "iCloud uses the Apple Account signed into this device, independently of your app account. Changes take effect after reopening the app.")
            Note(text: "Before switching iCloud accounts on a shared device, turn sync off and reopen the app.")
            if showRestart {
                Label("Close and reopen the app to apply this change.", systemImage: "arrow.clockwise")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(TrackerTheme.accent)
            }
        }
        .foregroundStyle(TrackerTheme.ink)
        .panel()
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
