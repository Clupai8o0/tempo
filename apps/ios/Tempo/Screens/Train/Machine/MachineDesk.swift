#if FOOD_AI
import Foundation
import Observation
import TempoCore
import UIKit

/// Photos of machines on their way to becoming weights. A read goes on while the person trains, whatever is on screen.
/// Photos are only held in memory, and only until they are read.
@MainActor
@Observable
final class MachineDesk {
    enum Read: Equatable {
        case reading
        case found(Machine, sure: Bool)
        /// The photo was read, but there were no weights to use, with a sentence for the person.
        case nothing(String)
        case failed(ReadProblem)
    }

    /// The latest read of each exercise's machine, until it is used or put away.
    private(set) var reads: [String: Read] = [:]
    @ObservationIgnored private var photos: [String: Data] = [:]
    @ObservationIgnored private var tasks: [String: Task<Void, Never>] = [:]

    /// Starts a read and returns at once. `done` is called when it ends, unless a newer photo took its place.
    func read(_ jpeg: Data, for slug: String, unit: WeightUnit, done: @escaping (Read) -> Void) {
        tasks[slug]?.cancel()
        photos[slug] = jpeg
        reads[slug] = .reading
        // Half a minute more from iOS, for a phone that is locked between sets.
        let grace = Grace("machine-photo")
        tasks[slug] = Task {
            let read = await Self.read(jpeg, unit: unit)
            grace.end()
            guard !Task.isCancelled else {
                return
            }
            if case .failed(let problem) = read, problem.canRetry {
                // Kept for another try.
            } else {
                photos[slug] = nil
            }
            tasks[slug] = nil
            reads[slug] = read
            done(read)
        }
    }

    /// Tries the same photo again.
    func retry(_ slug: String, unit: WeightUnit, done: @escaping (Read) -> Void) {
        if let jpeg = photos[slug] {
            read(jpeg, for: slug, unit: unit, done: done)
        }
    }

    func putAway(_ slug: String) {
        tasks[slug]?.cancel()
        tasks[slug] = nil
        photos[slug] = nil
        reads[slug] = nil
    }

    func putAllAway() {
        for slug in reads.keys {
            putAway(slug)
        }
    }

    /// Exercises whose photo could not be sent, usually for want of signal in a basement gym.
    var unsent: [String] {
        reads.filter { $0.value == .failed(.offline) && photos[$0.key] != nil }.map(\.key).sorted()
    }

    private static func read(_ jpeg: Data, unit: WeightUnit) async -> Read {
        do {
            let reading = try await MealReader.current.machine(jpeg: jpeg, unit: unit)
            if let machine = reading.machine(unit: unit) {
                return .found(machine, sure: reading.sure)
            }
            return .nothing(words(reading.kind))
        } catch {
            return .failed((error as? ReadProblem) ?? .unavailable)
        }
    }

    private static func words(_ kind: MachineReading.Kind) -> String {
        switch kind {
        case .unmarked:
            return "This stack numbers its plates but does not say what they weigh."
        case .plates:
            return "This one takes loose plates, so the usual weight steps stay."
        case .stack, .dumbbells, .none:
            return "The weights were not readable. Try closer up, with the whole stack in."
        }
    }
}

/// Extra running time from iOS, given back once.
@MainActor
private final class Grace {
    private var id = UIBackgroundTaskIdentifier.invalid

    init(_ name: String) {
        id = UIApplication.shared.beginBackgroundTask(withName: name) { [weak self] in
            MainActor.assumeIsolated {
                self?.end()
            }
        }
    }

    func end() {
        if id != .invalid {
            UIApplication.shared.endBackgroundTask(id)
            id = .invalid
        }
    }
}

extension AppModel {
    /// Reads a photo of a machine behind whatever the person does next, and tells them when it is done.
    func readMachine(_ jpeg: Data, for slug: String) {
        guard UserDefaults.standard.bool(forKey: MachineConsent.key) else {
            return
        }
        machines.read(jpeg, for: slug, unit: unit) { [weak self] in self?.machineRead($0, for: slug) }
    }

    func retryMachine(_ slug: String) {
        guard UserDefaults.standard.bool(forKey: MachineConsent.key) else {
            return machines.putAway(slug)
        }
        machines.retry(slug, unit: unit) { [weak self] in self?.machineRead($0, for: slug) }
    }

    /// Photos that had no signal are sent when the app is opened again.
    func sendMachinePhotos() {
        for slug in machines.unsent {
            retryMachine(slug)
        }
    }

    private func machineRead(_ read: MachineDesk.Read, for slug: String) {
        let name = catalogue[slug]?.name ?? "Your machine"
        switch read {
        case .found(let machine, _):
            Haptics.success()
            show(Toast(icon: "camera", title: "Found the weights", note: "\(name): \(machine.line)", actionTitle: "Look")) { [weak self] in
                self?.sheet = .machine(slug)
            }
        case .nothing:
            show(Toast(icon: "camera", title: "No weights found", note: name))
        case .failed:
            show(Toast(icon: "x", title: "The photo was not read", note: name))
        case .reading:
            break
        }
    }
}
#endif
