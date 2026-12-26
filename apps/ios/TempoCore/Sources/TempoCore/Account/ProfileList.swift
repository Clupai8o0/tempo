import Foundation

/// One person on this phone. What they log is in their own database; this is only what the list of people shows.
public struct DeviceProfile: Codable, Identifiable, Hashable, Sendable {
    public let id: String
    public var name: String
    public var avatar: String?
    public var theme: String
    public var lastUsed: Date
    /// Stays after signing out: the workouts here belong to this account from the first sign-in on.
    public var account: Account?
    public var needsSignIn: Bool

    public init(id: String, name: String = "", avatar: String? = nil, theme: String, lastUsed: Date, account: Account? = nil, needsSignIn: Bool = false) {
        self.id = id
        self.name = name
        self.avatar = avatar
        self.theme = theme
        self.lastUsed = lastUsed
        self.account = account
        self.needsSignIn = needsSignIn
    }
}

/// Where one profile keeps its files. The first one is where they were before there were several, so nothing had to move.
public struct ProfilePlace: Hashable, Sendable {
    public let database: URL
    public let pictures: URL
    public let mealPhotos: URL

    public init(id: DeviceProfile.ID, in support: URL) {
        let home = id == ProfileList.firstId ? support : Self.folder(in: support).appending(path: id, directoryHint: .isDirectory)
        database = home.appending(path: "Database", directoryHint: .isDirectory)
        pictures = home.appending(path: "ProgressPictures", directoryHint: .isDirectory)
        mealPhotos = home.appending(path: "MealPhotos", directoryHint: .isDirectory)
    }

    static func folder(in support: URL) -> URL {
        support.appending(path: "Profiles", directoryHint: .isDirectory)
    }

    /// Deletes everything the profile kept. Pictures first, so a failure never leaves one behind with nothing leading to it.
    public func delete(_ files: FileManager = .default) throws {
        for folder in [pictures, mealPhotos, database] where files.fileExists(atPath: folder.path) {
            try files.removeItem(at: folder)
        }
    }
}

/// Everyone on this phone, and who is using it. There is always at least one.
public struct ProfileList: Codable, Hashable, Sendable {
    public static let firstId = "first"

    public private(set) var profiles: [DeviceProfile]
    public private(set) var currentId: DeviceProfile.ID

    public init(first: DeviceProfile) {
        profiles = [first]
        currentId = first.id
    }

    public var current: DeviceProfile {
        profiles.first { $0.id == currentId } ?? profiles[0]
    }

    /// Most recent first.
    public var recent: [DeviceProfile] {
        profiles.sorted { ($0.lastUsed, $0.id) > ($1.lastUsed, $1.id) }
    }

    public func holding(account id: Account.ID) -> DeviceProfile? {
        profiles.first { $0.account?.id == id }
    }

    public mutating func add(_ profile: DeviceProfile) {
        guard !profiles.contains(where: { $0.id == profile.id }) else {
            return
        }
        profiles.append(profile)
    }

    public mutating func use(_ id: DeviceProfile.ID, now: Date) {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else {
            return
        }
        profiles[index].lastUsed = now
        currentId = id
    }

    public mutating func update(_ id: DeviceProfile.ID, _ edit: (inout DeviceProfile) -> Void) {
        if let index = profiles.firstIndex(where: { $0.id == id }) {
            edit(&profiles[index])
        }
    }

    /// The last one stays: a phone with nobody on it could not open.
    public mutating func remove(_ id: DeviceProfile.ID) {
        guard profiles.count > 1 else {
            return
        }
        profiles.removeAll { $0.id == id }
        if currentId == id {
            currentId = recent[0].id
        }
    }

    // MARK: On disk

    private static func file(in support: URL) -> URL {
        support.appending(path: "profiles.json")
    }

    /// False on a phone that never had a list: a fresh install, or one from before there were several people.
    public static func isSaved(in support: URL, files: FileManager = .default) -> Bool {
        files.fileExists(atPath: file(in: support).path)
    }

    /// The saved list. When it is missing or damaged, everyone whose folder is here is put back on it,
    /// so a broken file never hides someone's training.
    public static func load(from support: URL, theme: String, now: Date, files: FileManager = .default) -> ProfileList {
        if let data = try? Data(contentsOf: file(in: support)), let list = try? JSONDecoder().decode(ProfileList.self, from: data),
           list.profiles.contains(where: { $0.id == list.currentId }) {
            return list
        }
        var list = ProfileList(first: DeviceProfile(id: firstId, theme: theme, lastUsed: now))
        let folders = (try? files.contentsOfDirectory(at: ProfilePlace.folder(in: support), includingPropertiesForKeys: nil)) ?? []
        for folder in folders.sorted(by: { $0.lastPathComponent < $1.lastPathComponent }) {
            let id = folder.lastPathComponent
            if files.fileExists(atPath: ProfilePlace(id: id, in: support).database.path) {
                list.add(DeviceProfile(id: id, theme: theme, lastUsed: .distantPast))
            }
        }
        return list
    }

    public func save(to support: URL, files: FileManager = .default) throws {
        try files.createDirectory(at: support, withIntermediateDirectories: true)
        #if os(iOS)
        let options: Data.WritingOptions = [.atomic, .completeFileProtectionUntilFirstUserAuthentication]
        #else
        let options: Data.WritingOptions = .atomic
        #endif
        try JSONEncoder().encode(self).write(to: Self.file(in: support), options: options)
    }
}
