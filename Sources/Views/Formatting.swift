import Foundation

enum Durations {
    private static let agoFormatter: DateComponentsFormatter = {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.day, .hour, .minute, .second]
        f.unitsStyle = .abbreviated
        f.maximumUnitCount = 1
        return f
    }()

    private static let remainingFormatter: DateComponentsFormatter = {
        let f = DateComponentsFormatter()
        f.allowedUnits = [.hour, .minute]
        f.unitsStyle = .abbreviated
        f.maximumUnitCount = 2
        return f
    }()

    /// "12s ago", "5m ago"
    static func ago(_ date: Date, now: Date) -> String {
        "\(agoFormatter.string(from: max(now.timeIntervalSince(date), 1)) ?? "") ago"
    }

    /// "2h 10m"
    static func remaining(_ seconds: TimeInterval) -> String {
        remainingFormatter.string(from: max(seconds, 60)) ?? ""
    }
}
