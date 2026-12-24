import SwiftUI

/// One bar in a chart.
struct Bar: Identifiable, Equatable {
    let id: Int
    let value: Double
    let label: String
    /// Read out by VoiceOver: "Week of 3 November".
    var spoken: String?
}

/// Plain bars with the last one picked out, as on Progress. An optional line marks a target.
struct BarChart: View {
    let bars: [Bar]
    var highlight: Int?
    var target: Double?
    var height: CGFloat = 132
    let format: (Double) -> String
    var select: ((Int) -> Void)?
    @Environment(\.palette) private var palette
    @Environment(\.calm) private var calm
    @State private var grown = false

    private var top: Double {
        max(bars.map(\.value).max() ?? 0, target ?? 0, 1)
    }

    var body: some View {
        VStack(spacing: 8) {
            HStack(alignment: .bottom, spacing: bars.count > 12 ? 5 : 8) {
                ForEach(bars) { bar in
                    let on = bar.id == highlight
                    VStack(spacing: 6) {
                        if on && bar.value > 0 {
                            Text(format(bar.value))
                                .type(.caption)
                                .foregroundStyle(palette.text)
                                .fixedSize()
                        }
                        UnevenRoundedRectangle(topLeadingRadius: 5, topTrailingRadius: 5)
                            .fill(on ? palette.accent : palette.quietMark)
                            .frame(height: barHeight(bar.value))
                    }
                    .frame(maxWidth: .infinity)
                    .contentShape(.rect)
                    .onTapGesture {
                        select?(bar.id)
                    }
                    .accessibilityElement(children: .ignore)
                    .accessibilityLabel(bar.spoken ?? bar.label)
                    .accessibilityValue(format(bar.value))
                }
            }
            .frame(height: height + 22, alignment: .bottom)
            .overlay(alignment: .bottom) {
                if let target, target > 0 {
                    Line()
                        .stroke(palette.muted, style: StrokeStyle(lineWidth: 1.5, lineCap: .round, dash: [2, 5]))
                        .frame(height: 1.5)
                        .offset(y: -height * target / top)
                        .accessibilityHidden(true)
                }
            }
            HStack(spacing: bars.count > 12 ? 5 : 8) {
                ForEach(bars) { bar in
                    Text(bar.label)
                        .font(.custom(FontName.sansMedium, size: 11, relativeTo: .caption2))
                        .foregroundStyle(bar.id == highlight ? palette.text : palette.muted)
                        .lineLimit(1)
                        .fixedSize()
                        .frame(maxWidth: .infinity)
                }
            }
            .dynamicTypeSize(...DynamicTypeSize.large)
            .accessibilityHidden(true)
        }
        .onAppear {
            withAnimation(Motion.pick(.timingCurve(0.23, 1, 0.32, 1, duration: 0.52), calm: calm)) {
                grown = true
            }
        }
    }

    private func barHeight(_ value: Double) -> CGFloat {
        guard value > 0 else {
            return 3
        }
        return grown ? max(4, height * value / top) : 3
    }
}

private struct Line: Shape {
    func path(in rect: CGRect) -> Path {
        var path = Path()
        path.move(to: CGPoint(x: rect.minX, y: rect.midY))
        path.addLine(to: CGPoint(x: rect.maxX, y: rect.midY))
        return path
    }
}

/// A single line over time, with the last point marked. Points are spaced by their x value.
struct LineChart: View {
    struct Point: Equatable {
        let x: Double
        let y: Double
    }

    let points: [Point]
    /// Lighter dots behind the line, such as single weigh-ins behind their average.
    var dots: [Point] = []
    var lastLabel: String?
    var height: CGFloat = 132
    @Environment(\.palette) private var palette

    var body: some View {
        Canvas { context, size in
            let all = points + dots
            guard let first = all.first else {
                return
            }
            let xs = all.reduce((first.x, first.x)) { (min($0.0, $1.x), max($0.1, $1.x)) }
            let ys = all.reduce((first.y, first.y)) { (min($0.0, $1.y), max($0.1, $1.y)) }
            let inset: CGFloat = 8
            let labelRoom: CGFloat = lastLabel == nil ? 0 : 26
            func spot(_ p: Point) -> CGPoint {
                let across = xs.1 > xs.0 ? (p.x - xs.0) / (xs.1 - xs.0) : 1
                let up = ys.1 > ys.0 ? (p.y - ys.0) / (ys.1 - ys.0) : 0.5
                return CGPoint(
                    x: inset + across * (size.width - inset * 2),
                    y: size.height - inset - up * (size.height - inset * 2 - labelRoom)
                )
            }
            for dot in dots {
                let at = spot(dot)
                context.fill(Path(ellipseIn: CGRect(x: at.x - 2.5, y: at.y - 2.5, width: 5, height: 5)), with: .color(palette.quietMark))
            }
            guard let end = points.last else {
                return
            }
            var path = Path()
            path.addLines(points.map(spot))
            context.stroke(path, with: .color(palette.accent), style: StrokeStyle(lineWidth: 2.5, lineCap: .round, lineJoin: .round))
            let at = spot(end)
            context.fill(Path(ellipseIn: CGRect(x: at.x - 5, y: at.y - 5, width: 10, height: 10)), with: .color(palette.accent))
            if let lastLabel {
                let text = context.resolve(Text(lastLabel).font(.custom(FontName.sansMedium, size: 13, relativeTo: .caption)).foregroundStyle(palette.text))
                let width = text.measure(in: size).width
                context.draw(text, at: CGPoint(x: min(at.x, size.width - width / 2), y: at.y - 20))
            }
        }
        .frame(height: height)
        .accessibilityHidden(true)
    }
}

/// A thin horizontal amount, such as sets per muscle.
struct AmountBar: View {
    /// 0 to 1.
    let amount: Double
    var accent = false
    @Environment(\.palette) private var palette

    var body: some View {
        GeometryReader { proxy in
            Capsule()
                .fill(palette.surface2)
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(accent ? palette.accent : palette.text)
                        .frame(width: max(6, proxy.size.width * min(max(amount, 0), 1)))
                        .opacity(amount > 0 ? 1 : 0)
                }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

/// A round amount with room in the middle, such as the rest timer.
struct Ring: View {
    /// 0 to 1.
    let amount: Double
    var width: CGFloat = 4
    var track: Color
    var fill: Color

    var body: some View {
        ZStack {
            Circle().stroke(track, lineWidth: width)
            Circle()
                .trim(from: 0, to: min(max(amount, 0), 1))
                .stroke(fill, style: StrokeStyle(lineWidth: width, lineCap: .round))
                .rotationEffect(.degrees(-90))
        }
        .padding(width / 2)
        .accessibilityHidden(true)
    }
}
