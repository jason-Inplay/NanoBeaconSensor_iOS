import Foundation

/// A lightweight profiling helper for marking points during app startup.
///
/// Use `StartupProfiler.mark(_:)` to log timestamps for key phases.
/// In release builds this is a no-op to avoid overhead.
enum StartupProfiler {
    /// Records a profiling mark with the given label.
    /// In Debug builds, this prints to the console with a timestamp.
    /// In Release builds, it is a no-op.
    static func mark(_ label: String) {
        #if DEBUG
        let ts = ISO8601DateFormatter().string(from: Date())
        print("[StartupProfiler] \(ts): \(label)")
        #endif
    }
}
