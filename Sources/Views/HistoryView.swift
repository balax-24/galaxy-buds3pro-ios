import Charts
import SwiftUI

struct HistoryView: View {
    private enum Range: String, CaseIterable, Identifiable {
        case day = "24 hours", week = "7 days", all = "All"
        var id: String { rawValue }
        var seconds: TimeInterval? {
            switch self {
            case .day: return 86_400
            case .week: return 7 * 86_400
            case .all: return nil
            }
        }
    }

    private struct Point: Identifiable {
        let id: String
        let series: String
        let date: Date
        let value: Int
    }

    @EnvironmentObject private var store: BudsStore
    @Environment(\.dismiss) private var dismiss
    @State private var range = Range.day

    private var visiblePoints: [Point] {
        let start = range.seconds.map { Date().addingTimeInterval(-$0) } ?? .distantPast
        return store.history.filter { $0.date >= start }.flatMap { sample in
            Channel.allCases.compactMap { channel in
                sample.value(channel).map {
                    Point(id: "\(channel.rawValue)-\(sample.date.timeIntervalSince1970)",
                          series: channel.title, date: sample.date, value: $0)
                }
            }
        }
    }

    var body: some View {
        let points = visiblePoints
        NavigationStack {
            VStack(spacing: 16) {
                Picker("Range", selection: $range) {
                    ForEach(Range.allCases) { Text($0.rawValue).tag($0) }
                }
                .pickerStyle(.segmented)
                if Set(points.map(\.date)).count < 2 {
                    Spacer()
                    Text("Nothing to chart for this period yet. A point is added each time a battery level changes.")
                        .multilineTextAlignment(.center).foregroundStyle(.secondary)
                    Spacer()
                } else {
                    Chart(points) {
                        LineMark(x: .value("Time", $0.date), y: .value("Battery", $0.value))
                            .foregroundStyle(by: .value("Battery", $0.series))
                            .interpolationMethod(.stepEnd)
                    }
                    .chartForegroundStyleScale(["Left": Color.cyan, "Right": Color.orange, "Case": Color.purple])
                    .chartYScale(domain: 0...100)
                }
            }
            .padding()
            .navigationTitle("Battery history")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .presentationDetents([.medium, .large])
    }
}
