import SwiftUI
import TempoCore

/// Calories, a name if you like, or something you have had before with one tap.
struct LogMealSheet: View {
    /// An earlier food day to add to; nil is today.
    let day: LocalDay?
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var kcal = ""
    @State private var name = ""
    @State private var yesterday = false

    private var chosen: LocalDay? {
        day ?? (yesterday ? app.app.food.day - 1 : nil)
    }

    var body: some View {
        let again = matches
        SheetBody("Log a meal", note: day.map { "On \(Copy.long($0))." }) {
            #if FOOD_AI
            SideBySide {
                TButton("Photo", icon: "camera", kind: .soft, fill: true) {
                    app.sheet = .readMeal(.photo, chosen)
                }
                .accessibilityIdentifier("read-photo")
                TButton("Describe", icon: "chat", kind: .soft, fill: true) {
                    app.sheet = .readMeal(.words, chosen)
                }
                .accessibilityIdentifier("read-words")
            }
            .environment(\.palette, palette.raised)
            .padding(.top, 20)
            #endif
            VStack(spacing: 10) {
                TField("Calories", text: $kcal, keyboard: .numberPad, unit: "kcal", autofocus: app.app.food.repeats.isEmpty)
                    .accessibilityIdentifier("meal-kcal")
                TField("What was it? Optional", text: $name)
                    .accessibilityIdentifier("meal-name")
            }
            .padding(.top, 20)
            if day == nil {
                ChipFlow(options: [(false, "Today"), (true, "Yesterday")]) { value in
                    yesterday == value
                } pick: { value in
                    yesterday = value
                }
                .padding(.top, 14)
            }
            if KcalText.meal(kcal) == nil && !kcal.isEmpty {
                Text("One meal goes up to 10,000 kcal.")
                    .type(.small)
                    .foregroundStyle(palette.danger)
                    .padding(.top, 12)
            }
            TButton("Log it", fill: true) {
                if let value = KcalText.meal(kcal) {
                    save(name, .typed(value), source: .typed)
                }
            }
            .disabled(KcalText.meal(kcal) == nil)
            .accessibilityIdentifier("save-meal")
            .padding(.top, 20)
            if !again.isEmpty {
                FieldLabel("Have it again")
                VStack(alignment: .leading, spacing: 8) {
                    ForEach(again) { meal in
                        Button {
                            save(meal.title, meal.breakdown, source: .repeat)
                        } label: {
                            Row(tile: nil, title: meal.title, note: "\(Copy.grouped(meal.kcal)) kcal") {
                                Icon("plus", size: 20)
                                    .frame(width: 40, height: 40)
                                    .background(palette.surface3, in: .circle)
                            }
                        }
                        .buttonStyle(.press)
                        .accessibilityHint("Logs it")
                    }
                }
            }
        }
        .onChange(of: kcal) {
            kcal = KcalText.clean(kcal)
        }
    }

    /// Typing a name narrows the list down.
    private var matches: [Meal] {
        let text = name.trimmingCharacters(in: .whitespaces)
        let all = app.app.food.repeats
        return text.isEmpty ? all : all.filter { $0.title.localizedStandardContains(text) }
    }

    private func save(_ title: String, _ breakdown: Breakdown, source: MealSource) {
        let on = chosen
        app.sheet = nil
        app.logMeal(title, breakdown, source: source, on: on)
    }
}

/// Fixes a logged meal. Changing a line moves the total by that line only; a typed total wins.
struct MealSheet: View {
    let meal: Meal
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var name: String
    @State private var kcal: String
    @State private var breakdown: Breakdown
    @State private var total: RunningTotal

    init(meal: Meal) {
        self.meal = meal
        _name = State(initialValue: meal.title)
        _kcal = State(initialValue: String(meal.kcal))
        _breakdown = State(initialValue: meal.breakdown)
        _total = State(initialValue: RunningTotal(meal.kcal, parts: meal.breakdown.items))
    }

    private var edited: Meal {
        var out = meal
        out.title = AppModel.mealName(name)
        out.breakdown = breakdown
        return out
    }

