import Foundation

/// The moves a person can pick from: the bundled catalogue plus any they made.
public struct Catalogue: Sendable {
    /// Staples first, then by name.
    public let moves: [Move]
    private let index: [String: Int]
    /// Found by slug, never listed: deleted moves that sets and plans still name.
    private var retired: [String: Move] = [:]
    // Folded once at init so a keystroke only compares bytes.
    private let haystacks: [Haystack]

    private struct Haystack: Sendable {
        let name: [UInt8]
        let fullName: [UInt8]
        let all: [UInt8]
    }

    private struct File: Decodable {
        let moves: [Move]
    }

    static var bundledURL: URL? {
        Bundle.module.url(forResource: "moves", withExtension: "json")
    }

    /// Android's 12 short ids to catalogue slugs, for import (docs/22).
    public static let androidIds: [String: String] = [
        "squat": "barbell-full-squat",
        "deadlift": "barbell-deadlift",
        "pushup": "pushups",
        "swing": "one-arm-kettlebell-swings",
        "press": "seated-dumbbell-press",
        "pullup": "pullups",
        "bench": "barbell-bench-press-medium-grip",
        "rdl": "romanian-deadlift",
        "row": "seated-cable-rows",
        "plank": "plank",
        "curl": "dumbbell-bicep-curl",
        "hipthrust": "barbell-hip-thrust",
    ]

    /// Reads the catalogue shipped inside the package.
    public static func bundled() throws -> Catalogue {
        guard let url = bundledURL else {
            throw CocoaError(.fileNoSuchFile)
        }
        let file = try JSONDecoder().decode(File.self, from: Data(contentsOf: url))
        return Catalogue(moves: file.moves)
    }

    /// Builds a catalogue; a later move replaces an earlier one with the same slug.
    public init(moves: [Move]) {
        var bySlug: [String: Move] = [:]
        bySlug.reserveCapacity(moves.count)
        for move in moves {
            bySlug[move.slug] = move
        }
        let keyed = bySlug.values.map { (move: $0, name: Catalogue.fold($0.name)) }
        let sorted = keyed.sorted { a, b in
            if a.move.staple != b.move.staple {
                return a.move.staple
            }
            if a.name != b.name {
                return a.name < b.name
            }
            return a.move.slug < b.move.slug
        }
        self.moves = sorted.map(\.move)
        haystacks = sorted.map { entry in
            // Newlines keep a search word from matching across two fields.
            let full = entry.move.short == nil ? entry.name : Catalogue.fold(entry.move.fullName)
            let all = "\(entry.name)\n\(full)\n\(Catalogue.fold(entry.move.muscle))\n\(Catalogue.fold(entry.move.equipment))"
            return Haystack(name: Array(entry.name.utf8), fullName: Array(full.utf8), all: Array(all.utf8))
        }
        var index: [String: Int] = [:]
        index.reserveCapacity(sorted.count)
        for (position, entry) in sorted.enumerated() {
            index[entry.move.slug] = position
        }
        self.index = index
    }

    /// This catalogue with the person's own moves added. Retired ones are only found by slug.
    public func adding(custom: [Move], retired: [Move] = []) -> Catalogue {
        var merged = Catalogue(moves: moves + custom)
        merged.retired = Dictionary(retired.map { ($0.slug, $0) }, uniquingKeysWith: { _, new in new })
        return merged
    }

    /// The move with this slug, if there is one.
    public subscript(slug: String) -> Move? {
        index[slug].map { moves[$0] } ?? retired[slug]
    }

    /// The move with this slug if it can still be picked, so never a retired one.
    public func listed(_ slug: String) -> Move? {
        index[slug].map { moves[$0] }
    }

    /// Moves matching every word and both filters; names starting with the text come first. Full names count too.
    /// A nil muscle or an empty kit means that filter is off.
    public func search(_ text: String, muscle: String?, kit: [String]) -> [Move] {
        let words = Catalogue.fold(text).split(whereSeparator: \.isWhitespace)
        let needles = words.map { Array($0.utf8) }
        let phrase = Array(words.joined(separator: " ").utf8)
        var leading: [Move] = []
        var others: [Move] = []
        for (move, haystack) in zip(moves, haystacks) {
            if let muscle, move.muscle != muscle {
                continue
            }
            if !kit.isEmpty && !move.fits(kit: kit) {
                continue
            }
            if !needles.allSatisfy({ Catalogue.contains(haystack.all, $0) }) {
                continue
            }
            if !phrase.isEmpty && (haystack.name.starts(with: phrase) || haystack.fullName.starts(with: phrase)) {
                leading.append(move)
            } else {
                others.append(move)
            }
        }
        return leading + others
    }

    private static func fold(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .diacriticInsensitive], locale: nil).lowercased()
    }

    // memmem rather than String.contains, which is far too slow to run on every keystroke.
    private static func contains(_ haystack: [UInt8], _ needle: [UInt8]) -> Bool {
        haystack.withUnsafeBytes { hay in
            needle.withUnsafeBytes { pin in
                memmem(hay.baseAddress, hay.count, pin.baseAddress, pin.count) != nil
            }
        }
    }
}

extension Move {
    /// Whether someone with this kit can do the move. A seated setup overrides everything else.
    public func fits(kit owned: [String]) -> Bool {
        if owned.contains("Seated setup") {
            return seated
        }
        if owned.contains("Full gym") {
            return true
        }
        return owned.contains { kit.contains($0) }
    }
}
