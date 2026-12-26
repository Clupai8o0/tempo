import Foundation
import TempoCore

extension Machine {
    /// "7 to 91 kg, 7 apart", or "5 to 40 lb, 9 weights" when the gaps differ.
    var line: String {
        let first = Copy.number(weights.first ?? 0)
        let last = Copy.number(weights.last ?? 0)
        let gaps = evenStep.map { "\(Copy.number($0)) apart" } ?? Copy.count(weights.count, "weight")
        let extra = addOnText.map { ", plus a \($0) \(unit.rawValue) add-on" } ?? ""
        return "\(first) to \(last) \(unit.rawValue), \(gaps)\(extra)"
    }

    /// Up to three decimals: an add-on can be 0.125.
    var addOnText: String? { addOn.map { String(format: "%g", $0) } }
}

extension AppModel {
    /// Gives an exercise its machine's weights from now on, or takes them away.
    func setMachine(_ machine: Machine?, for slug: String) {
        updatePref(slug) { $0.machine = machine }
    }
}
