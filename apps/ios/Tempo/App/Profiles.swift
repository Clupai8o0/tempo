import Foundation
import Observation
import TempoCore

enum SignInOutcome: Hashable {
    /// This person now has an account, or is signed in to it again.
    case signedIn(DeviceProfile)
    /// That account already belongs to someone on this phone, and they are signed in again.
    case alreadyHere(DeviceProfile)
    /// The sign-in page was closed.
    case cancelled
}

/// Everyone who trains on this phone, and the one whose training is open. Each has their own files, settings and sign-in,
/// and an `AppModel` only ever sees one of them.
@MainActor
@Observable
final class Profiles {
    private var list: ProfileList
    /// The open person's app. A new one is made on every switch, so nothing of the last person can stay on screen.
    private(set) var app: AppModel
    /// Signing in, switching and removing happen one at a time.
    private(set) var isBusy = false

    /// Most recent first.
    var all: [DeviceProfile] { list.recent }
    var currentId: DeviceProfile.ID { list.currentId }
    var current: DeviceProfile { list.current }
    /// The current person has an account and its sign-in still works.
    var isSignedIn: Bool { current.account != nil && !current.needsSignIn }

    @ObservationIgnored private let support: URL
    @ObservationIgnored private let caller: any ServerCalling
    @ObservationIgnored private let server: TempoServer
    @ObservationIgnored private let page = SignInPage()
    @ObservationIgnored private let sessions: Sessions

    init() {
        var support = URL.applicationSupportDirectory
        var caller: any ServerCalling = ServerCaller()
        var saved: ProfileList?
        #if DEBUG
        if Demo.name != nil {
            support = .temporaryDirectory.appending(path: "Demo", directoryHint: .isDirectory)
            saved = Demo.people()
            if Demo.fakesServer {
                caller = DemoServer()
            }
        }
        #endif
        let isNew = saved == nil && !ProfileList.isSaved(in: support)
        if isNew {
            Keychain.clearAll()
        }
        // The colours of the last run, from before there was a list.
        let theme = UserDefaults.standard.string(forKey: "theme") ?? Palette.named(nil).id
        let list = saved ?? ProfileList.load(from: support, theme: theme, now: Date())
        let server = ServerCaller.server
        let sessions = Sessions(server: server, caller: caller)
        self.support = support
        self.caller = caller
        self.server = server
        self.sessions = sessions
        self.list = list
        app = AppModel(list.current, support: support, session: sessions[list.currentId])
        attach()
        if isNew {
            save()
        }
    }

    // MARK: Switching

    func switchTo(_ id: DeviceProfile.ID) async {
        guard id != currentId, !isBusy, list.profiles.contains(where: { $0.id == id }) else {
            return
        }
        isBusy = true
        defer { isBusy = false }
        guard await app.close() else {
            app.show(Toast(icon: "x", title: "Your workout is still saving", note: "Try again in a moment."))
            return
        }
        open(id)
    }

    private func open(_ id: DeviceProfile.ID) {
        list.use(id, now: Date())
        save()
        app = AppModel(list.current, support: support, session: sessions[id])
        attach()
    }

    /// Keeps the list in step with what happens in the open app.
    private func attach() {
        let id = currentId
        if current.account == nil {
            // Left over when the app was stopped halfway through signing in or out, or the Keychain would not clear.
            let session = sessions[id]
            Task {
                await session.forget()
            }
        }
        app.personChanged = { [weak self] person in
            self?.edit(id) {
                $0.name = person.displayName
                $0.avatar = person.avatar
                $0.theme = person.theme
            }
        }
        app.signedOut = { [weak self] in
            self?.edit(id) { $0.needsSignIn = true }
        }
        app.emptying = { [weak self] in
            await self?.leave(id)
        }
        app.emptied = { [weak self] in
            await self?.emptied(id)
        }
    }

