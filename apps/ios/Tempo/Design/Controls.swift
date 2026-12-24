import SwiftUI

/// The pill button. `accent` is the one main action on a screen.
struct TButton: View {
    enum Kind {
        case accent, soft, ghost, onField, danger
    }

    let title: String
    var icon: String?
    var kind = Kind.accent
    var small = false
    var fill = false
    let action: () -> Void
    @Environment(\.palette) private var palette
    @Environment(\.isEnabled) private var enabled

    init(_ title: String, icon: String? = nil, kind: Kind = .accent, small: Bool = false, fill: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.icon = icon
        self.kind = kind
        self.small = small
        self.fill = fill
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            HStack(spacing: small ? 8 : 10) {
                Text(title)
                    .type(small ? .smallStrong : .bodyStrong)
                    .multilineTextAlignment(.center)
                if let icon {
                    Icon(icon, size: small ? 18 : 20)
                }
            }
            .padding(.horizontal, small ? 18 : 26)
            .padding(.vertical, small ? 8 : 12)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: small ? Metrics.tap : 54)
            .foregroundStyle(foreground)
            .background(background, in: .capsule)
            .overlay {
                if kind == .ghost {
                    Capsule().strokeBorder(palette.surface3, lineWidth: 1.5)
                }
            }
            .contentShape(.capsule)
        }
        .buttonStyle(.press)
        .opacity(enabled ? 1 : 0.36)
    }

    private var foreground: Color {
        switch kind {
        case .accent:
            return palette.onAccent
        case .soft, .ghost:
            return palette.text
        case .onField:
            return palette.accent
        case .danger:
            return palette.danger
        }
    }

    private var background: Color {
        switch kind {
        case .accent:
            return palette.accent
        case .soft, .danger:
            return palette.surface3
        case .ghost:
            return .clear
        case .onField:
            return palette.onAccent
        }
    }
}

/// A quiet text action with an underline, such as "Add a warm-up set".
struct LinkButton: View {
    let title: String
    let action: () -> Void
    @Environment(\.palette) private var palette

    init(_ title: String, action: @escaping () -> Void) {
        self.title = title
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Text(title)
                .type(.small)
                .fontWeight(.medium)
                .underline(color: palette.muted)
                .frame(minHeight: Metrics.tap)
        }
        .buttonStyle(.press)
    }
}

/// A round 44 pt button on the surface colour.
struct IconButton: View {
    let icon: String
    let label: String
    let action: () -> Void
    @Environment(\.palette) private var palette

    init(_ icon: String, label: String, action: @escaping () -> Void) {
        self.icon = icon
        self.label = label
        self.action = action
    }

    var body: some View {
        Button(action: action) {
            Icon(icon, size: 20)
                .frame(width: Metrics.tap, height: Metrics.tap)
                .background(palette.surface, in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.press)
        .accessibilityLabel(label)
    }
}

/// A choice pill, filled when picked.
struct Chip: View {
    let title: String
    let selected: Bool
    var checkmark = false
    var fill = false
    let action: () -> Void
    @Environment(\.palette) private var palette

    init(_ title: String, selected: Bool, checkmark: Bool = false, fill: Bool = false, action: @escaping () -> Void) {
        self.title = title
        self.selected = selected
        self.checkmark = checkmark
        self.fill = fill
        self.action = action
    }

    var body: some View {
        Button {
            Haptics.tick()
            action()
        } label: {
            HStack(spacing: 6) {
                if checkmark && selected {
                    Icon("check", size: 16)
                }
                Text(title)
                    .font(.custom(FontName.sansMedium, size: 15, relativeTo: .body))
                    .lineLimit(1)
            }
            .padding(.horizontal, fill ? 6 : 17)
            .frame(maxWidth: fill ? .infinity : nil, minHeight: Metrics.tap)
            .foregroundStyle(selected ? palette.bg : palette.text2)
            .background(selected ? palette.text : palette.surface2, in: .capsule)
            .contentShape(.capsule)
        }
        .buttonStyle(.press)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// Chips that wrap onto the next line.
struct ChipFlow<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    let isSelected: (Value) -> Bool
    let pick: (Value) -> Void

    var body: some View {
        FlowLayout(spacing: 8) {
            ForEach(options, id: \.value) { option in
                Chip(option.title, selected: isSelected(option.value)) {
                    pick(option.value)
                }
            }
        }
    }
}

/// One row of chips that scrolls sideways, edge to edge.
struct ChipScroller<Value: Hashable>: View {
    let options: [(value: Value, title: String)]
    let isSelected: (Value) -> Bool
    let pick: (Value) -> Void

