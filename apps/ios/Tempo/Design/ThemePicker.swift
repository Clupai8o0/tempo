import SwiftUI
import TempoCore

/// The row of theme tiles, each drawn in its own colours.
struct ThemePicker: View {
    @Binding var selected: String
    @Environment(\.palette) private var palette

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 10) {
                ForEach(ThemePalette.all) { theme in
                    tile(theme)
                }
            }
            .padding(.horizontal, Metrics.gutter)
            .padding(.vertical, 6)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Metrics.gutter)
    }

    private func tile(_ theme: ThemePalette) -> some View {
        let colors = Palette(theme)
        let on = theme.id == selected
        return Button {
            Haptics.tick()
            selected = theme.id
        } label: {
            VStack(alignment: .leading, spacing: 0) {
                Circle()
                    .fill(colors.accent)
                    .frame(width: 30, height: 30)
                Spacer(minLength: 8)
                Text(theme.name)
                    .type(.smallStrong)
                Text(theme.note)
                    .font(.custom(FontName.sans, size: 11, relativeTo: .caption2))
                    .foregroundStyle(colors.muted)
            }
            .foregroundStyle(colors.text)
            .padding(12)
            .frame(width: 100, height: 116, alignment: .leading)
            .background(colors.bg, in: .rect(cornerRadius: Metrics.radius))
            .overlay {
                RoundedRectangle(cornerRadius: Metrics.radius)
                    .strokeBorder(on ? palette.text : colors.text.opacity(0.16), lineWidth: on ? 2 : 1)
            }
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .dynamicTypeSize(...DynamicTypeSize.xLarge)
        .accessibilityLabel("\(theme.name), \(theme.note)")
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}