    private func edit(_ id: DeviceProfile.ID, _ change: (inout DeviceProfile) -> Void) {
        let before = list
        list.update(id, change)
        if list != before {
            save()
        }
    }

    /// The list only says who is here. If it cannot be written, their files are still found the next time.
    @discardableResult
    private func save() -> Bool {
        #if DEBUG
        if Demo.name != nil {
            return true
        }
        #endif
        do {
            try list.save(to: support)
            return true
        } catch {
            LaunchClock.log.error("profiles not saved: \(error.localizedDescription, privacy: .public)")
            return false
        }
    }

    // MARK: Signing in

    /// Signs the current person in. What they logged so far goes to that account.
    func signIn() async throws -> SignInOutcome {
        try await alone {
            guard let (account, tokens) = try await askServer() else {
                return .cancelled
            }
            let id = currentId
            if let other = list.holding(account: account.id), other.id != id {
                return .alreadyHere(try await renew(other.id, account, tokens))
            }
            // The same email with a new id is an account that was deleted and made again: still the same person.
            if let bound = current.account, bound.id != account.id, bound.email.lowercased() != account.email.lowercased() {
                await AccountSession.revoke(tokens, server: server, caller: caller)
                throw AccountProblem.otherAccount(bound.email)
            }
            // The list can have lost whose training this is; the training itself never forgets.
            var isFirst = false
            do {
                isFirst = try await app.bind(account, replacing: current.account)
                try await sessions[id].keep(tokens)
            } catch {
                if isFirst {
                    await app.unbind()
                }
                await AccountSession.revoke(tokens, server: server, caller: caller)
                throw error
            }
            edit(id) {
                $0.account = account
                $0.needsSignIn = false
            }
            app.beginSync(as: account)
            return .signedIn(current)
        }
    }

    /// Signs someone else in, then opens an empty profile for them, which starts with the welcome.
    func addAccount() async throws -> SignInOutcome {
        try await alone {
            guard let (account, tokens) = try await askServer() else {
                return .cancelled
            }
            if let other = list.holding(account: account.id) {
                return .alreadyHere(try await renew(other.id, account, tokens))
            }
            let new = DeviceProfile(
                id: UUID().uuidString.lowercased(), name: account.name ?? "", theme: Palette.named(nil).id, lastUsed: Date(), account: account
            )
            do {
                try await sessions[new.id].keep(tokens)
                guard await app.close() else {
                    throw AccountProblem.unavailable
                }
            } catch {
                await sessions[new.id].forget()
                throw error
            }
            list.add(new)
            open(new.id)
            return .signedIn(current)
        }
    }

    /// Fresh tokens for someone who is already on this phone.
    private func renew(_ id: DeviceProfile.ID, _ account: Account, _ tokens: AccountTokens) async throws -> DeviceProfile {
        try await sessions[id].keep(tokens)
        edit(id) {
            $0.account = account
            $0.needsSignIn = false
        }
        if id == currentId {
            app.beginSync(as: account)
        }
        return list.profiles.first { $0.id == id } ?? current
    }

    private func askServer() async throws -> (Account, AccountTokens)? {
        let flow = OAuthFlow(server: server)
        #if DEBUG
        if Demo.fakesServer {
            return try await AccountSession.begin(flow, code: "demo", caller: caller)
        }
        #endif
        guard let address = try await page.open(flow.page) else {
            return nil
        }
        let code = try flow.code(from: address)
        return try await AccountSession.begin(flow, code: code, caller: caller)
    }

    // MARK: Leaving

    /// Ends the sign-in on this phone. Everything logged stays here, and still belongs to that account.
    func signOut() async {
        do {
            try await alone {
                try await sessions[currentId].signOut()
                await app.endSync()
                edit(currentId) { $0.needsSignIn = true }
            }
        } catch {
            app.show(Toast(icon: "x", title: "You are still signed in", note: ((error as? AccountProblem) ?? .unavailable).words))
        }
    }

