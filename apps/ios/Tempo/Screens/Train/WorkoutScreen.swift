import SwiftUI
import TempoCore

/// The live session. A slide at the bottom or a tap on its check logs a set; a tap on a number brings up its dials.
struct WorkoutScreen: View {
    let model: WorkoutModel
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.calm) private var calm

    var body: some View {
        let open = model.open
        let next = open.nextSet.flatMap { model.set($0)?.id }
        let plan = open.planId.flatMap { id in app.app.plans.first { $0.id == id } }
        let progress = open.progress
        ScrollViewReader { scroller in
            ScrollView {
                LazyVStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(open.blocks.enumerated()), id: \.element.id) { index, block in
                        BlockView(
                            block: block, index: index, blocks: open.blocks.count, facts: model.facts[block.exercise],
                            planned: plan?.items.first { $0.exercise == block.exercise }, move: app.catalogue[block.exercise],
                            quiet: open.quiet, unit: app.unit, nextId: next, ratingId: model.ratingId,
                            hold: open.hold.flatMap { $0.block == index ? $0 : nil }, dialId: model.dialId, model: model
                        )
                        .equatable()
                        .id(block.id)
                    }
                    TButton("Add an exercise", icon: "plus", kind: .soft, fill: true) {
                        app.sheet = .addMove()
                    }
                    .padding(.top, 40)
                    // While sets are left the slide has the bottom of the screen, so ending early is down here.
                    if open.nextSet != nil && progress.done > 0 {
                        finish(progress, kind: .ghost)
                            .padding(.top, 10)
                    }
                }
                .padding(.horizontal, Metrics.gutter)
                .padding(.bottom, 32)
            }
            .scrollIndicators(.hidden)
            .onChange(of: model.focusId) { old, id in
                scroll(to: id, from: old, with: scroller)
            }
            .onChange(of: model.dialId) { _, id in
                guard let id else {
                    return
                }
                // After the pad has taken its room, so the set it changes is not left under it.
                Task {
                    try? await Task.sleep(for: .milliseconds(60))
                    withAnimation(Motion.pick(Motion.inOut, calm: calm)) {
                        scroller.scrollTo(id)
                    }
                }
            }
        }
        .safeAreaInset(edge: .top, spacing: 0) {
            topBar(open, progress: progress)
        }
        .safeAreaInset(edge: .bottom, spacing: 0) {
            VStack(spacing: 10) {
                if let rest = model.rest {
                    RestPill(rest: rest, next: model.nextShort, model: model)
                        .id(rest.end)
                        .transition(.move(edge: .bottom).combined(with: .opacity))
                }
                foot(open, progress)
            }
            .animation(Motion.pick(Motion.slow, calm: calm), value: model.rest == nil)
            .animation(Motion.pick(Motion.slow, calm: calm), value: model.dialAt)
        }
        .onAppear {
            Haptics.prepare()
        }
    }

    private func topBar(_ open: OpenWorkout, progress: WorkoutProgress) -> some View {
        HStack(spacing: 0) {
            IconButton("x", label: "Close the workout") {
                if progress.done == 0 && !model.touched {
                    Task {
                        await model.leave()
                    }
                } else {
                    app.sheet = .leave
                }
            }
            .frame(width: 64, alignment: .leading)
            VStack(spacing: 1) {
                Text(open.planName ?? "Workout")
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .lineLimit(1)
                Text(timerInterval: open.startedAt...open.startedAt.addingTimeInterval(86_400), countsDown: false)
                    .type(.mono)
                    .monospacedDigit()
                    .accessibilityLabel("Time so far")
                    .accessibilityValue(
                        Text(timerInterval: open.startedAt...open.startedAt.addingTimeInterval(86_400), countsDown: false)
                    )
            }
            .frame(maxWidth: .infinity)
            Text("\(progress.done)/\(progress.total)")
                .type(.smallStrong)
                .monospacedDigit()
                .foregroundStyle(palette.text2)
                .lineLimit(1)
                .minimumScaleFactor(0.5)
                .frame(width: 64, alignment: .trailing)
                .accessibilityLabel("\(progress.done) of \(progress.total) sets done")
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.vertical, 10)
        .background(palette.bg)
    }

    /// The next set to slide, with the dials over it when a number was tapped. Once every set is in: finish.
    @ViewBuilder private func foot(_ open: OpenWorkout, _ progress: WorkoutProgress) -> some View {
        let dialled = model.dialAt
        VStack(spacing: 18) {
            if let at = dialled, let set = model.set(at) {
                let block = open.blocks[at.block]
                let last = model.facts[block.exercise]?.lastSets
                DialPad(
                    set: set, at: at, sets: block.sets.count, move: app.catalogue[block.exercise], last: last?[safe: at.set] ?? last?.last,
                    unit: app.unit, step: model.weightStep(at), machine: model.machine(at), model: model
                )
                .id(set.id)
                .transition(.opacity)
            }
            if open.hold == nil, let at = dialled ?? open.nextSet, let set = model.set(at) {
                let move = app.catalogue[open.blocks[at.block].exercise]
                let words = SetWords(move: move, unit: app.unit).one(set.fact)
                let hold = move?.hold == true
                LogSlider(
                    title: "Slide to \(hold ? "start" : "log") \(words)",
                    note: dialled == nil ? "\(move?.name ?? "Exercise"), set \(at.set + 1)" : nil,
                    spoken: "\(hold ? "Start" : "Log") set \(at.set + 1), \(move?.name ?? "exercise"), \(words)", icon: hold ? "play" : "check"
                ) {
                    if hold {
                        model.startHold(at)
                    } else {
                        model.tick(at)
                    }
                }
            } else if open.hold == nil {
                finish(progress)
            }
        }
        .padding(.horizontal, Metrics.gutter)
        .padding(.top, dialled == nil ? 12 : 16)
        .padding(.bottom, 12)
        .frame(maxWidth: .infinity)
        .background {
            UnevenRoundedRectangle(topLeadingRadius: dialled == nil ? 0 : Metrics.radiusCard, topTrailingRadius: dialled == nil ? 0 : Metrics.radiusCard)
                .fill(dialled == nil ? palette.bg : palette.surface)
                .ignoresSafeArea(edges: .bottom)
        }
    }

    private func finish(_ progress: WorkoutProgress, kind: TButton.Kind = .accent) -> some View {
        TButton(progress.done == 0 ? "Tick a set to finish" : "Finish, \(Copy.count(progress.done, "set")) logged", kind: kind, fill: true) {
            if progress.done < progress.total {
                app.sheet = .finish
            } else {
                Task {
                    await model.finish()
                }
            }
        }
        .disabled(progress.done == 0 || model.finishing)
        .accessibilityIdentifier("finish")
    }

    /// The same move keeps its place; a new move comes to the top with its picture and last time.
    private func scroll(to id: String?, from old: String?, with scroller: ScrollViewProxy) {
        guard let id, let at = model.position(of: id) else {
            return
        }
        let block = model.open.blocks[at.block]
        let same = old.map { old in block.sets.contains { $0.id == old } } ?? (at.block == 0)
        withAnimation(Motion.pick(Motion.inOut, calm: calm)) {
            if same {
                scroller.scrollTo(id)
            } else {
                scroller.scrollTo(block.id, anchor: .top)
            }
        }
    }
}

