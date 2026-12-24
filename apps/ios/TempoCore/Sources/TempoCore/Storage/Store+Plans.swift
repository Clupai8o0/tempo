import Foundation
import GRDB

extension Store {
    /// Saves a plan and its lines in order; lines no longer in it are removed.
    public func savePlan(_ plan: Plan, now: Date) async throws {
        try await write(now: now) { write in
            try write.put(PlanRow(id: plan.id, name: plan.name))
            let kept = plan.items.map(\.id)
            try write.delete(PlanItemRow.self, where: Column("plan_id") == plan.id && !kept.contains(Column("id")))
            for (position, line) in plan.items.enumerated() {
                try write.put(PlanItemRow(line, planId: plan.id, position: position))
            }
        }
    }

    /// Removes a plan, its week slots and its place as the default.
    public func deletePlan(id: String, now: Date) async throws {
        try await write(now: now) { write in
            try write.setDeleted(PlanRow.self, id: id, true)
            try write.delete(PlanItemRow.self, where: Column("plan_id") == id)
            try write.delete(WeekSlotRow.self, where: Column("plan_id") == id)
            if var person = try PersonRow.live.fetchOne(write.db), person.defaultPlanId == id {
                person.defaultPlanId = nil
                try write.put(person)
            }
        }
    }

    /// Puts a plan on an ISO weekday (1 = Monday); nil makes it a rest day.
    public func setWeekSlot(weekday: Int, planId: String?, now: Date) async throws {
        try await write(now: now) { write in
            guard let planId else {
                try write.delete(WeekSlotRow.self, where: Column("weekday") == weekday)
                return
            }
            guard try PlanRow.live.filter(Column("id") == planId).fetchCount(write.db) == 1 else {
                throw StoreError.notFound
            }
            let old = try WeekSlotRow.live.filter(Column("weekday") == weekday).fetchOne(write.db)
            try write.put(WeekSlotRow(id: old?.id ?? write.newId(), weekday: weekday, planId: planId))
        }
    }

    /// Live plans, oldest first.
    static func plans(_ db: Database) throws -> [Plan] {
        let items = try PlanItemRow.live.order(Column("position"), Column("id")).fetchAll(db)
        let lines = Dictionary(grouping: items, by: \.planId)
        return try PlanRow.live.order(Column("created_at"), Column("id")).fetchAll(db).map { row in
            Plan(id: row.id, name: row.name, items: (lines[row.id] ?? []).map(\.value))
        }
    }

    static func week(_ db: Database) throws -> [Int: String] {
        let rows = try WeekSlotRow.live.fetchAll(db)
        return Dictionary(uniqueKeysWithValues: rows.map { ($0.weekday, $0.planId) })
    }
}
