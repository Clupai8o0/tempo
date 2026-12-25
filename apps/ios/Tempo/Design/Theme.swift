import SwiftUI
import TempoCore

/// A theme's colours, ready to draw with. Read it with `@Environment(\.palette)`; never use raw colours in a screen.
struct Palette: Equatable {
    let id: String
    let bg: Color
    private(set) var surface: Color
    let surface2, surface3: Color
    let text, text2, muted: Color
    let accent, accent2, onAccent: Color
    let success, danger, ink, muscle: Color
    let isDark: Bool

    init(_ p: ThemePalette) {
        id = p.id
        bg = Color(hex: p.bg)
        surface = Color(hex: p.surface)
        surface2 = Color(hex: p.surface2)
        surface3 = Color(hex: p.surface3)
        text = Color(hex: p.text)
        text2 = Color(hex: p.text2)
        muted = Color(hex: p.muted)
        accent = Color(hex: p.accent)
        accent2 = Color(hex: p.accent2)
        onAccent = Color(hex: p.onAccent)
        success = Color(hex: p.success)
        danger = Color(hex: p.danger)
        ink = Color(hex: p.ink)
        muscle = Color(hex: p.muscle)
        isDark = p.isDark
    }

    /// For controls inside a sheet or card, which is itself `surface`: one shade up, so they still stand out.
    var raised: Palette {
        var lifted = self
        lifted.surface = surface2
        return lifted
    }

    static func named(_ id: String?) -> Palette {
        Palette(ThemePalette.named(id))
    }

    /// Bars and marks that are not the current one: the text colour, mostly faded into the canvas.
    var quietMark: Color { text.mix(with: bg, by: 0.7) }
}

extension Color {
    init(hex: UInt32) {
        self.init(
            .sRGB,
            red: Double((hex >> 16) & 0xff) / 255,
            green: Double((hex >> 8) & 0xff) / 255,
            blue: Double(hex & 0xff) / 255,
            opacity: 1
        )
    }
}

extension EnvironmentValues {
    @Entry var palette = Palette.named("sunset")
    /// True when Calm motion is on in You, or iOS asks for reduced motion: fades stay, movement goes.
    @Entry var calm = false
}

/// Spacing and corner sizes from the prototype.
enum Metrics {
    static let gutter: CGFloat = 20
    static let radiusSmall: CGFloat = 12
    static let radius: CGFloat = 18
    static let radiusLarge: CGFloat = 22
    static let radiusCard: CGFloat = 28
    static let tap: CGFloat = 44
    static let dock: CGFloat = 64
    /// Space a tab screen leaves under its last row so the dock never covers it.
    static let dockClearance: CGFloat = 124
}

private struct ThemedModifier: ViewModifier {
    let palette: Palette
    let calmPreference: Bool
    let largeText: Bool
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @Environment(\.dynamicTypeSize) private var systemSize

    func body(content: Content) -> some View {
        content
            .environment(\.palette, palette)
            .environment(\.calm, calmPreference || reduceMotion)
            .environment(\.dynamicTypeSize, largeText ? systemSize.larger(by: 2) : systemSize)
            .foregroundStyle(palette.text)
            .tint(palette.accent)
            .preferredColorScheme(palette.isDark ? .dark : .light)
    }
}

extension View {
    /// Applies a theme and the person's comfort settings to everything inside. Sheets need it again,
    /// because they are presented outside this view's hierarchy.
    func themed(_ palette: Palette, calm: Bool, largeText: Bool) -> some View {
        modifier(ThemedModifier(palette: palette, calmPreference: calm, largeText: largeText))
    }
}

extension DynamicTypeSize {
    /// A few steps up, stopping at the largest size.
    func larger(by steps: Int) -> DynamicTypeSize {
        let sizes = DynamicTypeSize.allCases
        guard let index = sizes.firstIndex(of: self) else {
            return self
        }
        return sizes[min(index + steps, sizes.count - 1)]
    }
}
