import SwiftUI
import TempoCore
import UIKit

@main
struct TempoApp: App {
    @State private var launch = LaunchState()

    var body: some Scene {
        WindowGroup {
            RootView()
                .environment(launch)
        }
    }
}

/// Launch timing and the database, opened after the first frame so it never delays it.
@MainActor
@Observable
final class LaunchState {
    private(set) var firstFrameMs: Double?
    private(set) var budgetMs: Double = SpeedBudget.launchMsSlowest
    private(set) var databaseStatus = "not opened"
    private(set) var database: AppDatabase?

    func firstFrameShown(maxFramesPerSecond: Int) {
        guard firstFrameMs == nil else {
            return
        }
        let ms = LaunchClock.millisecondsSinceStart()
        firstFrameMs = ms
        budgetMs = SpeedBudget.launchMs(maxFramesPerSecond: maxFramesPerSecond)
        LaunchClock.signposter.emitEvent("first-frame")
        if let ms {
            LaunchClock.log.notice("first frame \(ms, format: .fixed(precision: 0)) ms, budget \(self.budgetMs, format: .fixed(precision: 0)) ms")
        }
        Task {
            await openDatabase()
        }
    }

    private func openDatabase() async {
        do {
            let db = try await Task.detached(priority: .utility) {
                try AppDatabase.openOnDisk()
            }.value
            let version = try await Task.detached(priority: .utility) {
                try db.sqliteVersion()
            }.value
            database = db
            databaseStatus = "SQLite \(version)"
        } catch {
            LaunchClock.log.error("database open failed: \(error.localizedDescription, privacy: .public)")
            databaseStatus = "open failed"
        }
    }
}

struct RootView: View {
    @Environment(LaunchState.self) private var launch

    var body: some View {
        ZStack(alignment: .bottom) {
            Text("Tempo")
                .font(.system(size: 34, weight: .semibold))
                .frame(maxWidth: .infinity, maxHeight: .infinity)
            // Shown in every build while the app is the empty scaffold, so a TestFlight install
            // reads its own launch time on a real iPhone. Phase 8 replaces this screen.
            LaunchReadout()
        }
        .onAppear {
            // onAppear runs as the first frame is committed; the next main-queue turn is
            // after it has been handed to the render server.
            let scene = UIApplication.shared.connectedScenes.first as? UIWindowScene
            let fps = scene?.screen.maximumFramesPerSecond ?? 60
            DispatchQueue.main.async {
                launch.firstFrameShown(maxFramesPerSecond: fps)
            }
        }
    }
}

/// Small read-out of the launch time and the database check.
private struct LaunchReadout: View {
    @Environment(LaunchState.self) private var launch

    var body: some View {
        VStack(spacing: 4) {
            if let ms = launch.firstFrameMs {
                Text("First frame \(Int(ms.rounded())) ms, budget \(Int(launch.budgetMs)) ms")
                    .accessibilityIdentifier("launch-ms")
                    .accessibilityValue(Text(verbatim: "\(Int(ms.rounded())) \(Int(launch.budgetMs))"))
            }
            Text(launch.databaseStatus)
                .accessibilityIdentifier("db-status")
        }
        .font(.footnote.monospacedDigit())
        .foregroundStyle(.secondary)
        .padding(.bottom, 24)
    }
}
