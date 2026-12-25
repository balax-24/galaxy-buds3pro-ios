import SwiftUI
import UIKit

/// Warmer / colder search using smoothed Bluetooth signal strength.
struct FinderView: View {
    @EnvironmentObject private var store: BudsStore
    @Environment(\.dismiss) private var dismiss
    private let haptic = UIImpactFeedbackGenerator(style: .medium)

    var body: some View {
        NavigationStack {
            TimelineView(.periodic(from: .now, by: 1)) { context in
                let signal = current(now: context.date)
                let fraction = signal.map(Proximity.fraction) ?? 0
                VStack(spacing: 28) {
                    Spacer()
                    ZStack {
                        Circle().stroke(.white.opacity(0.12), lineWidth: 18)
                        Circle().trim(from: 0, to: fraction)
                            .stroke(Color.cyan, style: StrokeStyle(lineWidth: 18, lineCap: .round))
                            .rotationEffect(.degrees(-90))
                            .opacity(signal == nil ? 0 : 1)
                            .animation(.easeOut(duration: 0.5), value: fraction)
                        VStack(spacing: 6) {
                            Text(signal.map { Proximity(rssi: $0).rawValue } ?? "No signal")
                                .font(.title2.bold())
                            if let signal {
                                Text("\(signal) dBm").font(.subheadline.monospacedDigit())
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                    .frame(width: 240, height: 240)
                    .accessibilityElement(children: .combine)
                    Text(signal == nil
                         ? "Walk around slowly. Earbuds in a closed case may not send a signal."
                         : "Walk around slowly. The ring fills as you get closer.")
                        .multilineTextAlignment(.center).foregroundStyle(.secondary)
                    Spacer()
                }
                .frame(maxWidth: .infinity)
                .padding(24)
            }
            .navigationTitle("Find earbuds")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .confirmationAction) { Button("Done") { dismiss() } }
            }
        }
        .task {
            while !Task.isCancelled {
                store.pollSignal()
                if let signal = current(now: Date()), Proximity(rssi: signal) == .here { haptic.impactOccurred() }
                try? await Task.sleep(nanoseconds: 1_000_000_000)
            }
        }
    }

    private func current(now: Date) -> Int? {
        guard let date = store.signalDate, now.timeIntervalSince(date) <= 6 else { return nil }
        return store.signal
    }
}
