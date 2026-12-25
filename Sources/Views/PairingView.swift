import SwiftUI
import UIKit

func openAppSettings() {
    if let url = URL(string: UIApplication.openSettingsURLString) { UIApplication.shared.open(url) }
}

/// First-run screen: shows the Buds sets heard nearby and lets the user pick one.
struct PairingView: View {
    @EnvironmentObject private var store: BudsStore

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ScrollView {
                VStack(spacing: 24) {
                    Pulse().padding(.top, 40)
                    VStack(spacing: 8) {
                        Text("Find your earbuds").font(.largeTitle.bold())
                        Text(hint).foregroundStyle(.secondary)
                    }
                    .multilineTextAlignment(.center)
                    if store.denied {
                        Button("Open Settings", action: openAppSettings).glassButton()
                    } else if store.bluetoothReady {
                        nearby(now: context.date)
                    }
                }
                .frame(maxWidth: .infinity)
                .padding(24)
            }
        }
    }

    @ViewBuilder private func nearby(now: Date) -> some View {
        let sets = store.candidates.filter { now.timeIntervalSince($0.lastSeen) <= 12 }
        if sets.isEmpty {
            ProgressView().padding(.top, 8)
        } else {
            VStack(spacing: 14) {
                ForEach(sets) { CandidateRow(candidate: $0) }
            }
        }
    }

    private var hint: String {
        if store.denied { return "Allow Bluetooth for this app in Settings." }
        if !store.bluetoothReady { return "Turn on Bluetooth." }
        return "Open the case and hold it close to your iPhone. Your earbuds will appear below."
    }
}

private struct CandidateRow: View {
    @EnvironmentObject private var store: BudsStore
    let candidate: Candidate

    var body: some View {
        HStack(spacing: 14) {
            Image(systemName: "earbuds").font(.title2).frame(width: 44, height: 44)
                .background(.white.opacity(0.1), in: Circle())
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 3) {
                Text(candidate.name).font(.headline)
                Text(summary).font(.caption).foregroundStyle(.secondary)
            }
            Spacer(minLength: 8)
            Button("Use these") { store.choose(candidate) }.glassButton()
        }
        .padding(16)
        .glassCard(cornerRadius: 26)
    }

    private var summary: String {
        let parts = Channel.allCases.compactMap { channel in
            candidate.levels[channel].map { "\(channel.title) \($0)%" }
        }
        return parts.isEmpty ? "Battery not reported yet" : parts.joined(separator: " · ")
    }
}

private struct Pulse: View {
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var on = false

    var body: some View {
        ZStack {
            if !reduceMotion {
                ForEach(0..<3) { i in
                    Circle().stroke(.white.opacity(0.3), lineWidth: 1.5)
                        .scaleEffect(on ? 1.9 : 0.5).opacity(on ? 0 : 0.9)
                        .animation(.easeOut(duration: 2.4).repeatForever(autoreverses: false)
                            .delay(Double(i) * 0.8), value: on)
                }
            }
            Image(systemName: "earbuds").font(.system(size: 52, weight: .light))
                .frame(width: 110, height: 110)
                .glassCard(cornerRadius: 55)
        }
        .frame(width: 200, height: 200)
        .accessibilityHidden(true)
        .onAppear { on = true }
    }
}
