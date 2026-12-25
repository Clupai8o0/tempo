import Foundation
import Observation
import TempoCore

/// The progress pictures on this phone. They are files and nothing else: no row in the database points at them,
/// so an export can never carry one out.
@MainActor
@Observable
final class PictureBook {
    /// Oldest first.
    private(set) var all: [ProgressPhoto] = []
    /// The picture to compare the newest one with, by side; the oldest one until something is picked.
    var from: [PhotoPose: ProgressPhoto.ID] = [:]
    /// The side being looked at; the first one there is until something is picked.
    var side: PhotoPose?
    /// Goes up with every "Delete everything".
    private(set) var era = 0

    let folder: ProgressPhotoStore
    @ObservationIgnored private let files: Files
    @ObservationIgnored private var applied = 0

    init() {
        folder = ProgressPhotoStore(folder: Self.place)
        files = Files(folder: folder)
    }

    private static var place: URL {
        #if DEBUG
        if Demo.name != nil {
            return .temporaryDirectory.appending(path: "DemoPictures")
        }
        #endif
        return .applicationSupportDirectory.appending(path: "ProgressPictures")
    }

    func on(_ day: LocalDay) -> [ProgressPhoto] {
        all.filter { $0.day == day }
    }

    func load() async {
        _ = try? await run { _ in }
    }

    /// Files a picture that was already made small, or puts a deleted one back.
    /// `era` is the one the work began in: a picture from before "Delete everything" is not brought back after it.
    func keep(_ jpeg: Data, as photo: ProgressPhoto, era: Int) async throws {
        try await run(era: era) { try $0.restore(jpeg, as: photo) }
    }

    func change(_ photo: ProgressPhoto, day: LocalDay, pose: PhotoPose) async throws {
        try await run { store in
            _ = try store.change(Self.current(photo, in: store) ?? photo, day: day, pose: pose)
        }
    }

    /// Hands back the picture and its file, so it can be put back. Nil when there was nothing left to delete.
    /// It is found by its id, because it may have been moved to another day or side since it was shown.
    func delete(_ photo: ProgressPhoto) async throws -> (photo: ProgressPhoto, jpeg: Data?)? {
        try await run { store in
            guard let kept = Self.current(photo, in: store) else {
                return nil
            }
            let jpeg = store.data(kept)
            try store.delete(kept)
            return (kept, jpeg)
        }
    }

    func deleteAll() async throws {
        from = [:]
        side = nil
        era += 1
        try await run(closing: true) { try $0.deleteAll() }
    }

    nonisolated private static func current(_ photo: ProgressPhoto, in store: ProgressPhotoStore) -> ProgressPhoto? {
        store.all().first { $0.id == photo.id }
    }

    /// Does the work, then shows what is in the folder, whether it worked or not.
    @discardableResult
    private func run<T: Sendable>(
        era started: Int? = nil, closing: Bool = false, _ work: @escaping @Sendable (ProgressPhotoStore) throws -> T
    ) async throws -> T {
        let (turn, now, result) = await files.run(era: started ?? era, closing: closing, work)
        // Two changes can come back in either order; the list from the later one stays.
        if turn > applied {
            applied = turn
            all = now
        }
        return try result.get()
    }

    /// The pictures this belonged to were all deleted in the meantime.
    private struct Closed: Error {}

    /// One change at a time, off the main thread.
    private actor Files {
        let folder: ProgressPhotoStore
        private var turn = 0
        private var era = 0

        init(folder: ProgressPhotoStore) {
            self.folder = folder
        }

        func run<T: Sendable>(
            era started: Int, closing: Bool, _ work: @Sendable (ProgressPhotoStore) throws -> T
        ) -> (Int, [ProgressPhoto], Result<T, any Error>) {
            if closing {
                era = max(era, started)
            }
            let result = Result {
                guard closing || started >= era else {
                    throw Closed()
                }
                return try work(folder)
            }
            turn += 1
            return (turn, folder.all(), result)
        }
    }
}

/// Saving, moving and undoing pictures, the same way from every screen.
extension AppModel {
    /// Today for a picture taken now, on the same day a weigh-in would be filed.
    func pictureDay(_ taken: Date?) -> LocalDay {
        min(FoodDay.day(of: taken ?? Date(), in: .current), app.food.day)
    }

    /// False when the phone could not keep it, so the sheet can stay open.
    func addPicture(_ jpeg: Data, day: LocalDay, pose: PhotoPose) async -> Bool {
        guard let store, app.person != nil else {
            return false
        }
        let photo = ProgressPhoto(id: store.newId(now: Date()), day: day, pose: pose)
        let era = pictures.era
        do {
            try await pictures.keep(jpeg, as: photo, era: era)
        } catch {
            LaunchClock.log.error("picture not kept: \(PictureWords.fault(error), privacy: .public)")
            return false
        }
        guard era == pictures.era else {
            return false
        }
        Haptics.done()
        show(Toast(icon: "camera", title: "\(pose.title) picture saved", note: Copy.listed(day, today: today), actionTitle: "Undo")) { [weak self] in
            Task {
                _ = try? await self?.pictures.delete(photo)
            }
        }
        return true
    }

    func movePicture(_ photo: ProgressPhoto, day: LocalDay, pose: PhotoPose) {
        let era = pictures.era
        Task {
            do {
                try await pictures.change(photo, day: day, pose: pose)
            } catch {
                // Deleted along with everything else: nothing to say about it.
                guard era == pictures.era else {
                    return
                }
                show(Toast(icon: "x", title: "That did not save", note: "The picture is still where it was."))
            }
        }
    }

    func deletePicture(_ photo: ProgressPhoto) {
        let era = pictures.era
        Task { [weak self] in
            guard let self else {
                return
            }
            do {
                guard let gone = try await pictures.delete(photo), era == pictures.era else {
                    return
                }
                show(Toast(icon: "trash", title: "Picture deleted", actionTitle: gone.jpeg == nil ? nil : "Undo")) { [weak self] in
                    guard let jpeg = gone.jpeg else {
                        return
                    }
                    Task {
                        do {
                            try await self?.pictures.keep(jpeg, as: gone.photo, era: era)
                        } catch {
                            guard era == self?.pictures.era else {
                                return
                            }
                            self?.show(Toast(icon: "x", title: "The picture could not be put back"))
                        }
                    }
                }
            } catch {
                guard era == pictures.era else {
                    return
                }
                show(Toast(icon: "x", title: "That did not work", note: "The picture is still there. Try again."))
            }
        }
    }
}
