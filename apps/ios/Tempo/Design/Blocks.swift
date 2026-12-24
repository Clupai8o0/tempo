import SwiftUI

/// A solid accent panel, such as today's session. Give it a height; art sits behind the text.
struct FieldCard<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette

    var body: some View {
        content
            .foregroundStyle(palette.onAccent)
            .background(palette.accent)
            .clipShape(.rect(cornerRadius: Metrics.radiusCard))
    }
}

struct Card<Content: View>: View {
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette

    var body: some View {
        content
            .padding(20)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surface, in: .rect(cornerRadius: Metrics.radiusCard))
    }
}

struct SectionHead: View {
    let title: String
    var trailing: String?
    @Environment(\.palette) private var palette

    init(_ title: String, trailing: String? = nil) {
        self.title = title
        self.trailing = trailing
    }

    var body: some View {
        HStack(alignment: .firstTextBaseline, spacing: 12) {
            Heading(title, .section)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: 0)
            if let trailing {
                Text(trailing)
                    .type(.small)
                    .foregroundStyle(palette.muted)
            }
        }
        .padding(.top, 44)
        .padding(.bottom, 18)
    }
}

/// The small label over a form control.
struct FieldLabel: View {
    let title: String
    @Environment(\.palette) private var palette

    init(_ title: String) {
        self.title = title
    }

    var body: some View {
        Text(title)
            .type(.smallStrong)
            .foregroundStyle(palette.muted)
            .padding(.top, 28)
            .padding(.bottom, 12)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// What sits at the left of a row: an icon tile or a move's pictogram.
struct RowTile: View {
    enum Content {
        case icon(String), thumb(String)
        #if FOOD_AI
        /// A meal's own photo, or the meal icon when it is gone.
        case photo(String)
        #endif
    }

    let content: Content
    var active = false
    @Environment(\.palette) private var palette

    var body: some View {
        ZStack {
            switch content {
            case .icon(let name):
                Icon(name, size: 22)
                    .foregroundStyle(active ? palette.onAccent : palette.text)
            case .thumb(let slug):
                Thumb(slug: slug)
                    .padding(5)
            #if FOOD_AI
            case .photo(let id):
                MealPhoto(id: id, longest: 160)
            #endif
            }
        }
        .frame(width: 52, height: 52)
        .background(active ? palette.accent : palette.surface2, in: .rect(cornerRadius: 14))
    }
}

/// Two things next to each other, or on top of each other once the text is very large.
struct SideBySide<Content: View>: View {
    var spacing: CGFloat = 10
    @ViewBuilder let content: Content
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        let layout = typeSize < .accessibility1 ? AnyLayout(HStackLayout(spacing: spacing)) : AnyLayout(VStackLayout(spacing: spacing))
        layout {
            content
        }
    }
}

/// A list row: tile, title, note and something at the end.
struct Row<Trailing: View>: View {
    let tile: RowTile.Content?
    let title: String
    var note: String?
    var strike = false
    @ViewBuilder let trailing: Trailing
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        HStack(spacing: 14) {
            // At the largest sizes the words need the room more than the picture does.
            if let tile, typeSize < .accessibility3 {
                RowTile(content: tile)
            }
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .type(.bodyStrong)
                    .strikethrough(strike)
                    .foregroundStyle(strike ? palette.muted : palette.text)
                if let note {
                    Text(note)
                        .type(.small)
                        .foregroundStyle(palette.muted)
                }
            }
            .multilineTextAlignment(.leading)
            Spacer(minLength: 8)
            trailing
        }
        .frame(minHeight: 60)
        .contentShape(.rect)
    }
}

extension Row where Trailing == RowChevron {
    init(tile: RowTile.Content?, title: String, note: String? = nil) {
        self.init(tile: tile, title: title, note: note, strike: false) {
            RowChevron()
        }
    }
}

struct RowChevron: View {
    @Environment(\.palette) private var palette

    var body: some View {
        Icon("chevron", size: 18)
            .foregroundStyle(palette.muted)
    }
}

/// A round milestone or notice mark.
struct Medal: View {
    let icon: String
    var earned = true
    var size: CGFloat = 76
    @Environment(\.palette) private var palette

    var body: some View {
        Icon(icon, size: size * 0.4)
            .foregroundStyle(earned ? palette.onAccent : palette.muted)
            .frame(width: size, height: size)
            .background(earned ? palette.accent : palette.surface2, in: .circle)
    }
}

