import SwiftUI

enum TrackerTheme {
    static let background = adaptive(0xF2F6F8, 0x09141F)
    static let surface = adaptive(0xFFFFFF, 0x142534)
    static let ink = adaptive(0x102840, 0xEDF6FC)
    static let muted = adaptive(0x526779, 0xA9BFCD)
    static let accent = adaptive(0x006F69, 0x77E6CF)
    static let wash = adaptive(0xDDF6EF, 0x193E40)
    static let teal = Color(red: 0, green: 0.43, blue: 0.41)
    static let mint = Color(red: 0.55, green: 0.96, blue: 0.84)
    static let gradient = LinearGradient(
        colors: [Color(red: 0.055, green: 0.13, blue: 0.24),
                 Color(red: 0.06, green: 0.23, blue: 0.33),
                 Color(red: 0.01, green: 0.35, blue: 0.36)],
        startPoint: .topLeading, endPoint: .bottomTrailing
    )
    static let inset: CGFloat = 18
    static let radius: CGFloat = 22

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
            .overlay(shape.strokeBorder(TrackerTheme.muted.opacity(0.11)))
            .shadow(color: .black.opacity(0.035), radius: 7, y: 3)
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
            .background(primary ? TrackerTheme.teal : TrackerTheme.wash, in: RoundedRectangle(cornerRadius: 16))
            .contentShape(Rectangle())
    }
}

struct SummaryCard<Content: View>: View {
    @ViewBuilder let content: Content
    var body: some View {
        VStack(alignment: .leading, spacing: 12) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(20)
            .foregroundStyle(.white)
            .background {
                TrackerTheme.gradient.overlay(alignment: .topTrailing) {
                    // Fine arcs echo the dial of a clock.
                    Canvas { context, size in
                        let center = CGPoint(x: size.width + 8, y: -12)
                        for radius in stride(from: 46.0, through: 178.0, by: 10.0) {
                            let rect = CGRect(x: center.x - radius, y: center.y - radius,
                                              width: 2 * radius, height: 2 * radius)
                            context.stroke(Path(ellipseIn: rect), with: .color(TrackerTheme.mint.opacity(0.12)))
                        }
                    }
                    .accessibilityHidden(true)
                }
            }
            .clipShape(RoundedRectangle(cornerRadius: 26, style: .continuous))
            .shadow(color: .black.opacity(0.09), radius: 9, y: 5)
    }
}

struct Money: View {
    let amount: Decimal
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 42
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        Text(amount, format: .currency(code: "USD"))
            .font(.system(size: size, weight: .bold, design: .rounded))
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
