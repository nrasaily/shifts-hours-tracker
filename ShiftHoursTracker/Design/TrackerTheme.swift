import SwiftUI

enum TrackerTheme {
    // Warm paper surfaces, charcoal type and a single cobalt accent.
    static let background = adaptive(0xF6F5F1, 0x15171C)
    static let surface = adaptive(0xFFFFFF, 0x22252D)
    static let ink = adaptive(0x20252D, 0xF2F3F7)
    static let muted = adaptive(0x59616D, 0xB0B8C7)
    static let accent = adaptive(0x244FBD, 0x9CB8FF)
    static let wash = adaptive(0xE8EEFF, 0x293858)
    // Solid action color has sufficient contrast with white in both appearances.
    static let teal = Color(red: 0.14, green: 0.31, blue: 0.74)
    static let mint = accent
    static let inset: CGFloat = 20
    static let radius: CGFloat = 20

    private static func adaptive(_ light: Int, _ dark: Int) -> Color {
        Color(uiColor: UIColor { traits in
            let rgb = traits.userInterfaceStyle == .dark ? dark : light
            return UIColor(red: CGFloat(rgb >> 16) / 255,
                           green: CGFloat((rgb >> 8) & 255) / 255,
                           blue: CGFloat(rgb & 255) / 255, alpha: 1)
        })
    }
}

extension View {
    func panel(padding: CGFloat = TrackerTheme.inset) -> some View {
        let shape = RoundedRectangle(cornerRadius: TrackerTheme.radius, style: .continuous)
        return self.padding(padding)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(TrackerTheme.surface, in: shape)
            .overlay(shape.strokeBorder(TrackerTheme.muted.opacity(0.13)))
    }

    func inputSurface() -> some View {
        padding(.horizontal, 12)
            .frame(minHeight: 46)
            .padding(.vertical, 2)
            .background(TrackerTheme.background, in: RoundedRectangle(cornerRadius: 13))
    }

    func dashboardRow() -> some View {
        listRowInsets(EdgeInsets(top: 6, leading: TrackerTheme.inset, bottom: 6, trailing: TrackerTheme.inset))
            .listRowSeparator(.hidden)
            .listRowBackground(Color.clear)
    }
}

struct PressStyle: ButtonStyle {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.isEnabled) private var enabled

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .opacity(!enabled ? 0.45 : configuration.isPressed ? 0.72 : 1)
            .scaleEffect(configuration.isPressed && !reduceMotion ? 0.975 : 1)
            .animation(reduceMotion ? nil : .easeOut(duration: 0.14), value: configuration.isPressed)
    }
}

struct ActionLabel: View {
    let title: String
    let icon: String
    var primary = false

    var body: some View {
        Label(title, systemImage: icon)
            .font(.headline)
            .multilineTextAlignment(.center)
            .padding(.horizontal, 8)
            .padding(.vertical, 10)
            .frame(maxWidth: .infinity, minHeight: 50)
            .foregroundStyle(primary ? Color.white : TrackerTheme.accent)
            .background(primary ? TrackerTheme.teal : TrackerTheme.surface, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
                .strokeBorder(primary ? .clear : TrackerTheme.muted.opacity(0.22)))
            .contentShape(Rectangle())
    }
}

struct SummaryCard<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(22)
            .foregroundStyle(TrackerTheme.ink)
            .background(TrackerTheme.surface, in: RoundedRectangle(cornerRadius: 24, style: .continuous))
            .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous)
                .strokeBorder(TrackerTheme.muted.opacity(0.15)))
    }
}

struct Money: View {
    let amount: Decimal
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 50
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(amount, format: .currency(code: "USD"))
            .font(.system(size: size, weight: .bold, design: .default))
            .monospacedDigit()
            .minimumScaleFactor(0.3)
            .lineLimit(1)
            .contentTransition(reduceMotion ? .identity : .numericText())
            .animation(reduceMotion ? nil : .easeOut(duration: 0.22), value: amount)
    }
}

struct SheetPage<Content: View>: View {
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 16) { content }
                .padding(TrackerTheme.inset)
                .frame(maxWidth: 650)
                .frame(maxWidth: .infinity)
        }
        .background(TrackerTheme.background)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(TrackerTheme.background, for: .navigationBar)
    }
}

struct SectionTitle: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon).foregroundStyle(TrackerTheme.accent).accessibilityHidden(true)
            Text(title).foregroundStyle(TrackerTheme.ink)
        }
        .font(.headline)
        .accessibilityAddTraits(.isHeader)
    }
}

struct Note: View {
    let text: String
    var body: some View {
        Text(text).font(.footnote).foregroundStyle(TrackerTheme.muted).fixedSize(horizontal: false, vertical: true)
    }
}