    /// Deletes the account and the workouts on the server. What is on this phone stays.
    func deleteAccount() async throws {
        try await alone {
            let id = currentId
            await app.endSync()
            do {
                let answer = try await sessions[id].send("DELETE", "api/me")
                guard (200..<300).contains(answer.status) else {
                    throw AccountProblem.unavailable
                }
            } catch {
                if error as? AccountProblem == .signedOut {
                    edit(id) { $0.needsSignIn = true }
                } else if let account = current.account {
                    app.beginSync(as: account)
                }
                throw error
            }
            await sessions[id].forget()
            await app.unbind()
            edit(id) {
                $0.account = nil
                $0.needsSignIn = false
            }
        }
    }

    /// Takes one person and everything they logged off this phone. Their account, if they have one, keeps its workouts.
    func remove(_ id: DeviceProfile.ID) async throws {
        guard list.profiles.contains(where: { $0.id == id }) else {
            return
        }
        if list.profiles.count == 1 {
            await app.deleteEverything()
            guard app.person == nil else {
                throw AccountProblem.unavailable
            }
            return
        }
        try await alone {
            if id == currentId {
                guard await app.close(forGood: true) else {
                    throw AccountProblem.unavailable
                }
            }
            try await erase(id)
        }
    }

    /// Before anything is deleted: stopped halfway, whoever starts over there must not get this account.
    private func leave(_ id: DeviceProfile.ID) async {
        // The list first: a profile without an account clears its own sign-in at the next start.
        edit(id) {
            $0.account = nil
            $0.needsSignIn = false
        }
        await sessions[id].forget()
    }

    /// Sign-in, files and settings, then the name on the list. In that order: a name left behind can be removed again, files could not.
    private func erase(_ id: DeviceProfile.ID) async throws {
        let wasOpen = id == currentId
        let place = ProfilePlace(id: id, in: support)
        let account = list.profiles.first { $0.id == id }?.account
        await leave(id)
        do {
            try await Task.detached { try place.delete() }.value
        } catch {
            LaunchClock.log.error("profile not deleted: \(error.localizedDescription, privacy: .public)")
            // Still here, and what is in it still belongs to that account.
            edit(id) {
                $0.account = account
                $0.needsSignIn = account != nil
            }
            if wasOpen {
                open(id)
            }
            throw AccountProblem.unavailable
        }
        ProfileSettings.forget(id)
        list.remove(id)
        if wasOpen {
            open(currentId)
        } else {
            save()
        }
    }

    /// The person deleted everything they had here, and is signed out. With others on the phone it takes them off it.
    private func emptied(_ id: DeviceProfile.ID) async {
        edit(id) {
            $0 = DeviceProfile(id: id, theme: $0.theme, lastUsed: $0.lastUsed)
        }
        if list.profiles.count > 1, id == currentId, !isBusy {
            isBusy = true
            defer { isBusy = false }
            if await app.close(forGood: true) {
                try? await erase(id)
            }
        }
    }

    private func alone<T>(_ work: () async throws -> T) async throws -> T {
        guard !isBusy else {
            throw AccountProblem.unavailable
        }
        isBusy = true
        defer { isBusy = false }
        return try await work()
    }

    /// One session per profile for as long as the app runs, so two never renew the same token.
    @MainActor
    private final class Sessions {
        private let server: TempoServer
        private let caller: any ServerCalling
        private var made: [DeviceProfile.ID: AccountSession] = [:]

        init(server: TempoServer, caller: any ServerCalling) {
            self.server = server
            self.caller = caller
        }

        subscript(id: DeviceProfile.ID) -> AccountSession {
            if let session = made[id] {
                return session
            }
            var vault: any TokenVault = Keychain(profile: id)
            #if DEBUG
            if Demo.name != nil {
                vault = DemoVault(isSignedIn: Demo.isSignedIn(id))
            }
            #endif
            let session = AccountSession(server: server, caller: caller, vault: vault)
            made[id] = session
            return session
        }
    }
}
