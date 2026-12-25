/// One theme's colours as 0xRRGGBB, copied from the approved prototype. The app turns them into `Color`s;
/// they live here so a test can hold every theme to its contrast limits.
public struct ThemePalette: Sendable, Hashable, Identifiable {
    public let id: String
    public let name: String
    public let note: String
    public let bg, surface, surface2, surface3: UInt32
    public let text, text2, muted: UInt32
    public let accent, accent2, onAccent: UInt32
    public let success, danger: UInt32
    public let isDark: Bool

    /// Line art is black ink; on a dark canvas it is drawn in the text colour instead.
    public var ink: UInt32 { isDark ? text : 0x141413 }

    /// The working muscle on an exercise picture, on top of a body in `ink`. It is the accent, except where
    /// the accent is the ink itself (Chalk) and would disappear.
    public var muscle: UInt32 { accent == ink ? 0xffffff : accent }

    /// All seven themes, in the order the pickers show them.
    public static let all: [ThemePalette] = [
        dark("sunset", "Sunset", "Tempo classic", 0x0c0b0a, 0x171513, 0x211e1b, 0x2e2a26, 0xf6f2ec, 0xcfc8bf, 0x968e84, 0xff7a17, 0xffc285, 0x160b02),
        dark("bloom", "Bloom", "Hot coral", 0x100a0c, 0x1b1316, 0x261b1f, 0x33262b, 0xf9f1f3, 0xd6c8cc, 0x9c8b90, 0xff6d94, 0xffc9a8, 0x1c050c),
        dark("tide", "Tide", "Deep water", 0x080c12, 0x10161f, 0x18202c, 0x232d3c, 0xf0f4fa, 0xc4cdd9, 0x8692a3, 0x4db8ff, 0xb3e5ff, 0x03121f),
        dark("grove", "Grove", "Moss and lime", 0x0a0c09, 0x131711, 0x1c2219, 0x283023, 0xf3f6ee, 0xc9d1c1, 0x8b9683, 0xb4ee5a, 0xe6f9bf, 0x0d1703),
        dark("aurora", "Aurora", "Violet night", 0x0b0a12, 0x15131e, 0x1e1b2b, 0x2a263a, 0xf4f2fb, 0xcbc6da, 0x918ba7, 0xab94ff, 0x6ee7d0, 0x0e0722),
        light("dawn", "Dawn", "Warm paper", 0xf6f0e8, 0xece4d9, 0xe2d8cb, 0xd3c7b8, 0x1d1612, 0x40352e, 0x64574e, 0xc43d1a, 0xe8935a, 0xfff5ec),
        light("chalk", "Chalk", "Ink on paper", 0xf2f1ed, 0xe7e6e1, 0xdcdbd5, 0xcccbc4, 0x141413, 0x3a3a37, 0x5f5f5a, 0x141413, 0x8a8a84, 0xf2f1ed),
    ]

    /// The theme with this id, or Sunset.
    public static func named(_ id: String?) -> ThemePalette {
        all.first { $0.id == id } ?? all[0]
    }

    private static func dark(
        _ id: String, _ name: String, _ note: String, _ bg: UInt32, _ surface: UInt32, _ surface2: UInt32, _ surface3: UInt32,
        _ text: UInt32, _ text2: UInt32, _ muted: UInt32, _ accent: UInt32, _ accent2: UInt32, _ onAccent: UInt32
    ) -> ThemePalette {
        ThemePalette(
            id: id, name: name, note: note, bg: bg, surface: surface, surface2: surface2, surface3: surface3,
            text: text, text2: text2, muted: muted, accent: accent, accent2: accent2, onAccent: onAccent,
            success: 0x7bd88f, danger: 0xff6b5e, isDark: true
        )
    }

    private static func light(
        _ id: String, _ name: String, _ note: String, _ bg: UInt32, _ surface: UInt32, _ surface2: UInt32, _ surface3: UInt32,
        _ text: UInt32, _ text2: UInt32, _ muted: UInt32, _ accent: UInt32, _ accent2: UInt32, _ onAccent: UInt32
    ) -> ThemePalette {
        ThemePalette(
            id: id, name: name, note: note, bg: bg, surface: surface, surface2: surface2, surface3: surface3,
            text: text, text2: text2, muted: muted, accent: accent, accent2: accent2, onAccent: onAccent,
            success: 0x2f7d46, danger: 0xb3261e, isDark: false
        )
    }
}
