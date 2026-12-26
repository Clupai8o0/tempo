import SwiftUI
import TempoCore
import UIKit

/// The optional account: what signing in is for, and once signed in, whether everything has arrived.
struct AccountScreen: View {
    @Environment(AppModel.self) private var app
    @Environment(Profiles.self) private var profiles
    @Environment(\.palette) private var palette
    @State private var problem: String?
    @State private var asksDelete = false

    var body: some View {
        let person = profiles.current
        Page(bottom: 40) {
            BackBar {
                app.back()
            }
            if let account = person.account {
                ScreenTitle("Account", note: account.email)
                if person.needsSignIn {
                    signedOut
                } else {
                    syncing
                    ConnectClaude(address: app.session.server.resource)
                    leaving
                }
            } else {
                ScreenTitle("Account", note: "Optional. Tempo works the same without one.")
                reasons
                signInButton("Continue with Google")
            }
        }
        .confirmationDialog("Delete your account?", isPresented: $asksDelete, titleVisibility: .visible) {
            Button("Delete account", role: .destructive, action: deleteAccount)
        } message: {
            Text("This deletes your account and the workouts on our server, and Claude can no longer see them. What is on this phone stays. It can't be undone.")
        }
    }

    // MARK: Signed out

    private var reasons: some View {
        VStack(alignment: .leading, spacing: 14) {
            Reason(icon: "chat", title: "Claude can see your workouts", note: "Ask about your training, or log a session by chatting")
            Reason(icon: "cloud", title: "A copy that is not on this phone", note: "Your sessions and own moves come back when you sign in on a new one")
            Reason(icon: "lock", title: "The rest stays here", note: "Food, weight, pictures, plans and settings are not sent")
        }
        .padding(.top, 32)
    }

    private var signedOut: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("You are signed out. Everything you logged is still on this phone, and new sessions go to your account when you sign in again.")
                .type(.body)
                .foregroundStyle(palette.text2)
                .padding(.top, 28)
            signInButton("Sign in again")
        }
    }

    private func signInButton(_ title: String) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            TButton(profiles.isBusy ? "One moment" : title, icon: profiles.isBusy ? nil : "google", fill: true, action: signIn)
                .disabled(profiles.isBusy)
                .accessibilityIdentifier("sign-in")
            Text(problem ?? "Google tells Tempo your name and email. Tempo never sees your password.")
                .type(.small)
                .foregroundStyle(problem == nil ? palette.muted : palette.danger)
                .accessibilityIdentifier("sign-in-note")
        }
        .padding(.top, 36)
    }

    // MARK: Signed in

    private var syncing: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: 14) {
                RowTile(content: .icon("cloud"), active: app.sync.problem == nil)
                VStack(alignment: .leading, spacing: 2) {
                    Text(SyncWords.title(app.sync))
                        .type(.bodyStrong)
                    Text(SyncWords.note(app.sync))
                        .type(.small)
                        .foregroundStyle(palette.muted)
                }
                Spacer(minLength: 0)
            }
            .frame(minHeight: 60)
            .accessibilityElement(children: .combine)
            .accessibilityIdentifier("sync-state")
            TButton("Sync now", kind: .soft, small: true) {
                Haptics.tap()
                app.sync.now()
            }
            .disabled(app.sync.isRunning)
            .padding(.top, 12)
            if let refused = app.sync.status?.refused, refused > 0 {
                Text("\(Copy.count(refused, "item")) could not go to your account. Nothing is lost: it is still on this phone.")
                    .type(.small)
                    .foregroundStyle(palette.muted)
                    .padding(.top, 14)
            }
        }
        .padding(.top, 28)
    }

    private var leaving: some View {
        VStack(alignment: .leading, spacing: 10) {
            SectionHead("Leaving")
            Button(action: signOut) {
                Row(tile: .icon("user"), title: "Sign out", note: "Your workouts stay on this phone")
            }
            .buttonStyle(.press)
            .accessibilityIdentifier("sign-out")
            Button {
                asksDelete = true
            } label: {
                HStack(spacing: 14) {
                    RowTile(content: .icon("trash"))
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Delete account")
                            .type(.bodyStrong)
                            .foregroundStyle(palette.danger)
                        Text("And the workouts on our server")
                            .type(.small)
                            .foregroundStyle(palette.muted)
                    }
                    Spacer(minLength: 0)
                }
                .frame(minHeight: 60)
                .contentShape(.rect)
            }
            .buttonStyle(.press)
            .accessibilityIdentifier("delete-account")
        }
        .disabled(profiles.isBusy)
    }

    // MARK: Doing it

    private func signIn() {
        problem = nil
        Task {
            do {
                switch try await profiles.signIn() {
                case .signedIn:
                    Haptics.success()
                    app.show(Toast(icon: "cloud", title: "Signed in", note: "Your workouts are on their way."))
                case .alreadyHere(let other):
                    let name = other.name.isEmpty ? "someone else" : other.name
                    app.show(Toast(icon: "user", title: "That account is already here", note: "It belongs to \(name) on this phone.", actionTitle: "Switch")) {
                        Task {
                            await profiles.switchTo(other.id)
                        }
                    }
                case .cancelled:
                    break
                }
            } catch {
                problem = ((error as? AccountProblem) ?? .unavailable).words
            }
        }
    }

    private func signOut() {
        Task {
            await profiles.signOut()
        }
    }

    private func deleteAccount() {
        Task {
            do {
                try await profiles.deleteAccount()
                app.show(Toast(icon: "check", title: "Your account is deleted", note: "Your training is still on this phone."))
            } catch {
                app.show(Toast(icon: "x", title: "Your account is still there", note: ((error as? AccountProblem) ?? .unavailable).words))
            }
        }
    }
}

