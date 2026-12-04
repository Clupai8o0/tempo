import Darwin
import Foundation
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

    /// Milliseconds from process start to `now`, or nil if the start time is unknown.
    static func millisecondsSinceStart(now: Date = Date()) -> Double? {
        guard let start = processStart else {
            return nil
        }
        return now.timeIntervalSince(start) * 1000
    }
}
