import SwiftUI

enum TrackerTheme {
    // Warm paper surfaces, charcoal type and a single cobalt accent.
    static let background = adaptive(0xF7F7F4, 0x10131C)
    static let surface = adaptive(0xFFFFFF, 0x1C2130)
    static let ink = adaptive(0x182137, 0xF2F3F7)
    static let muted = adaptive(0x59616D, 0xB0B8C7)
    static let accent = adaptive(0x214EBE, 0xA6BEFF)
    static let wash = adaptive(0xE8EEFF, 0x293858)
    // Solid action color has sufficient contrast with white in both appearances.
    static let cobalt = adaptive(0x214FC9, 0x305DD0)
    static let summary = LinearGradient(
        colors: [adaptive(0x16378F, 0x142D70), cobalt, adaptive(0x305DDA, 0x22449C)],
        startPoint: .bottomLeading, endPoint: .topTrailing
    )
    static let line = adaptive(0xE4E6ED, 0x32394A)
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
            .overlay(shape.strokeBorder(TrackerTheme.line))
    }

    func inputSurface(focused: Bool = false) -> some View {
        padding(.horizontal, 12)
            .frame(minHeight: 46)
            .padding(.vertical, 2)
            .background(TrackerTheme.background, in: RoundedRectangle(cornerRadius: 13))
            .overlay(RoundedRectangle(cornerRadius: 13)
                .strokeBorder(focused ? TrackerTheme.accent : TrackerTheme.line, lineWidth: focused ? 2 : 1)
                .allowsHitTesting(false))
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
        HStack(spacing: 8) {
            Image(systemName: icon).accessibilityHidden(true)
            Text(LocalizedStringKey(title))
        }
        .font(.headline)
        .multilineTextAlignment(.center)
        .padding(.horizontal, 8)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, minHeight: 50)
        .foregroundStyle(primary ? Color.white : TrackerTheme.accent)
        .background(primary ? TrackerTheme.cobalt : TrackerTheme.surface,
                    in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 16, style: .continuous)
            .strokeBorder(primary ? .clear : TrackerTheme.line))
        .contentShape(Rectangle())
    }
}

// The dial is decorative. Keep it out of layout and away from hit testing.
private struct DialBackdrop: View {
    var body: some View {
        Canvas { context, size in
            context.translateBy(x: size.width - 10, y: size.height * 0.54)
            for radius in [CGFloat(61), 99, 120] {
                let ring = Path(ellipseIn: CGRect(x: -radius, y: -radius, width: 2 * radius, height: 2 * radius))
                context.stroke(ring, with: .color(.white.opacity(0.11)), lineWidth: 1)
            }
            for index in 0..<60 {
                let major = index.isMultiple(of: 5)
                var tick = Path()
                tick.move(to: CGPoint(x: 0, y: -89))
                tick.addLine(to: CGPoint(x: 0, y: major ? -70 : -81))
                context.stroke(tick, with: .color(.white.opacity(major ? 0.18 : 0.12)),
                               style: StrokeStyle(lineWidth: major ? 3 : 1.5, lineCap: .round))
                context.rotate(by: .degrees(6))
            }
        }
        .accessibilityHidden(true)
        .allowsHitTesting(false)
    }
}

struct SummaryCard<Content: View>: View {
    @Environment(\.dynamicTypeSize) private var typeSize
    @Environment(\.colorSchemeContrast) private var contrast
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 10) { content }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, TrackerTheme.inset)
            .padding(.vertical, 18)
            .foregroundStyle(.white)
            .background {
                if !typeSize.isAccessibilitySize && contrast == .standard { DialBackdrop() }
            }
            .background(TrackerTheme.summary)
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
    }
}

struct SummaryTitle: View {
    let title: String
    let icon: String

    var body: some View {
        Label { Text(LocalizedStringKey(title)) } icon: { Image(systemName: icon) }
            .font(.subheadline.weight(.semibold))
            .accessibilityAddTraits(.isHeader)
    }
}

struct Money: View {
    let amount: Decimal
    @ScaledMetric(relativeTo: .largeTitle) private var size: CGFloat = 46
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
        .tint(TrackerTheme.accent)
        .scrollDismissesKeyboard(.interactively)
        .navigationTitle(Text(LocalizedStringKey(title)))
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(TrackerTheme.background, for: .navigationBar)
    }
}

struct SectionTitle: View {
    let title: String
    let icon: String

    var body: some View {
        HStack(spacing: 8) {
            Image(systemName: icon)
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(TrackerTheme.accent)
                .frame(width: 30, height: 30)
                .background(TrackerTheme.wash, in: Circle())
                .accessibilityHidden(true)
            Text(LocalizedStringKey(title)).foregroundStyle(TrackerTheme.ink)
        }
        .font(.headline)
        .accessibilityAddTraits(.isHeader)
    }
}

struct Note: View {
    let text: String
    var body: some View {
        Text(LocalizedStringKey(text)).font(.footnote).foregroundStyle(TrackerTheme.muted).fixedSize(horizontal: false, vertical: true)
    }
}

// Keep display units localized while calculations remain in whole minutes.
enum TrackerDuration {
    static func compact(_ minutes: Int) -> String { format(minutes, style: .abbreviated) }
    static func spoken(_ minutes: Int) -> String { format(minutes, style: .full) }
    static func paid(_ minutes: Int, spoken: Bool = false) -> String {
        String(format: NSLocalizedString("%@ paid", comment: "Paid duration"),
               spoken ? Self.spoken(minutes) : compact(minutes))
    }

    private static func format(_ minutes: Int, style: DateComponentsFormatter.UnitsStyle) -> String {
        let formatter = DateComponentsFormatter()
        formatter.allowedUnits = [.hour, .minute]
        formatter.unitsStyle = style
        formatter.zeroFormattingBehavior = .dropLeading
        return formatter.string(from: TimeInterval(minutes) * 60) ?? String(minutes)
    }
}
