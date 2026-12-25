import Foundation
import Testing
@testable import TempoCore

@Suite("Theme palettes")
struct ThemePaletteTests {
    static func luminance(_ hex: UInt32) -> Double {
        let parts = [16, 8, 0].map { shift -> Double in
            let c = Double((hex >> UInt32(shift)) & 0xff) / 255
            return c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
        }
        return 0.2126 * parts[0] + 0.7152 * parts[1] + 0.0722 * parts[2]
    }

    static func contrast(_ a: UInt32, _ b: UInt32) -> Double {
        let (x, y) = (luminance(a), luminance(b))
        return (max(x, y) + 0.05) / (min(x, y) + 0.05)
    }

    @Test("Seven themes with unique ids; an unknown id falls back to Sunset")
    func list() {
        #expect(ThemePalette.all.count == 7)
        #expect(Set(ThemePalette.all.map(\.id)).count == 7)
        #expect(ThemePalette.named("nope").id == "sunset")
        #expect(ThemePalette.named("chalk").id == "chalk")
    }

    @Test("The working muscle is the accent and never the colour of the body", arguments: ThemePalette.all)
    func muscle(_ p: ThemePalette) {
        #expect(p.muscle != p.ink)
        #expect(p.muscle == (p.id == "chalk" ? 0xffffff : p.accent))
        #expect(Self.contrast(p.ink, p.surface) >= 7, "\(p.id): the body on its tile")
    }

    /// WCAG AA: 4.5 to 1 for text, 3 to 1 for icons, controls and large type.
    @Test("Every theme keeps its text readable", arguments: ThemePalette.all)
    func readable(_ p: ThemePalette) {
        for (label, back) in [("bg", p.bg), ("surface", p.surface), ("surface2", p.surface2)] {
            #expect(Self.contrast(p.text, back) >= 7, "\(p.id): text on \(label)")
            #expect(Self.contrast(p.text2, back) >= 4.5, "\(p.id): text2 on \(label)")
            #expect(Self.contrast(p.muted, back) >= 4.5, "\(p.id): muted on \(label)")
            #expect(Self.contrast(p.accent, back) >= 3, "\(p.id): accent on \(label)")
            #expect(Self.contrast(p.danger, back) >= 4.5, "\(p.id): danger on \(label)")
        }
        #expect(Self.contrast(p.onAccent, p.accent) >= 4.5, "\(p.id): text on the accent")
        #expect(Self.contrast(p.text, p.surface3) >= 7, "\(p.id): text on surface3")
        #expect(Self.contrast(p.bg, p.text) >= 7, "\(p.id): a selected chip")
    }
}
