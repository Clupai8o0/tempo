import SwiftUI
import TempoCore

/// Every exercise, found by typing or by muscle.
struct LibraryScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @State private var text = ""
    @State private var filter = Filter()
    @State private var found: [Move] = []

    struct Filter: Equatable {
        var kitOnly = true
        var mine = false
        var muscle: String?
    }

    private enum Choice: Hashable {
        case kit, mine, muscle(String)
    }

    var body: some View {
        let kit = app.person?.kit ?? []
        Page {
            ScreenHeader(
                title: "Library", note: note(kit), avatar: app.person?.avatar ?? "initials", name: app.firstName
            ) {
                app.open(.profile)
            }
            SearchField("Search exercises", text: $text)
                .accessibilityIdentifier("search")
            ChipScroller(options: choices(kit)) { choice in
                isOn(choice)
            } pick: { choice in
                pick(choice)
            }
            .padding(.top, 14)
            HStack(alignment: .firstTextBaseline) {
                Text(Copy.count(found.count, "exercise"))
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .contentTransition(.numericText())
                Spacer()
                LinkButton("Make your own") {
                    app.sheet = .newMove
                }
                .accessibilityIdentifier("new-move")
            }
            .padding(.top, 10)
            .padding(.bottom, 6)
            if found.isEmpty {
                empty(kit)
            } else {
                LazyVGrid(columns: [GridItem(.flexible(), spacing: 12), GridItem(.flexible(), spacing: 12)], alignment: .leading, spacing: 26) {
                    ForEach(found) { move in
                        MoveTile(move: move) {
                            app.sheet = .move(move.slug, .library)
                        }
                    }
                }
            }
        }
        .onAppear(perform: search)
        .onChange(of: text) {
            search()
        }
        .onChange(of: filter) {
            search()
        }
        .onChange(of: app.catalogue.moves.count) {
            search()
        }
        .onChange(of: app.person?.kit) {
            search()
        }
    }

    /// The count under the chips already says how many there are, so this only adds what it cannot.
    private func note(_ kit: [String]) -> String? {
        kit.contains("Seated setup") ? "\(app.catalogue.moves.count(where: \.seated)) seated friendly" : nil
    }

    /// With a full gym everything fits, so there is nothing to narrow down.
    private func choices(_ kit: [String]) -> [(value: Choice, title: String)] {
        var out: [(value: Choice, title: String)] = []
        if kit.contains("Seated setup") {
            out.append((.kit, "Seated friendly"))
        } else if !kit.contains("Full gym") {
            out.append((.kit, "My kit"))
        }
        if !app.app.customMoves.isEmpty {
            out.append((.mine, "Mine"))
        }
        return out + DayModel.muscleOrder.map { (.muscle($0), $0) }
    }

    private func isOn(_ choice: Choice) -> Bool {
        switch choice {
        case .kit:
            return filter.kitOnly
        case .mine:
            return filter.mine
        case .muscle(let name):
            return filter.muscle == name
        }
    }

    private func pick(_ choice: Choice) {
        switch choice {
        case .kit:
            filter.kitOnly.toggle()
        case .mine:
            filter.mine.toggle()
        case .muscle(let name):
            filter.muscle = filter.muscle == name ? nil : name
        }
    }

    private func search() {
        let kit = filter.kitOnly ? app.person?.kit ?? [] : []
        let hits = app.catalogue.search(text, muscle: filter.muscle, kit: kit)
        found = filter.mine ? hits.filter(\.isCustom) : hits.filter(\.isCustom) + hits.filter { !$0.isCustom }
    }

    @ViewBuilder private func empty(_ kit: [String]) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Heading("No matches.", .section)
            let hidden = filter.kitOnly && !filter.mine ? app.catalogue.search(text, muscle: filter.muscle, kit: []).count : 0
            if filter.mine {
                Text("Only exercises you made are showing.")
                    .type(.body)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 8)
                TButton("Show the whole library", kind: .soft, small: true) {
                    filter.mine = false
                }
                .padding(.top, 18)
            } else if hidden > 0 {
                Text("\(Copy.count(hidden, "exercise")) \(hidden == 1 ? "needs" : "need") other kit.")
                    .type(.body)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 8)
                TButton("Show them", kind: .soft, small: true) {
                    filter.kitOnly = false
                }
                .padding(.top, 18)
            } else {
                Text("Try a shorter word, or add it yourself.")
                    .type(.body)
                    .foregroundStyle(palette.text2)
                    .padding(.top, 8)
                TButton("Make your own exercise", kind: .soft, small: true) {
                    app.sheet = .newMove
                }
                .padding(.top, 18)
            }
        }
        .padding(.top, 24)
    }
}

private struct MoveTile: View {
    let move: Move
    let open: () -> Void
    @Environment(\.palette) private var palette

    var body: some View {
        Button(action: open) {
            VStack(alignment: .leading, spacing: 0) {
                Thumb(slug: move.slug)
                    .frame(width: 104, height: 104)
                    .frame(maxWidth: .infinity)
                    .frame(height: 172)
                    .background(palette.surface, in: .rect(cornerRadius: Metrics.radiusLarge))
                    .overlay(alignment: .topLeading) {
                        if move.isCustom {
                            Text("Yours")
                                .type(.caption)
                                .fontWeight(.bold)
                                .foregroundStyle(palette.onAccent)
                                .padding(.horizontal, 11)
                                .frame(minHeight: 26)
                                .background(palette.accent, in: .capsule)
                                .padding(10)
                        }
                    }
                Text(move.name)
                    .type(.bodyStrong)
                    .foregroundStyle(palette.text)
                    .lineLimit(2)
                    .padding(.top, 12)
                Text(MoveWords.line(move))
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
                    .padding(.top, 2)
            }
            .multilineTextAlignment(.leading)
            .frame(maxHeight: .infinity, alignment: .top)
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .accessibilityElement(children: .combine)
        .accessibilityAddTraits(.isButton)
    }
}
