#if FOOD_AI
import SwiftUI
import TempoCore

/// How a read begins.
enum ReadStart: Hashable {
    case photo, words
}

/// A photo or a few words in, calories out. The likely answers are already picked, so the quickest way through is "Log it".
struct ReadMealSheet: View {
    let start: ReadStart
    /// An earlier food day to log on; nil is today.
    let day: LocalDay?
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @AppStorage(ReadConsent.key) private var allowed = false
    @State private var phase = Phase.ask
    @State private var note = ""
    @State private var photo: Data?
    @State private var request: Request?

    private enum Phase: Equatable {
        case ask, reading, notFood
        case draft(MealDraft)
        case failed(ReadProblem)
    }

    /// One read. A new one, even of the same photo, starts over.
    private struct Request: Equatable {
        let id = UUID()
        let jpeg: Data?
        let note: String

        static func == (a: Request, b: Request) -> Bool {
            a.id == b.id
        }
    }

    var body: some View {
        SheetBody(title) {
            if allowed {
                Group {
                    if let photo, let image = UIImage(data: photo) {
                        Color.clear
                            .frame(height: 180)
                            .overlay {
                                Image(uiImage: image)
                                    .resizable()
                                    .scaledToFill()
                            }
                            .clipShape(.rect(cornerRadius: Metrics.radius))
                            .accessibilityLabel("Your photo")
                            .padding(.top, 20)
                    }
                    content
                }
            } else {
                ReadConsentPanel { yes in
                    if yes {
                        allowed = true
                    } else {
                        typeIt()
                    }
                }
                .padding(.top, 20)
            }
        }
        .task(id: request) {
            if let request {
                await read(request)
            }
        }
        .onChange(of: note) {
            if note.unicodeScalars.count > FoodReads.noteLimit {
                note = String(String.UnicodeScalarView(note.unicodeScalars.prefix(FoodReads.noteLimit)))
            }
        }
    }

    private var title: String {
        guard allowed else {
            return "Claude reads your food"
        }
        switch phase {
        case .ask:
            return start == .photo ? "Show me the plate" : "What did you eat?"
        case .reading:
            return "Reading it"
        case .draft:
            return "Does this look right?"
        case .notFood:
            return "No food found"
        case .failed:
            return "That did not work"
        }
    }

    @ViewBuilder private var content: some View {
        switch phase {
        case .ask:
            if start == .photo {
                Text("Get the whole plate in. A fork or a cup beside it helps with the size.")
                    .type(.body)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 14)
                PhotoChoice { jpeg in
                    photo = jpeg
                    begin()
                }
                .padding(.top, 20)
            } else {
                words(prompt: "Two slices of toast with butter, and a flat white", button: "Work it out", autofocus: true)
            }
        case .reading:
            HStack(spacing: 14) {
                ProgressView()
                    .tint(palette.accent)
                Text("This takes a few seconds.")
                    .type(.body)
                    .foregroundStyle(palette.text2)
            }
            .padding(.top, 20)
            typeButton
        case .draft(let draft):
            DraftEditor(draft: draft) { title, breakdown in
                app.sheet = nil
                app.logMeal(title, breakdown, source: photo == nil ? .described : .photo, on: day, photo: photo)
            }
            .id(request?.id)
            FieldLabel(photo == nil ? "Not right? Change what you wrote" : "Not right? Say what the photo misses")
            words(prompt: "Cooked in butter, and I had two", button: "Read it again", kind: .soft, autofocus: false)
        case .notFood:
            Text(photo == nil ? "Say what you ate and roughly how much." : "Try a photo with the food in the middle, or type it.")
                .type(.body)
                .foregroundStyle(palette.text2)
                .padding(.top, 14)
            again
        case .failed(let problem):
            Text(problem.words)
                .type(.body)
                .foregroundStyle(palette.text2)
                .padding(.top, 14)
            if problem.canRetry {
                TButton("Try again", fill: true) {
                    begin()
                }
                .accessibilityIdentifier("read-again")
                .padding(.top, 20)
            } else if case .rejected = problem {
                again
            }
            typeButton
        }
    }

    private func words(prompt: String, button: String, kind: TButton.Kind = .accent, autofocus: Bool) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TField(prompt, text: $note, autofocus: autofocus, long: true)
                .accessibilityIdentifier("read-note")
            TButton(button, kind: kind, fill: true) {
                begin()
            }
            .disabled(note.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            .accessibilityIdentifier("read-it")
        }
        .padding(.top, autofocus ? 20 : 0)
    }

    private var again: some View {
        TButton(start == .photo ? "Another photo" : "Change what I wrote", fill: true) {
            photo = nil
            phase = .ask
        }
        .padding(.top, 20)
    }

    private var typeButton: some View {
        TButton("Type it instead", kind: .ghost, fill: true) {
            typeIt()
        }
        .padding(.top, 10)
    }

    private func typeIt() {
        app.sheet = .logMeal(day)
    }

    private func begin() {
        phase = .reading
        request = Request(jpeg: photo, note: note)
    }

    private func read(_ request: Request) async {
        let next: Phase
        do {
            let draft = try await MealReader.current.meal(jpeg: request.jpeg, note: request.note)
            next = draft.isFood ? .draft(draft) : .notFood
        } catch let problem as ReadProblem {
            next = .failed(problem)
        } catch {
            next = .failed(.unavailable)
        }
        if !Task.isCancelled {
            phase = next
        }
    }
}