    var body: some View {
        ScrollView(.horizontal) {
            HStack(spacing: 8) {
                ForEach(options, id: \.value) { option in
                    Chip(option.title, selected: isSelected(option.value), checkmark: true) {
                        pick(option.value)
                    }
                }
            }
            .padding(.horizontal, Metrics.gutter)
        }
        .scrollIndicators(.hidden)
        .padding(.horizontal, -Metrics.gutter)
    }
}

/// Lays children out in rows, wrapping when a row is full.
struct FlowLayout: Layout {
    var spacing: CGFloat = 8

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        let rows = place(in: proposal.width ?? .infinity, subviews: subviews)
        return CGSize(width: proposal.width ?? rows.width, height: rows.height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        for (index, point) in place(in: bounds.width, subviews: subviews).points.enumerated() {
            let size = fitted(subviews[index], in: bounds.width)
            subviews[index].place(at: CGPoint(x: bounds.minX + point.x, y: bounds.minY + point.y), proposal: ProposedViewSize(size))
        }
    }

    private func fitted(_ subview: LayoutSubview, in width: CGFloat) -> CGSize {
        let ideal = subview.sizeThatFits(.unspecified)
        return ideal.width <= width ? ideal : subview.sizeThatFits(ProposedViewSize(width: width, height: nil))
    }

    private func place(in width: CGFloat, subviews: Subviews) -> (points: [CGPoint], width: CGFloat, height: CGFloat) {
        var points: [CGPoint] = []
        var x: CGFloat = 0
        var y: CGFloat = 0
        var rowHeight: CGFloat = 0
        var widest: CGFloat = 0
        for subview in subviews {
            let size = fitted(subview, in: width)
            if x > 0 && x + size.width > width {
                x = 0
                y += rowHeight + spacing
                rowHeight = 0
            }
            points.append(CGPoint(x: x, y: y))
            x += size.width + spacing
            widest = max(widest, x - spacing)
            rowHeight = max(rowHeight, size.height)
        }
        return (points, widest, y + rowHeight)
    }
}

/// Seven round choices: days a week.
struct DaysPicker: View {
    @Binding var days: Int
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 6) {
            ForEach(1...7, id: \.self) { day in
                Button {
                    Haptics.tick()
                    days = day
                } label: {
                    Text("\(day)")
                        .font(.custom(FontName.sansMedium, size: 15, relativeTo: .body))
                        .frame(maxWidth: .infinity, minHeight: Metrics.tap)
                        .foregroundStyle(day == days ? palette.bg : palette.text2)
                        .background(day == days ? palette.text : palette.surface2, in: .circle)
                }
                .buttonStyle(.press)
                .accessibilityLabel(day == 1 ? "1 day a week" : "\(day) days a week")
                .accessibilityAddTraits(day == days ? .isSelected : [])
            }
        }
    }
}

struct TToggleStyle: ToggleStyle {
    @Environment(\.palette) private var palette
    @Environment(\.calm) private var calm

    func makeBody(configuration: Configuration) -> some View {
        Button {
            Haptics.tick()
            withAnimation(Motion.pick(Motion.base, calm: calm)) {
                configuration.isOn.toggle()
            }
        } label: {
            HStack(spacing: 16) {
                configuration.label
                    .frame(maxWidth: .infinity, alignment: .leading)
                Capsule()
                    .fill(configuration.isOn ? palette.accent : palette.surface3)
                    .frame(width: 54, height: 32)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle()
                            .fill(configuration.isOn ? palette.onAccent : palette.text)
                            .frame(width: 24, height: 24)
                            .padding(4)
                    }
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
        .accessibilityRepresentation {
            Toggle(isOn: configuration.$isOn) { configuration.label }
        }
    }
}

/// A settings switch with an optional explanation under it.
struct SettingToggle: View {
    let title: String
    var note: String?
    @Binding var isOn: Bool
    @Environment(\.palette) private var palette

    var body: some View {
        Toggle(isOn: $isOn) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.custom(FontName.sansMedium, size: 16, relativeTo: .body))
                if let note {
                    Text(note)
                        .type(.small)
                        .foregroundStyle(palette.muted)
                }
            }
        }
        .toggleStyle(TToggleStyle())
        .padding(.vertical, 12)
    }
}

