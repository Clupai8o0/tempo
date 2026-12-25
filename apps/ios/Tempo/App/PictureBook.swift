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
        try? await run { _ in }
    }

    /// Files a picture that was already made small, or puts a deleted one back.
    func keep(_ jpeg: Data, as photo: ProgressPhoto) async throws {
        try await run { try $0.restore(jpeg, as: photo) }
    }

    func change(_ photo: ProgressPhoto, day: LocalDay, pose: PhotoPose) async throws {
        try await run { try $0.change(photo, day: day, pose: pose) }
    }

    /// Hands back the file, so it can be put back.
    func delete(_ photo: ProgressPhoto) async throws -> Data? {
        let folder = folder
        let old = await Task.detached { folder.data(photo) }.value
        try await run { try $0.delete(photo) }
        return old
    }

    func deleteAll() async throws {
        from = [:]
        try await run { try $0.deleteAll() }
    }

    /// Does the work, then shows what is in the folder, whether it worked or not.
    private func run(_ work: @escaping @Sendable (ProgressPhotoStore) throws -> Void) async throws {
        let (turn, now, problem) = await files.run(work)
        // Two changes can come back in either order; the list from the later one stays.
        if turn > applied {
            applied = turn
            all = now
        }
        if let problem {
            throw problem
        }
    }

    /// One change at a time, off the main thread.
    private actor Files {
        let folder: ProgressPhotoStore
        private var turn = 0

        init(folder: ProgressPhotoStore) {
            self.folder = folder
        }

        func run(_ work: @Sendable (ProgressPhotoStore) throws -> Void) -> (Int, [ProgressPhoto], (any Error)?) {
            var problem: (any Error)?
            do {
                try work(folder)
            } catch {
                problem = error
            }
            turn += 1
            return (turn, folder.all(), problem)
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
        guard let store else {
            return false
        }
        let photo = ProgressPhoto(id: store.newId(now: Date()), day: day, pose: pose)
        do {
            try await pictures.keep(jpeg, as: photo)
        } catch {
            LaunchClock.log.error("picture not kept: \(error.localizedDescription, privacy: .public)")
            return false
        }
        Haptics.done()
        show(Toast(icon: "camera", title: "\(pose.title) picture saved", note: Copy.listed(day, today: today), actionTitle: "Undo")) { [weak self] in
            // It may have been moved to another day or side since.
            guard let kept = self?.pictures.all.first(where: { $0.id == photo.id }) else {
                return
            }
            Task {
                _ = try? await self?.pictures.delete(kept)
            }
        }
        return true
    }

    func movePicture(_ photo: ProgressPhoto, day: LocalDay, pose: PhotoPose) {
        Task {
            do {
                try await pictures.change(photo, day: day, pose: pose)
            } catch {
                show(Toast(icon: "x", title: "That did not save", note: "The picture is still where it was."))
            }
        }
    }

    func deletePicture(_ photo: ProgressPhoto) {
        Task { [weak self] in
            guard let self else {
                return
            }
            do {
                let old = try await pictures.delete(photo)
                show(Toast(icon: "trash", title: "Picture deleted", actionTitle: old == nil ? nil : "Undo")) { [weak self] in
                    guard let old else {
                        return
                    }
                    Task {
                        do {
                            try await self?.pictures.keep(old, as: photo)
                        } catch {
                            self?.show(Toast(icon: "x", title: "The picture could not be put back"))
                        }
                    }
                }
            } catch {
                show(Toast(icon: "x", title: "That did not work", note: "The picture is still there. Try again."))
            }
        }
    }
}