/// One move with its sets.
private struct BlockView: View, Equatable {
    let block: WorkoutBlock
    let index: Int
    let blocks: Int
    let facts: MoveFacts?
    let planned: PlanLine?
    let move: Move?
    let quiet: Bool
    let unit: WeightUnit
    let nextId: String?
    let ratingId: String?
    let hold: HoldTimer?
    let dialId: String?
    let model: WorkoutModel
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette
    @Environment(\.dynamicTypeSize) private var typeSize

    nonisolated static func == (a: BlockView, b: BlockView) -> Bool {
        a.block == b.block && a.index == b.index && a.blocks == b.blocks && a.facts == b.facts && a.planned == b.planned
            && a.move == b.move && a.quiet == b.quiet && a.unit == b.unit && a.hold == b.hold
            && a.mine(a.nextId) == b.mine(b.nextId) && a.mine(a.ratingId) == b.mine(b.ratingId) && a.mine(a.dialId) == b.mine(b.dialId)
    }

    /// Only an id in this block matters to it.
    private nonisolated func mine(_ id: String?) -> String? {
        block.sets.contains { $0.id == id } ? id : nil
    }

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            head
                .padding(.bottom, 18)
            if let hold, block.sets.indices.contains(hold.set) {
                HoldRing(timer: hold, model: model)
                    .id(hold.startedAt)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 12)
            }
            VStack(alignment: .leading, spacing: 8) {
                ForEach(Array(block.sets.enumerated()), id: \.element.id) { number, set in
                    SetRow(
                        set: set, at: SetPosition(block: index, set: number), isNext: set.id == nextId, traits: move?.traits,
                        previousBest: facts?.record.heaviestKg, unit: unit, rating: set.id == ratingId, running: hold?.set == number,
                        dialled: set.id == dialId, model: model
                    )
                    .equatable()
                    .id(set.id)
                }
            }
            links
            #if FOOD_AI
            // Below the sets, so nothing moves under a thumb when it appears.
            MachineCard(slug: block.exercise)
            #endif
        }
        .padding(.top, 32)
    }

    private var head: some View {
        HStack(alignment: .bottom, spacing: 12) {
            VStack(alignment: .leading, spacing: 6) {
                Heading(move?.name ?? "Exercise", .title)
                    .accessibilityAddTraits(.isHeader)
                if let target {
                    HStack(spacing: 4) {
                        if planned != nil {
                            Text("Plan")
                                .foregroundStyle(palette.text2)
                        }
                        Text(target)
                            .fontWeight(.semibold)
                    }
                    .type(.small)
                    .accessibilityElement(children: .combine)
                }
                Text(history)
                    .type(.small)
                    .foregroundStyle(palette.muted)
                if let bump {
                    Text(bump)
                        .type(.small)
                        .foregroundStyle(palette.accent)
                }
            }
            .frame(maxWidth: .infinity, minHeight: typeSize < .accessibility1 ? 96 : 0, alignment: .bottomLeading)
            if typeSize < .accessibility1 {
                Button {
                    app.sheet = .move(block.exercise, .workout(block: index))
                } label: {
                    Thumb(slug: block.exercise)
                        .frame(width: 92, height: 96)
                        .contentShape(.rect)
                }
                .buttonStyle(.press)
                .accessibilityLabel("How to do it")
            }
        }
    }

    private var words: SetWords { SetWords(move: move, unit: unit) }

    private var target: String? {
        if let planned {
            // What the plan says, whatever the sets have been changed to since.
            let next = move.flatMap { app.app.prefill(planned, move: $0, on: app.today).first }
            return words.plan(sets: planned.sets, reps: planned.reps, weightKg: planned.weightKg ?? next?.weightKg)
        }
        guard let first = block.sets.first else {
            return nil
        }
        return words.plan(sets: block.sets.count, reps: first.reps, weightKg: first.weightKg)
    }

    private var history: String {
        guard let facts, !facts.lastSets.isEmpty else {
            return move?.traits.isLoaded == true
                ? "First time. Pick a weight you could lift 12 times." : "First time. This becomes your starting point."
        }
        let last = "Last time \(words.many(facts.lastSets))"
        return quiet ? "\(last). Lighter today, on purpose." : last
    }

    private var bump: String? {
        guard !quiet, let kg = facts?.bumpKg, kg > 0 else {
            return nil
        }
        if facts?.machine != nil {
            return facts?.bumpWhy == "rpe" ? "Next weight up, top sets had room left" : "Next weight up, felt easy last time"
        }
        return facts?.bumpWhy == "rpe" ? "+\(unit.full(kg)), top sets had room left" : "+\(unit.full(kg)), felt easy last time"
    }

    /// Moves done on something with a pin. Any other loaded move has it in the menu.
    private var hasMachine: Bool {
        move?.hold == false && ["Machine", "Cable"].contains(move?.equipment)
    }

    #if FOOD_AI
    private static let machineTitle = "Scan machine"
    #else
    private static let machineTitle = "Set machine"
    #endif

    private var links: some View {
        HStack(spacing: 22) {
            LinkButton("Add a set") {
                model.addSet(block: index)
            }
            .disabled(block.sets.count >= 20)
            LinkButton("Swap") {
                app.sheet = .swap(block: index)
            }
            // At the largest sizes there is only room for it in the menu.
            if hasMachine && facts?.machine == nil && typeSize < .accessibility1 {
                LinkButton(Self.machineTitle) {
                    app.sheet = .machine(block.exercise)
                }
                .accessibilityIdentifier("scan-machine")
            }
            Spacer(minLength: 0)
            Menu {
                // At this size the picture that opens it is not shown.
                if typeSize >= .accessibility1 {
                    Button("How to do it", systemImage: "figure.strengthtraining.traditional") {
                        app.sheet = .move(block.exercise, .workout(block: index))
                    }
                }
                Button("Type your sets", systemImage: "keyboard") {
                    app.sheet = .shorthand(block: index)
                }
                Button("Weight step and rest", systemImage: "timer") {
                    app.sheet = .movePrefs(block.exercise)
                }
                if move?.hold == false && move?.traits.isLoaded == true {
                    Button("Weights on the machine", systemImage: "scalemass") {
                        app.sheet = .machine(block.exercise)
                    }
                }
                if block.sets.count > 1 && block.sets.contains(where: { !$0.isDone }) {
                    Button("Remove a set", systemImage: "minus") {
                        model.removeLastSet(block: index)
                    }
                }
                if index > 0 {
                    Button("Move up", systemImage: "arrow.up") {
                        model.moveBlock(from: index, to: index - 1)
                    }
                }
                if index < blocks - 1 {
                    Button("Move down", systemImage: "arrow.down") {
                        model.moveBlock(from: index, to: index + 1)
                    }
                }
                Button("Remove exercise", systemImage: "trash", role: .destructive) {
                    model.removeMove(block: index)
                }
            } label: {
                Icon("more", size: 22)
                    .foregroundStyle(palette.text2)
                    .frame(width: Metrics.tap, height: Metrics.tap)
                    .contentShape(.rect)
            }
            .accessibilityLabel("More for \(move?.name ?? "this exercise")")
        }
        .padding(.leading, 26)
        .padding(.top, 4)
    }
}
