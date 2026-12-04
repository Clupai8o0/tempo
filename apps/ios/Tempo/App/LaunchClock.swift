import Darwin
import Foundation
import QuartzCore
import os

/// Measures launch to first frame: from the kernel's process start time to the first
/// SwiftUI frame on screen. Logged as a signpost (Instruments: Points of Interest) and kept
/// for the debug overlay and the UI test. Apple's XCTApplicationLaunchMetric is the
/// authoritative number on a device; this one is a cheap check on every run.
enum LaunchClock {
    static let log = Logger(subsystem: "com.clupai.tempo", category: "launch")
    static let signposter = OSSignposter(subsystem: "com.clupai.tempo", category: .pointsOfInterest)

    /// Wall-clock time the process started, from sysctl (no required-reason API).
    static let processStart: Date? = {
        var info = kinfo_proc()
        var size = MemoryLayout<kinfo_proc>.stride
        var mib: [Int32] = [CTL_KERN, KERN_PROC, KERN_PROC_PID, getpid()]
        guard sysctl(&mib, u_int(mib.count), &info, &size, nil, 0) == 0 else {
            return nil
        }
        let start = info.kp_proc.p_un.__p_starttime
        return Date(timeIntervalSince1970: TimeInterval(start.tv_sec) + TimeInterval(start.tv_usec) / 1_000_000)
    }()

    /// iOS may prewarm the process long before the person taps the icon; then the kernel start
    /// time includes that idle wait. Prewarming stops before main(), so we fall back to `appInit`.
    static let isPrewarmed = ProcessInfo.processInfo.environment["ActivePrewarm"] == "1"

    /// Set from `TempoApp.init`, the first app code that runs after main().
    @MainActor static var appInit: Date?

    /// Milliseconds from launch start to `now`, or nil if the start time is unknown.
    @MainActor static func millisecondsSinceStart(now: Date = Date()) -> Double? {
        let start = isPrewarmed ? appInit : processStart
        guard let start else {
            return nil
        }
        return now.timeIntervalSince(start) * 1000
    }
}

/// Calls back once, at the second display refresh after it is started. Started from the root
/// view's onAppear, the first frame is committed in that run-loop turn, rendered during the next
/// refresh and on screen by the one after. Reading the time there errs late by at most one
/// refresh (8 ms at 120 Hz), never early, so a passing launch is a real pass.
@MainActor
final class FirstFrameProbe: NSObject {
    private var link: CADisplayLink?
    private var onFrame: ((Date) -> Void)?
    private var ticks = 0

    func start(_ onFrame: @escaping (Date) -> Void) {
        guard link == nil else {
            return
        }
        self.onFrame = onFrame
        let link = CADisplayLink(target: self, selector: #selector(tick(_:)))
        link.add(to: .main, forMode: .common)
        self.link = link
    }

    @objc private func tick(_ link: CADisplayLink) {
        ticks += 1
        guard ticks >= 2 else {
            return
        }
        let now = Date()
        link.invalidate()
        self.link = nil
        onFrame?(now)
        onFrame = nil
    }
}
