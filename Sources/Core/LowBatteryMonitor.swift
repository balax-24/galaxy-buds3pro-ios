import Foundation

/// Decides when a level deserves an alert: once when it reaches the threshold,
/// then not again until it has clearly recharged.
struct LowBatteryMonitor {
    static let rearmMargin = 5

    let threshold: Int
    private(set) var alerted: Set<Channel>

    init(threshold: Int, alerted: Set<Channel> = []) {
        self.threshold = threshold
        self.alerted = alerted
    }

    /// Returns the channels that have just become low.
    mutating func newlyLow(_ levels: [Channel: Int]) -> Set<Channel> {
        var result: Set<Channel> = []
        for (channel, value) in levels {
            if value <= threshold {
                if alerted.insert(channel).inserted { result.insert(channel) }
            } else if value >= threshold + Self.rearmMargin {
                alerted.remove(channel)
            }
        }
        return result
    }
}
