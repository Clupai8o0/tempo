/// The hard speed budgets from docs/21, in one place so the app, tests and scripts agree.
public enum SpeedBudget {
    /// Launch to first frame on a 120 Hz iPhone.
    public static let launchMs120Hz: Double = 400
    /// Launch to first frame on the slowest supported iPhone.
    public static let launchMsSlowest: Double = 700
    /// Main-thread work per tap.
    public static let mainThreadPerTapMs: Double = 4
    /// Saving a logged set to disk, off the main thread.
    public static let saveSetMs: Double = 50
    /// Memory in use.
    public static let memoryMB: Double = 150
    /// Download size.
    public static let downloadMB: Double = 30

    /// Launch budget for a screen with the given top refresh rate.
    public static func launchMs(maxFramesPerSecond: Int) -> Double {
        if maxFramesPerSecond >= 120 {
            return launchMs120Hz
        }
        return launchMsSlowest
    }
}
