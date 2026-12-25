import SwiftUI

struct ProUpgradeView: View {
    @EnvironmentObject private var store: ProStore
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        NavigationStack {
            SheetPage(title: "Shift & Hours Pro") {
                SummaryCard {
                    SummaryTitle(title: "Lifetime access", icon: "sparkles")
                    Text("Shift & Hours Pro")
                        .font(.largeTitle.bold())
                    Text("Unlock the tools for planning pay periods and reporting your hours.")
                        .font(.subheadline)
                }

                VStack(alignment: .leading, spacing: 18) {
                    feature("Recurring pay periods", detail: "Browse weekly and two-week schedules.", icon: "repeat")
                    feature("Quick Pay & overtime", detail: "Estimate pay without logging shifts.", icon: "bolt")
                    feature("CSV export", detail: "Save a report of your selected period.", icon: "square.and.arrow.up")
                }
                .panel()

                if store.isPro {
                    Label("Pro is unlocked", systemImage: "checkmark.seal.fill")
                        .font(.headline)
                        .foregroundStyle(TrackerTheme.accent)
                        .panel()
                } else if let product = store.product {
                    Button {
                        Task { await store.purchase() }
                    } label: {
                        Text("Unlock Pro · \(product.displayPrice)")
                            .font(.headline)
                            .frame(maxWidth: .infinity, minHeight: 52)
                            .foregroundStyle(.white)
                            .background(TrackerTheme.cobalt, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
                    }
                    .buttonStyle(PressStyle())
                    .disabled(store.isBusy)
                    Text("One payment. No subscription.")
                        .font(.footnote).foregroundStyle(TrackerTheme.muted)
                } else {
                    Button("Retry loading price") { Task { await store.loadProduct() } }
                        .buttonStyle(.bordered)
                }

                Button("Restore Purchases") { Task { await store.restore() } }
                    .frame(minHeight: 44)
                    .disabled(store.isBusy)
                if store.isBusy { ProgressView() }
                if let message = store.message {
                    Text(message).font(.footnote).foregroundStyle(TrackerTheme.muted)
                        .accessibilityAddTraits(.updatesFrequently)
                }
                Text("Shift logging, weekly totals and reminders remain available for free.")
                    .font(.footnote).foregroundStyle(TrackerTheme.muted)
            }
            .toolbar {
                ToolbarItem(placement: .cancellationAction) { Button("Close") { dismiss() } }
            }
            .task { await store.loadProduct() }
            .onChange(of: store.isPro) { _, unlocked in
                if unlocked { dismiss() }
            }
        }
    }

    private func feature(_ title: String, detail: String, icon: String) -> some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: icon)
                .foregroundStyle(TrackerTheme.accent)
                .frame(width: 38, height: 38)
                .background(TrackerTheme.wash, in: RoundedRectangle(cornerRadius: 12))
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(LocalizedStringKey(title)).font(.headline)
                Text(LocalizedStringKey(detail)).font(.subheadline).foregroundStyle(TrackerTheme.muted)
            }
        }
        .accessibilityElement(children: .combine)
    }
}
