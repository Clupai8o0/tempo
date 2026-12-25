import XCTest

/// Launch checks. Run on a real iPhone with scripts/perf.sh; the simulator numbers are
/// only a smoke test (docs/21: budgets are judged on the two named phones).
final class LaunchPerfTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = false
    }

    /// The app's own first-frame time must be inside the budget for this phone.
    /// The first launch after install pays one-time setup (as in Apple's launch metric, which also
    /// drops it), so one warm-up launch is not judged; the median of the next three is.
    @MainActor
    func testFirstFrameWithinBudget() throws {
        let app = XCUIApplication()
        _ = readLaunch(app)
        app.terminate()
        var samples: [Double] = []
        var budget = 0.0
        for run in 0..<3 {
            let (ms, runBudget) = readLaunch(app)
            samples.append(ms)
            budget = runBudget
            if run < 2 {
                app.terminate()
            }
        }
        let ms = samples.sorted()[1]
        print("TEMPO_LAUNCH_MS=\(ms) TEMPO_LAUNCH_BUDGET_MS=\(Int(budget)) TEMPO_LAUNCH_SAMPLES=\(samples)")
        #if targetEnvironment(simulator)
        // The simulator is not a phone; record only.
        XCTAssertGreaterThan(ms, 0)
        #else
        XCTAssertLessThanOrEqual(ms, budget, "first frame \(ms) ms, budget \(budget) ms")
        #endif
        // The database opens after the first frame; wait for it to report success, not just exist.
        let opened = app.staticTexts.matching(NSPredicate(format: "identifier == 'db-status' AND label BEGINSWITH 'SQLite '")).firstMatch
        XCTAssertTrue(opened.waitForExistence(timeout: 10), "database did not open: \(app.staticTexts["db-status"].label)")
    }

    /// Launches the app and returns its first-frame time and this phone's budget, both in ms.
    @MainActor
    private func readLaunch(_ app: XCUIApplication) -> (Double, Double) {
        // The app shows its launch time only when asked to.
        app.launchArguments = ["-readout", "YES"]
        app.launch()
        let readout = app.staticTexts["launch-ms"]
        XCTAssertTrue(readout.waitForExistence(timeout: 10), "launch readout missing")
        // Value is "<ms> <budget>"; the app picks the budget from the screen's refresh rate.
        let parts = (readout.value as? String ?? "").split(separator: " ").compactMap { Double($0) }
        XCTAssertEqual(parts.count, 2, "launch-ms value malformed")
        return (parts[0], parts[1])
    }

    /// Apple's launch metric (cold launch to first frame), five runs. Compare against the budget in
    /// the xcresult on a device; the baseline lives in Xcode once the owner sets one per phone.
    @MainActor
    func testLaunchMetric() throws {
        measure(metrics: [XCTApplicationLaunchMetric()]) {
            XCUIApplication().launch()
        }
    }
}
