import Foundation

/// One point in time where at least one battery value changed.
struct Sample: Codable, Equatable {
    let date: Date
    let l: Int?
    let r: Int?
    let c: Int?

    func value(_ channel: Channel) -> Int? {
        switch channel {
        case .left: return l
        case .right: return r
        case .box: return c
        }
    }
}

enum Trend { case up, down }

extension Array where Element == Sample {
    /// A longer silence means the earbuds were off or out of range, so the
    /// time before it says nothing about how fast they drain in use.
    private static var maximumGap: TimeInterval { 45 * 60 }

    private func points(_ channel: Channel) -> [(date: Date, value: Int)] {
        compactMap { sample in sample.value(channel).map { (sample.date, $0) } }
    }

    /// Direction of the last change of a channel; nil if nothing was recorded for over an hour.
    func trend(_ channel: Channel, now: Date = Date()) -> Trend? {
        let pts = points(channel)
        guard let last = pts.last, now.timeIntervalSince(last.date) < 3600,
              let previous = pts.last(where: { $0.value != last.value }) else { return nil }
        return last.value > previous.value ? .up : .down
    }

    /// Estimated seconds until empty, from the current uninterrupted discharge run
    /// (at least 10 minutes long and at least a 2 % drop). nil if not discharging.
    func remaining(_ channel: Channel) -> TimeInterval? {
        let pts = points(channel)
        guard let last = pts.last else { return nil }
        var first = last
        for p in pts.reversed() {
            if p.value < first.value { break }   // it was charging before this point
            if first.date.timeIntervalSince(p.date) > Self.maximumGap { break }
            first = p
        }
        let hours = last.date.timeIntervalSince(first.date) / 3600
        let drop = first.value - last.value
        guard hours >= 10.0 / 60, drop >= 2, last.value > 0 else { return nil }
        return Double(last.value) / (Double(drop) / hours) * 3600
    }
}
