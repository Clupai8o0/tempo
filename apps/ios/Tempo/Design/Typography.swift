import SwiftUI

/// The prototype's type scale. Every size follows Dynamic Type.
enum TextRole {
    /// The one line on the welcome page.
    case welcome
    /// Screen titles: "Morning, Maya".
    case hero
    /// A title on a poster card: "Upper A".
    case poster
    /// Sheet and block titles.
    case title
    /// Section heads: "This week".
    case section
    /// The sentence that opens Progress.
    case statement
    /// The one huge number on the summary.
    case giant
    /// Numbers in set rows and stats.
    case number
    /// Larger stats, such as minutes and volume.
    case stat
    case bodyStrong
    case body
    /// Rows, meta lines and labels.
    case small
    case smallStrong
    /// Units and chart labels.
    case caption
    /// Clocks.
    case mono

    var font: Font {
        switch self {
        case .welcome:
            return .custom(FontName.displayBold, size: 52, relativeTo: .largeTitle)
        case .hero:
            return .custom(FontName.displayBold, size: 44, relativeTo: .largeTitle)
        case .poster:
            return .custom(FontName.displayBold, size: 40, relativeTo: .largeTitle)
        case .title:
            return .custom(FontName.displayBold, size: 27, relativeTo: .title)
        case .section:
            return .custom(FontName.display, size: 21, relativeTo: .title3)
        case .statement:
            return .custom(FontName.display, size: 28, relativeTo: .title)
        case .giant:
            return .custom(FontName.displayBold, size: 100, relativeTo: .largeTitle)
        case .number:
            return .custom(FontName.displayBold, size: 21, relativeTo: .title3)
        case .stat:
            return .custom(FontName.displayBold, size: 30, relativeTo: .title)
        case .bodyStrong:
            return .custom(FontName.sansBold, size: 16, relativeTo: .body)
        case .body:
            return .custom(FontName.sans, size: 16, relativeTo: .body)
        case .small:
            return .custom(FontName.sans, size: 14, relativeTo: .subheadline)
        case .smallStrong:
            return .custom(FontName.sansBold, size: 14, relativeTo: .subheadline)
        case .caption:
            return .custom(FontName.sansMedium, size: 12, relativeTo: .caption)
        case .mono:
            return .custom(FontName.mono, size: 21, relativeTo: .title3)
        }
    }

    var tracking: CGFloat {
        switch self {
        case .welcome, .hero, .poster:
            return -0.8
        case .giant:
            return -3.4
        case .title, .statement, .stat:
            return -0.3
        default:
            return 0
        }
    }

    /// Extra room between words, for the display face only.
    var wordSpace: CGFloat {
        switch self {
        case .welcome, .hero, .poster:
            return 3
        case .title, .statement, .stat:
            return 1.8
        case .section, .number:
            return 1.4
        default:
            return 0
        }
    }

    /// Clash Display is drawn tight in the prototype; Geist keeps its own line height.
    var lineHeight: CGFloat? {
        switch self {
        case .welcome, .hero, .poster:
            return 0.98
        case .giant:
            return 0.86
        case .title:
            return 1.04
        case .statement:
            return 1.1
        default:
            return nil
        }
    }
}

enum FontName {
    static let display = "ClashDisplay-Medium"
    static let displayBold = "ClashDisplay-Semibold"
    static let sans = "Geist-Regular"
    static let sansMedium = "Geist-Medium"
    static let sansBold = "Geist-SemiBold"
    static let mono = "GeistMono-Medium"
}

private struct RoleModifier: ViewModifier {
    let role: TextRole

    func body(content: Content) -> some View {
        content
            .font(role.font)
            .tracking(role.tracking)
            .lineHeight(role.lineHeight.map { .multiple(factor: $0) })
    }
}

extension View {
    /// Sets the font, tracking and line height for a kind of text.
    func type(_ role: TextRole) -> some View {
        modifier(RoleModifier(role: role))
    }
}

/// Display text in Clash. Its word space is drawn very narrow, so this opens it a little, as the prototype does.
struct Heading: View {
    let text: String
    let role: TextRole

    init(_ text: String, _ role: TextRole) {
        self.text = text
        self.role = role
    }

    var body: some View {
        Text(spaced)
            .type(role)
    }

    private var spaced: AttributedString {
        var out = AttributedString()
        for (index, word) in text.split(separator: " ", omittingEmptySubsequences: false).enumerated() {
            if index > 0 {
                var space = AttributedString(" ")
                space.kern = role.tracking + role.wordSpace
                out += space
            }
            out += AttributedString(word)
        }
        return out
    }
}