/// "2 of 3 this week": one pill per session in the goal.
struct GoalPills: View {
    let done: Int
    let goal: Int
    var paused = false
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 6) {
            ForEach(0..<max(goal, 1), id: \.self) { index in
                Capsule()
                    .fill(index < done && !paused ? palette.accent : palette.surface2)
                    .frame(width: goal > 5 ? 14 : 22, height: 40)
            }
        }
        .accessibilityHidden(true)
    }
}

/// Monday to Sunday: which days were trained.
struct WeekStrip: View {
    let trained: [Bool]
    /// 0 is Monday.
    let today: Int
    @Environment(\.palette) private var palette
    private static let letters = ["M", "T", "W", "T", "F", "S", "S"]
    private static let names = ["Monday", "Tuesday", "Wednesday", "Thursday", "Friday", "Saturday", "Sunday"]

    var body: some View {
        HStack(spacing: 8) {
            ForEach(0..<7, id: \.self) { day in
                VStack(spacing: 8) {
                    RoundedRectangle(cornerRadius: Metrics.radiusSmall)
                        .fill(fill(day))
                        .frame(height: 40)
                        .overlay {
                            if day == today && !trained[day] {
                                RoundedRectangle(cornerRadius: Metrics.radiusSmall).strokeBorder(palette.accent, lineWidth: 2)
                            }
                        }
                    Text(Self.letters[day])
                        .type(.caption)
                        .foregroundStyle(day == today ? palette.text : palette.muted)
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(Self.names[day])
                .accessibilityValue(trained[day] ? "Trained" : "Not trained")
            }
        }
    }

    private func fill(_ day: Int) -> Color {
        guard trained[day] else {
            return palette.surface
        }
        return day == today ? palette.accent : palette.text
    }
}

/// The bold title that opens each tab, with the logo and the person's picture above it.
struct ScreenHeader: View {
    let title: String
    var note: String?
    var avatar: String?
    var name = ""
    var openProfile: (() -> Void)?
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack {
                Icon("logo", size: 26)
                    .foregroundStyle(palette.accent)
                Spacer()
                if let avatar {
                    Button {
                        openProfile?()
                    } label: {
                        Avatar(avatar: avatar, name: name)
                    }
                    .buttonStyle(.press)
                    .accessibilityLabel("Your profile")
                }
            }
            .frame(minHeight: 48)
            .padding(.bottom, 22)
            Heading(title, .hero)
                .accessibilityAddTraits(.isHeader)
            if let note {
                Text(note)
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 12)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.bottom, 28)
    }
}

/// The scrolling page every tab and pushed screen is built on.
struct Page<Content: View>: View {
    var bottom: CGFloat = Metrics.dockClearance
    @ViewBuilder let content: Content
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                content
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metrics.gutter)
            .padding(.top, 8)
            .padding(.bottom, bottom)
        }
        .scrollIndicators(.hidden)
        .scrollDismissesKeyboard(.immediately)
        .background(palette.bg)
    }
}

/// The top row of a screen opened from another: a back button and nothing else.
struct BackBar: View {
    var icon = "back"
    var label = "Back"
    let action: () -> Void

    var body: some View {
        IconButton(icon, label: label, action: action)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.bottom, 22)
    }
}

/// A short message that drops in from the top and leaves by itself.
struct Toast: Equatable, Identifiable {
    let id = UUID()
    var icon = "check"
    let title: String
    var note: String?
    /// Shows a button, for example "Undo".
    var actionTitle: String?

    static func == (a: Toast, b: Toast) -> Bool {
        a.id == b.id
    }
}

struct ToastView: View {
    let toast: Toast
    let act: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 12) {
            Icon(toast.icon, size: 20)
                .foregroundStyle(palette.accent)
                .frame(width: 38, height: 38)
                .background(palette.bg, in: .circle)
            VStack(alignment: .leading, spacing: 1) {
                Text(toast.title)
                    .type(.smallStrong)
                if let note = toast.note {
                    Text(note)
                        .type(.caption)
                        .opacity(0.78)
                }
            }
            if let title = toast.actionTitle {
                Button(action: act) {
                    Text(title)
                        .type(.smallStrong)
                        .underline()
                        .frame(minWidth: Metrics.tap, minHeight: Metrics.tap)
                }
                .buttonStyle(.press)
            }
        }
        .foregroundStyle(palette.bg)
        .padding(.leading, 8)
        .padding(.trailing, toast.actionTitle == nil ? 20 : 12)
        .padding(.vertical, 8)
        .background(palette.text, in: .capsule)
        .accessibilityElement(children: .combine)
    }
}