private struct Reason: View {
    let icon: String
    let title: String
    let note: String

    var body: some View {
        Row(tile: .icon(icon), title: title, note: note, strike: false) {
            EmptyView()
        }
        .accessibilityElement(children: .combine)
    }
}

/// The address someone gives Claude, and what to do with it.
private struct ConnectClaude: View {
    let address: String
    @Environment(AppModel.self) private var app
    @Environment(\.palette) private var palette

    var body: some View {
        SectionHead("Connect Claude")
        Text("In Claude, open Settings, then Connectors, and add a custom connector with this address. Sign in there with the same Google account.")
            .type(.body)
            .foregroundStyle(palette.text2)
        Button {
            UIPasteboard.general.string = address
            Haptics.tick()
            app.show(Toast(icon: "link", title: "Address copied"))
        } label: {
            HStack(spacing: 14) {
                Text(address)
                    .type(.smallStrong)
                    .multilineTextAlignment(.leading)
                Spacer(minLength: 0)
                Text("Copy")
                    .type(.smallStrong)
                    .foregroundStyle(palette.accent)
            }
            .padding(18)
            .frame(minHeight: Metrics.tap)
            .background(palette.surface, in: .rect(cornerRadius: Metrics.radiusCard))
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .padding(.top, 18)
        .accessibilityLabel("Copy the address")
        .accessibilityIdentifier("copy-address")
    }
}

/// How far the sync is, in words.
@MainActor
enum SyncWords {
    static func title(_ sync: SyncModel) -> String {
        if sync.isRunning {
            return "Syncing"
        }
        if sync.problem != nil {
            return "Not synced yet"
        }
        guard let status = sync.status, status.lastSyncedAt != nil else {
            return "Waiting to sync"
        }
        return status.pending == 0 ? "Up to date" : "\(Copy.count(status.pending, "change")) to send"
    }

    static func note(_ sync: SyncModel) -> String {
        if !sync.isRunning, let problem = sync.problem {
            return problem.words
        }
        guard let last = sync.status?.lastSyncedAt else {
            return "Your first sync can take a minute"
        }
        return "Last synced \(ago(last))"
    }

    private static func ago(_ date: Date) -> String {
        let seconds = -date.timeIntervalSinceNow
        return seconds < 60 ? "just now" : date.formatted(.relative(presentation: .named))
    }

    /// The one line under "Account" on the You page.
    static func row(_ profile: DeviceProfile, _ sync: SyncModel) -> String {
        guard profile.account != nil else {
            return "Optional. Lets Claude see your workouts"
        }
        if profile.needsSignIn {
            return "Signed out. Sign in to sync again"
        }
        return sync.problem == nil ? "Signed in, \(title(sync).lowercased())" : "Signed in, not synced yet"
    }
}
