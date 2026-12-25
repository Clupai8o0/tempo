import SwiftUI
import TempoCore

/// One number, stepped by a tenth from the last one.
struct WeighInSheet: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    /// In the person's own unit; nil until there is something to start from.
    @State private var value: Double?
    @State private var typing = false
    @State private var text = ""
    /// The scale's display as it was read, to check against.
    @State private var shownAs: String?

    var body: some View {
        SheetBody("Weigh-in", note: shownAs.map { "Read as \($0). Check it before you save." } ?? note) {
            if let value, !typing {
                StepCell(
                    value: String(format: "%.1f", value), unit: app.unit.rawValue, label: "Weight",
                    canMinus: valid(value - 0.1), canPlus: valid(value + 0.1)
                ) {
                    step(-1)
                } plus: {
                    step(1)
                } edit: {
                    text = ""
                    typing = true
                }
                .environment(\.palette, palette.raised)
                .padding(.top, 22)
                TButton("Save", fill: true) {
                    app.sheet = nil
                    app.logWeight(EnteredWeight(body: value, unit: app.unit))
                }
                .accessibilityIdentifier("save-weight")
                .padding(.top, 20)
            } else {
                let typed = Copy.parse(text)
                TField(value.map { String(format: "%.1f", $0) } ?? "Weight", text: $text, keyboard: .decimalPad, unit: app.unit.rawValue, autofocus: true)
                    .accessibilityIdentifier("weight")
                    .padding(.top, 22)
                if let typed, !valid(typed), text.count > 1 {
                    Text(range)
                        .type(.small)
                        .foregroundStyle(palette.danger)
                        .padding(.top, 12)
                }
                TButton("Save", fill: true) {
                    if let typed {
                        app.sheet = nil
                        app.logWeight(EnteredWeight(body: typed, unit: app.unit))
                    }
                }
                .disabled(!(typed.map(valid) ?? false))
                .accessibilityIdentifier("save-weight")
                .padding(.top, 20)
            }
            TButton("Save and add a picture", icon: "camera", kind: .ghost, fill: true) {
                if let now = typing || value == nil ? Copy.parse(text) : value, valid(now) {
                    app.logWeight(EnteredWeight(body: now, unit: app.unit))
                    app.sheet = .addPicture
                }
            }
            .disabled(!((typing || value == nil ? Copy.parse(text) : value).map(valid) ?? false))
            .accessibilityIdentifier("save-weight-picture")
            .padding(.top, 10)
            #if FOOD_AI
            ReadScaleSection { kg, shown in
                value = app.unit.bodyFromKg(kg)
                shownAs = shown
                typing = false
            }
            .padding(.top, 10)
            #endif
        }
        .onAppear {
            value = (app.app.food.weighIns.last?.weightKg ?? app.app.food.body?.weightKg).map(app.unit.bodyFromKg)
        }
    }

    private var note: String {
        guard let last = app.app.food.weighIns.last else {
            return "Same time of day works best."
        }
        return "Last: \(BodyWords.full(last.weightKg, app.unit)) \(Copy.ago(last.localDay, today: app.app.food.day))."
    }

    private var range: String {
        let ends = WeighIns.validKg
        return "Between \(Int(app.unit.amount(ends.lowerBound).rounded(.up))) and \(Int(app.unit.amount(ends.upperBound))) \(app.unit.rawValue)."
    }

    private func valid(_ value: Double) -> Bool {
        WeighIns.validKg.contains(EnteredWeight(body: value, unit: app.unit).kg)
    }

    private func step(_ direction: Double) {
        if let value {
            self.value = ((value + direction / 10) * 10).rounded() / 10
        }
    }
}

