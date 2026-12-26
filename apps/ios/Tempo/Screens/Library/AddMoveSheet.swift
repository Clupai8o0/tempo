import SwiftUI
import TempoCore

/// Picks an exercise for the live workout, or for the plan being edited.
struct AddMoveSheet: View {
    /// The workout's move this one takes the place of, or nil to add one at the end.
    let replacing: Int?
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var text = ""
    @State private var found: [Move] = []
    @State private var adding = false

    private var forPlan: Bool {
        app.train != .workout && app.draft != nil
    }

    var body: some View {
        let taken = Set(forPlan ? app.draft?.plan.items.map(\.exercise) ?? [] : app.workout?.open.slugs ?? [])
        NavigationStack {
            Page(bottom: 24) {
                Heading(replacing == nil ? "Add an exercise" : "Swap the exercise", .title)
                    .accessibilityAddTraits(.isHeader)
                    .padding(.top, 26)
                Text(note)
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 10)
                SearchField("Search exercises", text: $text)
                    .accessibilityIdentifier("search-add")
                    .padding(.top, 22)
                if text.isEmpty {
                    let before = done(without: taken)
                    if !before.isEmpty {
                        FieldLabel("You've done before")
                        rows(before)
                    }
                    FieldLabel("Everything that fits your kit")
                } else {
                    Color.clear.frame(height: 22)
                }
                rows(found.filter { !taken.contains($0.slug) })
                if found.isEmpty {
                    Heading("No matches.", .section)
                    LinkButton("Make your own exercise") {
                        app.sheet = .newMove
                    }
                }
            }
            .background(palette.surface)
            .toolbar(.hidden, for: .navigationBar)
        }
        .presentationDetents([.large])
        .presentationDragIndicator(.visible)
        .presentationCornerRadius(Metrics.radiusCard)
        .presentationBackground(palette.surface)
        .onAppear(perform: search)
        .onChange(of: text) {
            search()
        }
    }

    private var note: String {
        if replacing != nil {
            return "It takes the same place in this workout."
        }
        return forPlan ? "It goes at the end of the plan." : "Off plan is fine. It logs like any other."
    }

    /// The six moves trained most lately that are not in there already.
    private func done(without taken: Set<String>) -> [Move] {
        app.app.lifts.sorted { ($0.value.lastDay, $0.value.sessions, $0.key) > ($1.value.lastDay, $1.value.sessions, $1.key) }
            .lazy.filter { !taken.contains($0.key) }.compactMap { app.catalogue.listed($0.key) }.prefix(6).map(\.self)
    }

    private func rows(_ moves: [Move]) -> some View {
        LazyVStack(alignment: .leading, spacing: 8) {
            ForEach(moves) { move in
                Button {
                    add(move)
                } label: {
                    Row(tile: .thumb(move.slug), title: move.name, note: last(move)) {
                        Icon("plus", size: 20)
                            .foregroundStyle(palette.text2)
                    }
                }
                .buttonStyle(.press)
                .disabled(adding)
            }
        }
    }

    private func last(_ move: Move) -> String {
        guard let sets = app.app.lifts[move.slug]?.lastSets, let top = SetWords.top(sets, assisted: move.assisted) else {
            return MoveWords.line(move)
        }
        return "Last time \(SetWords(move: move, unit: app.unit).one(top))"
    }

    private func search() {
        found = app.catalogue.search(text, muscle: nil, kit: text.isEmpty ? app.person?.kit ?? [] : [])
    }

    private func add(_ move: Move) {
        Haptics.tap()
        if forPlan {
            app.draft?.add(move)
            app.sheet = nil
            return
        }
        adding = true
        let turn = app.sheetTurn
        Task {
            if let replacing {
                if await app.workout?.swap(block: replacing, to: move.slug) == true {
                    app.closeSheet(ifStill: turn)
                    app.show(Toast(icon: "swap", title: "Swapped to \(move.name.lowercasedFirst)"))
                }
            } else if await app.workout?.add(move.slug) == true {
                app.closeSheet(ifStill: turn)
                app.show(Toast(icon: "plus", title: "\(move.name) added"))
            }
            adding = false
        }
    }
}