/// The estimate, open to change: the total, the name, the questions and each line.
private struct DraftEditor: View {
    let draft: MealDraft
    let log: (String, Breakdown) -> Void
    @Environment(\.palette) private var palette
    @State private var name: String
    @State private var kcal: String
    @State private var choices: [Int]
    @State private var items: [MealItem]
    /// A number typed over the sum. Later changes to answers and lines move it by their difference.
    @State private var typed: Int?

    init(draft: MealDraft, log: @escaping (String, Breakdown) -> Void) {
        self.draft = draft
        self.log = log
        let usual = draft.questions.map(\.defaultIndex)
        _name = State(initialValue: draft.title)
        _kcal = State(initialValue: String(Self.sum(draft, usual, draft.items)))
        _choices = State(initialValue: usual)
        _items = State(initialValue: draft.items)
    }

    private static func sum(_ draft: MealDraft, _ choices: [Int], _ items: [MealItem]) -> Int {
        (try? Meals.loggedKcal(draft, choices: choices, override: nil, items: items)) ?? draft.estimateKcal
    }

    private var total: Int {
        typed ?? Self.sum(draft, choices, items)
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            VStack(spacing: 10) {
                TField("Calories", text: $kcal, keyboard: .numberPad, unit: "kcal")
                    .accessibilityIdentifier("meal-kcal")
                TField("Name", text: $name)
                    .accessibilityIdentifier("meal-name")
            }
            .padding(.top, 20)
            ForEach(Array(draft.questions.enumerated()), id: \.element.id) { index, question in
                FieldLabel(question.text)
                ChipFlow(options: question.options.enumerated().map { ($0.offset, $0.element.label) }) { option in
                    choices[index] == option
                } pick: { option in
                    move { choices[index] = option }
                }
            }
            if !items.isEmpty {
                FieldLabel("What is in it")
                MealLines(breakdown: lines)
            }
            TButton("Log it", fill: true) {
                if let breakdown = try? Breakdown(draft: draft, choices: choices, override: typed, items: items) {
                    log(name, breakdown)
                }
            }
            .disabled(KcalText.meal(kcal) == nil)
            .accessibilityIdentifier("save-meal")
            .padding(.top, 24)
        }
        .onChange(of: kcal) {
            kcal = KcalText.clean(kcal)
            if let value = KcalText.meal(kcal), value != total {
                typed = value
            }
        }
        .onChange(of: total) {
            if KcalText.meal(kcal) != total {
                kcal = String(total)
            }
        }
    }

    private var lines: Binding<Breakdown> {
        Binding {
            .typed(total, items: items)
        } set: { edited in
            move { items = edited.items }
        }
    }

    /// What the answers and the lines add up to, before the total is held to its limits.
    private var added: Int {
        zip(choices, draft.questions).reduce(0) { $0 + $1.1.options[$1.0].kcalDelta } + items.reduce(0) { $0 + $1.kcal }
    }

    private func move(_ change: () -> Void) {
        let before = added
        change()
        if let typed {
            let range = Meals.kcalRange
            self.typed = min(max(typed + added - before, range.lowerBound), range.upperBound)
        }
    }
}
#endif
