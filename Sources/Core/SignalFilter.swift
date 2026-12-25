import Foundation

/// Smooths noisy Bluetooth signal strength so the finder does not jump around.
struct SignalFilter {
    private static let weight = 0.25
    private static let resetAfter: TimeInterval = 5

    private var average: Double?
    private var lastDate: Date?

    /// Adds a reading and returns the smoothed value, or nil if the reading is
    /// invalid (iOS reports 127 when the strength is unknown).
    mutating func add(_ rssi: Int, at date: Date) -> Int? {
        guard rssi < 0 else { return nil }
        if let average, let lastDate, date.timeIntervalSince(lastDate) <= Self.resetAfter {
            self.average = average + Self.weight * (Double(rssi) - average)
        } else {
            average = Double(rssi)
        }
        lastDate = date
        return average.map { Int($0.rounded()) }
    }
}

enum Proximity: String {
    case here = "Right here", near = "Close", room = "In the area", far = "Far away"

    init(rssi: Int) {
        switch rssi {
        case (-55)...: self = .here
        case (-70)...: self = .near
        case (-85)...: self = .room
        default: self = .far
        }
    }

    /// -100 dBm...-40 dBm mapped to 0...1.
    static func fraction(rssi: Int) -> Double {
        min(max(Double(rssi + 100) / 60, 0), 1)
    }
}
