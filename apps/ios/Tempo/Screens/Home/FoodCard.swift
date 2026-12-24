import SwiftUI
import TempoCore

/// Today's calories in one line, with one tap to add. Going over looks the same as being under.
struct FoodCard: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        let food = app.app.food
        let eaten = food.meals.reduce(0) { $0 + $1.kcal }
        let target = food.target?.kcal
        let left = FoodStats.leftToday(eaten: eaten, target: target, goal: food.body?.goal)
        ZStack(alignment: .topTrailing) {
            Button {
                app.open(.foodDay)
            } label: {
                Card {
                    VStack(alignment: .leading, spacing: 0) {
                        HStack(alignment: .firstTextBaseline, spacing: 6) {
                            Text(Copy.grouped(abs(left ?? eaten)))
                                .type(.stat)
                                .monospacedDigit()
                                .contentTransition(.numericText())
                            Text(FoodWords.unit(left: left))
                                .type(.small)
                                .foregroundStyle(palette.muted)
                        }
                        .padding(.trailing, 60)
                        Text(note(food, eaten: eaten, target: left == nil ? nil : target))
                            .type(.small)
                            .foregroundStyle(palette.text2)
                            .lineLimit(2)
                            .multilineTextAlignment(.leading)
                            .padding(.top, 4)
                            .padding(.trailing, 60)
                        if left != nil, let target {
                            AmountBar(amount: Double(eaten) / Double(target), accent: true)
                                .padding(.top, 18)
                        }
                    }
                }
            }
            .buttonStyle(.press)
            .accessibilityElement(children: .combine)
            .accessibilityHint("Shows today's meals")
            Button {
                Haptics.tap()
                app.sheet = .logMeal(nil)
            } label: {
                Icon("plus", size: 22)
                    .foregroundStyle(palette.onAccent)
                    .frame(width: 48, height: 48)
                    .background(palette.accent, in: .circle)
            }
            .buttonStyle(.press(0.92))
            .padding(18)
            .accessibilityLabel("Log a meal")
            .accessibilityIdentifier("log-meal")
        }
    }

    private func note(_ food: FoodSnapshot, eaten: Int, target: Int?) -> String {
        var parts: [String] = []
        if let target {
            parts.append("\(Copy.grouped(eaten)) of \(Copy.grouped(target)) kcal.")
        }
        if let last = food.meals.first {
            parts.append("Last: \(last.title), \(Copy.grouped(last.kcal)).")
        } else {
            parts.append(target == nil ? "Nothing logged yet. Type it in, it takes a few seconds." : "Nothing logged yet.")
        }
        return parts.joined(separator: " ")
    }
}

enum FoodWords {
    /// The words after the big number.
    static func unit(left: Int?) -> String {
        guard let left else {
            return "kcal today"
        }
        return left >= 0 ? "kcal left" : "kcal over"
    }

    /// "12:40", the way the phone writes times.
    static func time(_ milliseconds: Int64) -> String {
        Date(timeIntervalSince1970: Double(milliseconds) / 1000).formatted(date: .omitted, time: .shortened)
    }

    /// The usual day over the week before today, whose meals are not all in yet.
    static func average(_ food: FoodSnapshot) -> [Statement.Part]? {
        guard let mean = FoodStats.average(food.dayTotals, from: food.day - 7, to: food.day - 1) else {
            return nil
        }
        return [.init(text: "About "), .init(text: "\(Copy.grouped(Int((mean / 10).rounded()) * 10)) kcal", strong: true), .init(text: " a day over the last week.")]
    }

    /// The change over about a week, with no judgement either way.
    static func weekChange(_ food: FoodSnapshot, unit: WeightUnit) -> String {
        guard let kg = WeighIns.weekChange(food.weighIns, today: food.day) else {
            return "Two weigh-ins a week apart show a trend."
        }
        let change = (unit.amount(abs(kg)) * 10).rounded() / 10
        if change == 0 {
            return "Same as a week before."
        }
        return "\(kg < 0 ? "Down" : "Up") \(Copy.number(change)) \(unit.rawValue) on a week before."
    }
}