/// The trend first, then every weigh-in.
struct WeightsScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var span = 90
    @State private var showsAll = false

    private static let shortList = 14

    var body: some View {
        let rows = app.app.food.weighIns
        Page {
            BackBar {
                app.back()
            }
            ScreenTitle("Weight", note: rows.isEmpty ? "Log it when you feel like it. Nothing depends on it." : FoodWords.weekChange(app.app.food, unit: app.unit))
            if let last = rows.last {
                HStack(alignment: .firstTextBaseline, spacing: 8) {
                    Text(BodyWords.text(last.weightKg, app.unit))
                        .type(.poster)
                        .monospacedDigit()
                        .contentTransition(.numericText())
                    Text("\(app.unit.rawValue), \(Copy.ago(last.localDay, today: app.app.food.day))")
                        .type(.body)
                        .foregroundStyle(palette.text2)
                }
                .accessibilityElement(children: .combine)
                .padding(.top, 28)
                ChipFlow(options: [(30, "30 days"), (90, "90 days"), (365, "1 year")]) { value in
                    span == value
                } pick: { value in
                    span = value
                }
                .padding(.top, 22)
                WeightChart(days: span)
                    .padding(.top, 18)
                Text("The line is your 7-day average. Single days jump around, and that is normal.")
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 14)
            }
            TButton("Add a weigh-in", icon: "plus", fill: true) {
                app.sheet = .weighIn
            }
            .accessibilityIdentifier("add-weight")
            .padding(.top, 24)
            Button {
                app.open(.pictures)
            } label: {
                Row(tile: .icon("camera"), title: "Progress pictures", note: PictureWords.note(app))
            }
            .buttonStyle(.press)
            .accessibilityIdentifier("open-pictures")
            .padding(.top, 20)
            if !rows.isEmpty {
                SectionHead("Every weigh-in")
                list(rows)
            }
        }
    }

    private func list(_ rows: [WeighIn]) -> some View {
        let newest = Array(rows.reversed())
        // The day's own picture, beside its last weigh-in only.
        let pictures = Dictionary(app.pictures.all.map { ($0.day, $0) }) { first, _ in first }
        let lastOfDay = Set(Dictionary(rows.map { ($0.localDay, $0.id) }) { $1 }.values)
        return VStack(alignment: .leading, spacing: 4) {
            ForEach(showsAll ? newest : Array(newest.prefix(Self.shortList))) { row in
                Row(tile: nil, title: BodyWords.full(row.weightKg, app.unit), note: "\(Copy.listed(row.localDay, today: app.app.food.day)), \(FoodWords.time(row.measuredAt))") {
                    if let picture = pictures[row.localDay], lastOfDay.contains(row.id) {
                        Button {
                            app.sheet = .picture(picture)
                        } label: {
                            Picture(photo: picture, longest: 180, radius: 10)
                                .frame(width: 44, height: 52)
                        }
                        .buttonStyle(.press)
                        .accessibilityLabel("Picture from \(Copy.date(row.localDay))")
                    }
                    Button {
                        app.deleteWeight(row)
                    } label: {
                        Icon("trash", size: 18)
                            .foregroundStyle(palette.muted)
                            .frame(width: Metrics.tap, height: Metrics.tap)
                    }
                    .buttonStyle(.press)
                    .accessibilityLabel("Delete \(BodyWords.full(row.weightKg, app.unit))")
                }
            }
            if newest.count > Self.shortList && !showsAll {
                LinkButton("Show all \(newest.count)") {
                    showsAll = true
                }
            }
        }
    }
}

/// The 7-day average as a line, single weigh-ins as dots behind it.
struct WeightChart: View {
    let days: Int
    @Environment(AppModel.self) private var app

    var body: some View {
        let food = app.app.food
        let from = food.day - (days - 1)
        let weights = WeighIns.dayWeights(food.weighIns)
        let trend = WeighIns.trend(weights, from: from, to: food.day)
        let dots = weights.filter { $0.key >= from && $0.key <= food.day }
        VStack(alignment: .leading, spacing: 8) {
            LineChart(
                points: trend.map { .init(x: Double($0.day.number), y: $0.kg) },
                dots: dots.map { .init(x: Double($0.key.number), y: $0.value) },
                lastLabel: trend.last.map { BodyWords.full($0.kg, app.unit) }
            )
            .accessibilityHidden(false)
            .accessibilityLabel("Weight, 7-day average")
            .accessibilityValue(spoken(trend))
            if trend.isEmpty {
                Text("No weigh-ins in the last \(days) days.")
                    .type(.small)
            }
        }
    }

    private func spoken(_ trend: [TrendPoint]) -> String {
        guard let first = trend.first, let last = trend.last else {
            return "Nothing yet"
        }
        return "From \(BodyWords.full(first.kg, app.unit)) on \(Copy.date(first.day)) to \(BodyWords.full(last.kg, app.unit))"
    }
}
