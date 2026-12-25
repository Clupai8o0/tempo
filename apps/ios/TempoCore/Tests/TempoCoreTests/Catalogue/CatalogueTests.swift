import Foundation
import Testing
@testable import TempoCore

@Suite("Catalogue")
struct CatalogueTests {
    static func move(_ slug: String, _ name: String, muscle: String = "Chest", staple: Bool = false) -> Move {
        Move(slug: slug, name: name, muscle: muscle, equipment: "Other", reps: 8, baseKg: 0, staple: staple)
    }

    @Test("The bundle is the catalogue file, with 873 unique moves")
    func bundle() throws {
        let url = try #require(Catalogue.bundledURL)
        #expect(try Data(contentsOf: url) == CatalogueFiles.data("moves.json"))
        let catalog = try Catalogue.bundled()
        #expect(catalog.moves.count == 873)
        #expect(Set(catalog.moves.map(\.slug)).count == 873)
        #expect(catalog["plank"]?.slug == "plank")
        #expect(catalog["nope"] == nil)
    }

    @Test("Android ids match the file")
    func androidIds() throws {
        struct File: Decodable {
            let ids: [String: String]
        }
        let file = try CatalogueFiles.load(File.self, "android_ids.json")
        #expect(Catalogue.androidIds == file.ids)
    }

    @Test("Staples come first, then names")
    func order() throws {
        let catalog = Catalogue(moves: [
            Self.move("c", "Cherry"), Self.move("b", "banana"), Self.move("z", "Zed", staple: true),
        ])
        #expect(catalog.moves.map(\.slug) == ["z", "b", "c"])
    }

    @Test("Words match in any order, ignoring case and accents")
    func words() throws {
        let catalog = try Catalogue.bundled()
        let found = catalog.search("bench dumbbell", muscle: nil, kit: [])
        #expect(found.contains { $0.slug == "dumbbell-bench-press" })
        let other = catalog.search("  DUMBBELL   Bénch ", muscle: nil, kit: [])
        #expect(Set(other.map(\.slug)) == Set(found.map(\.slug)))
        let custom = catalog.adding(custom: [Self.move("custom-1", "Développé")])
        #expect(custom.search("developpe", muscle: nil, kit: []).map(\.slug).contains("custom-1"))
        #expect(custom["custom-1"] != nil)
        #expect(custom.moves.count == 874)
    }

    @Test("A short name is what is shown, listed and sorted by; the full one is still found")
    func shortNames() throws {
        let long = Move(slug: "l", name: "Lying Cable Row - Wide Grip", short: "Cable Row", muscle: "Back", equipment: "Cable", reps: 8, baseKg: 5)
        let catalog = Catalogue(moves: [Self.move("d", "Dip"), long, Self.move("b", "Bird Dog"), Self.move("w", "Wide Lying Hold")])
        #expect(long.name == "Cable Row")
        #expect(catalog.moves.map(\.slug) == ["b", "l", "d", "w"])
        #expect(catalog.search("cable row", muscle: nil, kit: []).map(\.slug) == ["l"])
        #expect(catalog.search("wide grip", muscle: nil, kit: []).map(\.slug) == ["l"])
        #expect(catalog.search("lying", muscle: nil, kit: []).map(\.slug) == ["l", "w"])
        // A word may not match across the two names.
        #expect(catalog.search("rowlying", muscle: nil, kit: []).isEmpty)
        let bundled = try Catalogue.bundled()
        #expect(bundled.moves.allSatisfy { $0.name.count <= 26 })
        #expect(bundled["barbell-bench-press-medium-grip"]?.name == "Bench Press")
    }

    @Test("A deleted exercise keeps its name and is not offered again")
    func retired() throws {
        let gone = Self.move("custom-1", "Sled")
        let catalog = try Catalogue.bundled().adding(custom: [], retired: [gone])
        #expect(catalog["custom-1"] == gone)
        #expect(catalog.listed("custom-1") == nil)
        #expect(!catalog.moves.contains { $0.slug == "custom-1" })
        #expect(!catalog.search("sled", muscle: nil, kit: []).contains { $0.slug == "custom-1" })
    }

    @Test("Words match muscle and equipment too")
    func fields() throws {
        let catalog = try Catalogue.bundled()
        let found = catalog.search("chest cable", muscle: nil, kit: [])
        #expect(!found.isEmpty)
        for word in ["chest", "cable"] {
            #expect(found.allSatisfy { "\($0.name) \($0.muscle) \($0.equipment)".lowercased().contains(word) })
        }
    }

    @Test("Empty text returns everything passing the filters")
    func emptyText() throws {
        let catalog = try Catalogue.bundled()
        #expect(catalog.search("", muscle: nil, kit: []) == catalog.moves)
        #expect(catalog.search("  ", muscle: nil, kit: ["Full gym"]) == catalog.moves)
        #expect(catalog.search("", muscle: "Back", kit: []) == catalog.moves.filter { $0.muscle == "Back" })
        #expect(catalog.search("", muscle: nil, kit: ["Bands"]) == catalog.moves.filter { $0.kit.contains("Bands") })
        #expect(catalog.search("", muscle: nil, kit: ["Seated setup", "Full gym"]) == catalog.moves.filter(\.seated))
    }

    @Test("A name starting with the text ranks first, then staples, then name")
    func ranking() {
        let catalog = Catalogue(moves: [
            Self.move("a", "Incline press", staple: true), Self.move("b", "Press up"),
            Self.move("c", "Press down", staple: true), Self.move("d", "Arm press"), Self.move("e", "Curl"),
        ])
        #expect(catalog.search("press", muscle: nil, kit: []).map(\.slug) == ["c", "b", "a", "d"])
    }

    @Test("Search stays under 4 ms")
    func searchSpeed() throws {
        let catalog = try Catalogue.bundled()
        for text in ["", "p", "bench dumbbell", "zzzz"] {
            let ms = Bench.median {
                _ = catalog.search(text, muscle: nil, kit: [])
            }
            #expect(ms < 4, "\(text): median \(ms) ms")
        }
        let ms = Bench.median {
            _ = catalog.search("press", muscle: "Chest", kit: ["Home dumbbells", "Bands"])
        }
        #expect(ms < 4, "filtered: median \(ms) ms")
    }

    @Test("Loading the bundle stays under 60 ms")
    func loadSpeed() throws {
        let ms = try Bench.median {
            _ = try Catalogue.bundled()
        }
        print("catalogue load median \(ms) ms")
        #expect(ms < 60, "median \(ms) ms")
    }
}
