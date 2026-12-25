import SwiftUI
import TempoCore

/// One food day: what was eaten, and the two weeks around it.
struct FoodDayScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    /// The day picked on the chart; today until one is tapped.
    @State private var picked: LocalDay?
    /// An earlier day's meals, kept with their day so they never show under another one.
    @State private var earlier: (day: LocalDay, meals: [Meal])?

    var body: some View {
        let food = app.app.food
        let day = picked ?? food.day
        let isToday = day == food.day
        let meals = isToday ? food.meals : (earlier?.day == day ? earlier?.meals ?? [] : [])
        let eaten = food.dayTotals[day] ?? 0
        Page {
            BackBar {
                app.back()
            }
            ScreenTitle(isToday ? "Today" : Copy.weekday(day), note: isToday ? "What you ate" : Copy.date(day))
            total(food, eaten: eaten, isToday: isToday)
                .padding(.top, 28)
            VStack(alignment: .leading, spacing: 8) {
                ForEach(meals) { meal in
                    Button {
                        app.sheet = .meal(meal)
                    } label: {
                        Row(tile: tile(meal), title: meal.title, note: FoodWords.time(meal.occurredAt)) {
                            Text(Copy.grouped(meal.kcal))
                                .type(.number)
                                .monospacedDigit()
                        }
                    }
                    .buttonStyle(.press)
                    .accessibilityHint("Fixes this meal")
                }
            }
            .padding(.top, meals.isEmpty ? 0 : 22)
            TButton(isToday ? "Log a meal" : "Add to \(Copy.weekday(day))", icon: "plus", fill: true) {
                app.sheet = .logMeal(isToday ? nil : day)
            }
            .accessibilityIdentifier("add-meal")
            .padding(.top, 22)
            // On an earlier day the bars are also the way back to today.
            if !food.dayTotals.isEmpty || !isToday {
                SectionHead("Last 14 days", trailing: "kcal")
                FoodBars(highlight: day) { id in
                    Haptics.tick()
                    picked = LocalDay(number: id)
                }
            }
            SectionHead("Daily number")
            Button {
                app.open(.foodTarget)
            } label: {
                Row(tile: .icon("target"), title: food.target.map { "\(Copy.grouped($0.kcal)) kcal a day" } ?? "No daily number", note: food.target == nil ? "Optional. You can just log." : "A guide, not a rule")
            }
            .buttonStyle(.press)
        }
        .task(id: Key(version: app.version, day: picked)) {
            if let picked, picked != app.app.food.day, let meals = try? await app.store?.meals(on: picked), !Task.isCancelled {
                earlier = (picked, meals)
            }
        }
    }

    private func tile(_ meal: Meal) -> RowTile.Content {
        #if FOOD_AI
        if meal.hasPhoto {
            return .photo(meal.id)
        }
        #endif
        return .icon("meal")
    }

    private struct Key: Equatable {
        let version: Int
        let day: LocalDay?
    }

    @ViewBuilder private func total(_ food: FoodSnapshot, eaten: Int, isToday: Bool) -> some View {
        let target = isToday ? food.target?.kcal : nil
        let left = FoodStats.leftToday(eaten: eaten, target: target, goal: food.body?.goal)
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(Copy.grouped(eaten))
                    .type(.poster)
                    .monospacedDigit()
                    .contentTransition(.numericText())
                Text(left == nil ? "kcal" : "of \(Copy.grouped(target ?? 0)) kcal")
                    .type(.body)
                    .foregroundStyle(palette.text2)
            }
            .accessibilityElement(children: .combine)
            if let left, let target {
                AmountBar(amount: Double(eaten) / Double(max(target, 1)), accent: true)
                    .padding(.top, 14)
                Text("\(Copy.grouped(abs(left))) \(FoodWords.unit(left: left))")
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 10)
            }
        }
    }
}

/// The last 14 food days, with today's number as a dotted line.
struct FoodBars: View {
    var highlight: LocalDay?
    var select: ((Int) -> Void)?
    @Environment(AppModel.self) private var app

    var body: some View {
        let food = app.app.food
        let bars = (0..<14).map { index in
            let day = food.day - (13 - index)
            return Bar(id: day.number, value: Double(food.dayTotals[day] ?? 0), label: String(Copy.weekday(day).prefix(1)), spoken: Copy.long(day))
        }
        let target = food.body?.goal == .track ? nil : food.target.map { Double($0.kcal) }
        BarChart(bars: bars, highlight: (highlight ?? food.day).number, target: target, format: { Copy.grouped(Int($0)) }, select: select)
    }
}

/// Food and weight on Progress. Nothing shows until something is logged.
struct FoodProgress: View {
    @Environment(AppModel.self) private var app

    var body: some View {
        let food = app.app.food
        if !food.dayTotals.isEmpty {
            SectionHead("Food", trailing: "kcal, last 14 days")
            FoodBars()
            if let words = FoodWords.average(food) {
                Statement(words)
                    .padding(.top, 28)
            }
            LinkButton("See each day") {
                app.open(.foodDay)
            }
            .padding(.top, 8)
        }
        if !food.weighIns.isEmpty {
            SectionHead("Weight", trailing: "7-day average")
            WeightChart(days: 90)
            LinkButton("See every weigh-in") {
                app.open(.weights)
            }
            .padding(.top, 8)
        }
    }
}