    var body: some View {
        SheetBody("Fix this meal", note: note) {
            #if FOOD_AI
            if meal.hasPhoto {
                MealPhoto(id: meal.id, longest: 1200)
                    .frame(height: 180)
                    .clipShape(.rect(cornerRadius: Metrics.radius))
                    .padding(.top, 20)
            }
            #endif
            VStack(spacing: 10) {
                TField("Calories", text: $kcal, keyboard: .numberPad, unit: "kcal")
                    .accessibilityIdentifier("meal-kcal")
                TField("Name", text: $name)
                    .accessibilityIdentifier("meal-name")
            }
            .padding(.top, 20)
            if !breakdown.items.isEmpty {
                FieldLabel("What is in it")
                MealLines(items: lines)
            }
            if !breakdown.answers.isEmpty {
                VStack(alignment: .leading, spacing: 6) {
                    ForEach(breakdown.answers, id: \.question) { answer in
                        answered(answer)
                    }
                }
                .padding(.top, 20)
            }
            TButton("Save", fill: true) {
                let saved = edited
                app.sheet = nil
                app.change { try await $0.updateMeal(saved, now: Date()) }
            }
            .disabled(edited == meal || KcalText.meal(kcal) == nil)
            .accessibilityIdentifier("save-meal")
            .padding(.top, 24)
            TButton("Have it again today", kind: .soft, fill: true) {
                app.sheet = nil
                app.logMeal(meal.title, meal.breakdown, source: .repeat)
            }
            .padding(.top, 10)
            TButton("Delete meal", kind: .danger, fill: true) {
                app.sheet = nil
                app.deleteMeal(meal)
            }
            .accessibilityIdentifier("delete-meal")
            .padding(.top, 10)
        }
        .onChange(of: kcal) {
            kcal = KcalText.clean(kcal)
            if let value = KcalText.meal(kcal), value != breakdown.totalKcal {
                breakdown.setTotal(value)
                total = RunningTotal(value, parts: breakdown.items)
            }
        }
        .onChange(of: breakdown.totalKcal) {
            if KcalText.meal(kcal) != breakdown.totalKcal {
                kcal = String(breakdown.totalKcal)
            }
        }
    }

    private var lines: Binding<[MealItem]> {
        Binding {
            breakdown.items
        } set: { items in
            breakdown.setItems(items)
            breakdown.setTotal(total.kcal(parts: items))
        }
    }

    private var note: String {
        "\(Copy.long(meal.localDay)), \(FoodWords.time(meal.occurredAt))"
    }

    @ViewBuilder private func answered(_ answer: MealAnswer) -> some View {
        if let question = breakdown.questions[safe: answer.question], let option = question.options[safe: answer.option] {
            Text("\(Text(question.text).foregroundStyle(palette.muted)) \(option.label)")
                .type(.small)
        }
    }
}

/// A meal's lines, each with its own calories to change or drop.
struct MealLines: View {
    @Binding var items: [MealItem]
    @Environment(\.palette) private var palette

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            ForEach(Array(items.enumerated()), id: \.offset) { index, item in
                HStack(spacing: 10) {
                    Text(item.name)
                        .type(.body)
                        .frame(maxWidth: .infinity, alignment: .leading)
                    TextField("0", text: number(index))
                        .font(.custom(FontName.mono, size: 16, relativeTo: .body))
                        .keyboardType(.numberPad)
                        .multilineTextAlignment(.trailing)
                        .padding(.horizontal, 12)
                        .frame(width: 84, height: Metrics.tap)
                        .background(palette.surface2, in: .rect(cornerRadius: Metrics.radiusSmall))
                        .accessibilityLabel("\(item.name), calories")
                    Button {
                        // A second tap can land before the row is gone.
                        if items.indices.contains(index) {
                            items.remove(at: index)
                        }
                    } label: {
                        Icon("x", size: 18)
                            .foregroundStyle(palette.muted)
                            .frame(width: Metrics.tap, height: Metrics.tap)
                    }
                    .buttonStyle(.press)
                    .accessibilityLabel("Remove \(item.name)")
                }
            }
        }
    }

    private func number(_ index: Int) -> Binding<String> {
        Binding {
            items[safe: index].map { String($0.kcal) } ?? ""
        } set: { text in
            guard items.indices.contains(index) else {
                return
            }
            items[index].kcal = min(Int(KcalText.clean(text)) ?? 0, 5000)
        }
    }
}
