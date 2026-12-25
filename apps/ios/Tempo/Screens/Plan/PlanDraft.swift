import Foundation
import Observation
import TempoCore

/// The plan being edited. It is written when the person leaves the page, so nobody has to remember to save.
@MainActor
@Observable
final class PlanDraft {
    var plan: Plan
    /// ISO weekdays this plan is trained on.
    var days: Set<Int>
    /// Nil for a new plan.
    @ObservationIgnored let original: Plan?
    /// The whole week as it was, for undo.
    @ObservationIgnored let week: [Int: String]
    /// Set when the plan was deleted, so leaving does not bring it back.
    @ObservationIgnored var dropped = false
    /// What going to the background stored, which may no longer be what is on screen.
    @ObservationIgnored fileprivate var stored: (plan: Plan, days: Set<Int>)?
    /// The days it was on when the page opened.
    @ObservationIgnored fileprivate let firstDays: Set<Int>
    @ObservationIgnored private let newId: () -> String

    init(plan: Plan?, weekday: Int?, week: [Int: String], newId: @escaping () -> String) {
        original = plan
        self.week = week
        self.newId = newId
        self.plan = plan ?? Plan(id: newId(), name: "", items: [])
        firstDays = plan.map { plan in Set(week.filter { $0.value == plan.id }.keys) } ?? Set([weekday].compactMap(\.self))
        days = firstDays
    }

    var changed: Bool {
        days != firstDays || plan != original ?? Plan(id: plan.id, name: "", items: [])
    }

    /// The plan as it is stored: a missing name comes from its day.
    var finished: Plan {
        var done = plan
        done.name = String(plan.name.trimmingCharacters(in: .whitespacesAndNewlines).prefix(60))
        if done.name.isEmpty {
            done.name = days.min().map(Copy.weekday) ?? "My plan"
        }
        return done
    }

    func add(_ move: Move) {
        plan.items.append(PlanLine(id: newId(), exercise: move.slug))
    }

    func update(_ line: PlanLine) {
        if let index = plan.items.firstIndex(where: { $0.id == line.id }) {
            plan.items[index] = line
        }
    }

    func remove(_ line: PlanLine) {
        plan.items.removeAll { $0.id == line.id }
    }

    /// Up is -1, down is 1.
    func move(_ line: PlanLine, by step: Int) {
        guard let index = plan.items.firstIndex(where: { $0.id == line.id }), plan.items.indices.contains(index + step) else {
            return
        }
        plan.items.swapAt(index, index + step)
    }
}

extension AppModel {
    func openDraft(planId: String?, weekday: Int?) {
        guard let store, draft == nil else {
            return
        }
        let plan = planId.flatMap { id in app.plans.first { $0.id == id } }
        draft = PlanDraft(plan: plan, weekday: weekday, week: app.week) {
            store.newId(now: Date())
        }
    }

    /// Leaving the page: keep what changed and offer the way back.
    func closeDraft() {
        guard let draft else {
            return
        }
        self.draft = nil
        guard !draft.dropped else {
            return
        }
        guard draft.changed, !draft.plan.items.isEmpty else {
            takeBack(draft)
            if draft.changed {
                let title = draft.original == nil ? "Not saved" : "Nothing changed"
                show(Toast(icon: "x", title: title, note: "A plan needs at least one exercise."))
            }
            return
        }
        save(draft)
        show(Toast(title: "\(draft.finished.name) saved", actionTitle: "Undo")) { [weak self] in
            self?.undo(draft)
        }
    }

    /// Writes the draft without closing it, for when the app goes to the background.
    func keepDraft() {
        guard let draft, !draft.dropped else {
            return
        }
        if draft.changed, !draft.plan.items.isEmpty {
            save(draft)
        } else {
            takeBack(draft)
        }
    }

    /// The edits were undone by hand, so a copy stored on the way to the background goes too.
    private func takeBack(_ draft: PlanDraft) {
        if draft.stored != nil {
            undo(draft)
            draft.stored = nil
        }
    }

    private func save(_ draft: PlanDraft) {
        let plan = draft.finished
        let days = draft.days
        let week = draft.week
        let taken = draft.stored?.days ?? []
        draft.stored = (draft.plan, days)
        change { store in
            let now = Date()
            try await store.savePlan(plan, now: now)
            for weekday in 1...7 {
                if days.contains(weekday) {
                    try await store.setWeekSlot(weekday: weekday, planId: plan.id, now: now)
                } else if week[weekday] == plan.id {
                    try await store.setWeekSlot(weekday: weekday, planId: nil, now: now)
                } else if taken.contains(weekday) {
                    try await store.setWeekSlot(weekday: weekday, planId: week[weekday], now: now)
                }
            }
        }
    }

    private func undo(_ draft: PlanDraft) {
        let original = draft.original
        let id = draft.plan.id
        let week = draft.week
        // Only the days this plan had or took: the rest of the week may have moved on since.
        let touched = (original == nil ? [] : draft.firstDays).union(draft.stored?.days ?? [])
        change { store in
            let now = Date()
            if let original {
                try await store.savePlan(original, now: now)
            } else {
                try await store.deletePlan(id: id, now: now)
            }
            for weekday in touched {
                try await store.setWeekSlot(weekday: weekday, planId: week[weekday], now: now)
            }
        }
    }

    /// Deletes the plan that is open, as it was before it was opened.
    func deletePlan(_ draft: PlanDraft) {
        guard let plan = draft.original else {
            return
        }
        draft.dropped = true
        takeBack(draft)
        let week = draft.week
        let wasDefault = person?.defaultPlanId == plan.id
        change { try await $0.deletePlan(id: plan.id, now: Date()) }
        show(Toast(icon: "trash", title: "\(plan.name) deleted", actionTitle: "Undo")) { [weak self] in
            self?.change { store in
                let now = Date()
                try await store.savePlan(plan, now: now)
                for weekday in 1...7 where week[weekday] == plan.id {
                    try await store.setWeekSlot(weekday: weekday, planId: plan.id, now: now)
                }
            }
            if wasDefault {
                self?.updatePerson { $0.defaultPlanId = plan.id }
            }
        }
    }

    /// Adds a move to today only.
    func addExtraMove(_ slug: String) {
        change { store in
            try await store.updateDayFlag(now: Date(), zone: .current) { day in
                if !day.extraMoves.contains(slug) {
                    day.extraMoves.append(slug)
                }
            }
        }
    }

    func removeExtraMove(_ slug: String) {
        change { store in
            try await store.updateDayFlag(now: Date(), zone: .current) { day in
                day.extraMoves.removeAll { $0 == slug }
            }
        }
    }
}