/// The rounded text box.
struct TField: View {
    let placeholder: String
    @Binding var text: String
    var keyboard = UIKeyboardType.default
    var unit: String?
    @FocusState private var focused: Bool
    @Environment(\.palette) private var palette

    init(_ placeholder: String, text: Binding<String>, keyboard: UIKeyboardType = .default, unit: String? = nil) {
        self.placeholder = placeholder
        _text = text
        self.keyboard = keyboard
        self.unit = unit
    }

    var body: some View {
        HStack(spacing: 8) {
            TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(palette.muted))
                .font(.custom(FontName.sansMedium, size: 18, relativeTo: .body))
                .keyboardType(keyboard)
                .focused($focused)
                .accessibilityLabel(placeholder)
            if let unit {
                Text(unit)
                    .type(.small)
                    .foregroundStyle(palette.muted)
            }
        }
        .padding(.horizontal, 18)
        .frame(minHeight: 58)
        .background(palette.surface2, in: .rect(cornerRadius: Metrics.radius))
        .overlay {
            if focused {
                RoundedRectangle(cornerRadius: Metrics.radius).strokeBorder(palette.text, lineWidth: 2)
            }
        }
        .contentShape(.rect)
        .onTapGesture {
            focused = true
        }
    }
}

struct SearchField: View {
    let placeholder: String
    @Binding var text: String
    @FocusState private var focused: Bool
    @Environment(\.palette) private var palette

    init(_ placeholder: String, text: Binding<String>) {
        self.placeholder = placeholder
        _text = text
    }

    var body: some View {
        HStack(spacing: 10) {
            Icon("search", size: 22)
                .foregroundStyle(palette.muted)
            TextField("", text: $text, prompt: Text(placeholder).foregroundStyle(palette.muted))
                .type(.body)
                .autocorrectionDisabled()
                .textInputAutocapitalization(.never)
                .submitLabel(.search)
                .focused($focused)
                .accessibilityLabel(placeholder)
            if !text.isEmpty {
                Button {
                    text = ""
                } label: {
                    Icon("x", size: 18)
                        .frame(width: Metrics.tap, height: Metrics.tap)
                }
                .buttonStyle(.press)
                .foregroundStyle(palette.muted)
                .accessibilityLabel("Clear search")
            }
        }
        .padding(.leading, 18)
        .padding(.trailing, text.isEmpty ? 18 : 6)
        .frame(minHeight: 54)
        .background(palette.surface2, in: .capsule)
        .overlay {
            if focused {
                Capsule().strokeBorder(palette.text, lineWidth: 2)
            }
        }
        .contentShape(.capsule)
        .onTapGesture {
            focused = true
        }
    }
}

/// Minus, a number, plus. Tapping the number is for typing it; holding a side repeats.
struct StepCell: View {
    let value: String
    let unit: String
    let label: String
    var canStep = true
    var bare = false
    var highlight = false
    let minus: () -> Void
    let plus: () -> Void
    let edit: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        HStack(spacing: 0) {
            side("minus", action: minus)
            Button(action: edit) {
                VStack(spacing: 3) {
                    Text(value)
                        .type(.number)
                        .monospacedDigit()
                        .lineLimit(1)
                        .minimumScaleFactor(0.6)
                        .foregroundStyle(highlight ? palette.accent : (bare ? palette.text2 : palette.text))
                    Text(unit)
                        .type(.caption)
                        .foregroundStyle(palette.muted)
                }
                .frame(maxWidth: .infinity, minHeight: 58)
                .contentShape(.rect)
            }
            .buttonStyle(.press)
            side("plus", action: plus)
        }
        .background(bare ? .clear : palette.surface, in: .rect(cornerRadius: Metrics.radius))
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(label)
        .accessibilityValue("\(value) \(unit)")
        .accessibilityAdjustableAction { direction in
            guard canStep, !bare else {
                return
            }
            switch direction {
            case .increment:
                plus()
            case .decrement:
                minus()
            @unknown default:
                break
            }
        }
        .accessibilityAction(.default, edit)
    }

    @ViewBuilder private func side(_ icon: String, action: @escaping () -> Void) -> some View {
        Button {
            Haptics.tick()
            action()
        } label: {
            Icon(icon, size: 18)
                .foregroundStyle(palette.text2)
                .frame(width: 38, height: 58)
                .contentShape(.rect)
        }
        .buttonStyle(.press(0.88))
        .buttonRepeatBehavior(.enabled)
        .disabled(!canStep || bare)
        .opacity(bare ? 0 : (canStep ? 1 : 0.22))
    }
}
