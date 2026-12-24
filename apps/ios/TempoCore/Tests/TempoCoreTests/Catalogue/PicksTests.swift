import Foundation
import Testing
@testable import TempoCore

@Suite("Selection fixtures")
struct PicksTests {
    struct PlanIn: Decodable, Sendable {
        let goal: String
        let kit: [String]
    }

    struct PlanOut: Decodable, Sendable {
        let name: String
        let items: [PickItem]
    }

    struct SwapIn: Decodable, Sendable {
        let slug: String
        let kit: [String]
        let exclude: [String]
        let area: String?
        let limit: Int
    }

    struct HurtIn: Decodable, Sendable {
        let items: [PickItem]
        let area: String
        let kit: [String]
    }

    @Test("Every starter plan case")
    func starterPlans() throws {
        let catalog = try Catalogue.bundled()
        let file = try CatalogueFiles.load(CatalogueFiles.File<PlanIn, PlanOut>.self, "starter_plan.json")
        #expect(file.cases.count == 40)
        for item in file.cases {
            let plan = Picks.starterPlan(goal: item.in.goal, kit: item.in.kit, in: catalog)
            #expect(plan.name == item.out.name, "\(item.name)")
            #expect(plan.items == item.out.items, "\(item.name)")
        }
    }

    @Test("Every swaps case")
    func swaps() throws {
        let catalog = try Catalogue.bundled()
        let file = try CatalogueFiles.load(CatalogueFiles.File<SwapIn, [String]>.self, "swaps.json")
        #expect(file.cases.count == 147)
        for item in file.cases {
            let input = item.in
            let out = Picks.swaps(
                for: input.slug, kit: input.kit, exclude: input.exclude, area: input.area, limit: input.limit, in: catalog
            )
            #expect(out == item.out, "\(item.name)")
        }
    }

    @Test("Every hurt case")
    func hurt() throws {
        let catalog = try Catalogue.bundled()
        let file = try CatalogueFiles.load(CatalogueFiles.File<HurtIn, HurtResult>.self, "hurt.json")
        #expect(file.cases.count == 33)
        for item in file.cases {
            let out = Picks.hurt(items: item.in.items, area: item.in.area, kit: item.in.kit, in: catalog)
            #expect(out.items == item.out.items, "\(item.name)")
            #expect(out.changes == item.out.changes, "\(item.name)")
        }
    }
}
