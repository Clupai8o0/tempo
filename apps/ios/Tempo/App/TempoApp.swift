import SwiftUI
import TempoCore
import UIKit

@main
struct TempoApp: App {
    @State private var profiles = Profiles()
    @State private var launch = LaunchState()

    init() {
        LaunchClock.appInit = Date()
    }

    var body: some Scene {
        WindowGroup {
            #if DEBUG
            if let theme = UserDefaults.standard.string(forKey: "gallery") {
                Gallery(theme: theme)
            } else {
                root
            }
            #else
            root
            #endif
        }
    }

    private var root: some View {
        RootView()
            .environment(profiles.app)
            // Someone else's app is a new one from the ground up, with their own switches under every `@AppStorage`.
            .id(ObjectIdentifier(profiles.app))
            .defaultAppStorage(profiles.app.settings)
            .overlay {
                PeopleLayer()
            }
            .environment(profiles)
            .environment(launch)
            .overlay(alignment: .bottom) {
                // Launch with `-readout YES` to see and measure the launch time on a real phone.
                if UserDefaults.standard.bool(forKey: "readout") {
                    LaunchReadout()
                        .environment(launch)
                }
            }
    }
}

/// How long the first frame took.
@MainActor
@Observable
final class LaunchState {
    private(set) var firstFrameMs: Double?
    /// When the person's own data was first on screen.
    private(set) var contentMs: Double?
    private(set) var budgetMs: Double = SpeedBudget.launchMsSlowest
    private(set) var databaseStatus = "not opened"
    private let probe = FirstFrameProbe()

    /// Call from the root view's onAppear; records the time at the next display refresh.
    func rootAppeared(maxFramesPerSecond: Int) {
        probe.start { [weak self] shownAt in
            self?.firstFrameShown(at: shownAt, maxFramesPerSecond: maxFramesPerSecond)
        }
    }

    func contentShown(databaseStatus: String) {
        contentMs = LaunchClock.millisecondsSinceStart(now: Date())
        self.databaseStatus = databaseStatus
        LaunchClock.signposter.emitEvent("content")
        if let contentMs {
            LaunchClock.log.notice("content \(contentMs, format: .fixed(precision: 0)) ms")
        }
    }

    private func firstFrameShown(at shownAt: Date, maxFramesPerSecond: Int) {
        guard firstFrameMs == nil else {
            return
        }
        let ms = LaunchClock.millisecondsSinceStart(now: shownAt)
        firstFrameMs = ms
        budgetMs = SpeedBudget.launchMs(maxFramesPerSecond: maxFramesPerSecond)
        LaunchClock.signposter.emitEvent("first-frame")
        if let ms {
            LaunchClock.log.notice("first frame \(ms, format: .fixed(precision: 0)) ms, budget \(self.budgetMs, format: .fixed(precision: 0)) ms, prewarmed \(LaunchClock.isPrewarmed)")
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
                    .accessibilityValue(Text(verbatim: String(format: "%.1f %.0f", ms, launch.budgetMs)))
            }
            if let ms = launch.contentMs {
                Text("Your data \(Int(ms.rounded())) ms")
                    .accessibilityIdentifier("content-ms")
            }
            Text(launch.databaseStatus)
                .accessibilityIdentifier("db-status")
        }
        .font(.footnote.monospacedDigit())
        .padding(8)
        .background(.regularMaterial, in: .rect(cornerRadius: 12))
        .padding(.bottom, 90)
        .allowsHitTesting(false)
    }
}
