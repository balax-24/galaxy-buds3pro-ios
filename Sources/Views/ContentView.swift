import SwiftUI

struct ContentView: View {
    private enum Sheet: String, Identifiable {
        case history, finder, settings
        var id: String { rawValue }
    }

    private static let freshSeconds: TimeInterval = 30

    @EnvironmentObject private var store: BudsStore
    @State private var sheet: Sheet?

    var body: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            ScrollView {
                VStack(spacing: 18) {
                    header(now: context.date)
                    if store.levels.isEmpty {
                        waiting
                    } else {
                        HStack(spacing: 18) {
                            BudCard(title: "Left", reading: reading(.left, context.date))
                            BudCard(title: "Right", reading: reading(.right, context.date))
                        }
                        CaseCard(reading: reading(.box, context.date))
                    }
                    HStack(spacing: 18) {
                        action("Find earbuds", icon: "dot.radiowaves.left.and.right") { sheet = .finder }
                        action("History", icon: "chart.xyaxis.line") { sheet = .history }
                    }
                }
                .padding(20)
            }
        }
        .sheet(item: $sheet) { sheet in
            Group {
                switch sheet {
                case .history: HistoryView()
                case .finder: FinderView()
                case .settings: SettingsView()
                }
            }
            .preferredColorScheme(.dark)
        }
    }

    private func reading(_ channel: Channel, _ now: Date) -> Reading {
        let level = store.levels[channel]
        let recent = level.map { now.timeIntervalSince($0.date) <= Self.freshSeconds } ?? false
        return Reading(level: level,
                       live: store.gattChannels.contains(channel) || recent,
                       trend: store.history.trend(channel, now: now),
                       // The case drains only while charging the buds, so an estimate would mislead.
                       remaining: channel == .box ? nil : store.history.remaining(channel),
                       now: now)
    }

    private func action(_ title: String, icon: String, perform: @escaping () -> Void) -> some View {
        Button(action: perform) {
            Label(title, systemImage: icon)
                .font(.subheadline.weight(.semibold))
                .frame(maxWidth: .infinity).padding(.vertical, 16)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .glassCard(cornerRadius: 24)
    }

    private func header(now: Date) -> some View {
        let status = currentStatus(now: now)
        return HStack(alignment: .top) {
            VStack(alignment: .leading, spacing: 6) {
                Text(store.deviceName).font(.largeTitle.bold())
                    .lineLimit(2).minimumScaleFactor(0.7)
                HStack(spacing: 6) {
                    Circle().fill(status.live ? Color.green : Color.gray).frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                    Text(status.text).font(.subheadline).foregroundStyle(.secondary)
                }
                if store.denied {
                    Button("Open Settings", action: openAppSettings).font(.subheadline)
                }
            }
            Spacer()
            Button { sheet = .settings } label: {
                Image(systemName: "gearshape").font(.title3).frame(width: 44, height: 44)
                    .contentShape(Circle())
            }
            .buttonStyle(.plain)
            .glassCard(cornerRadius: 22)
            .accessibilityLabel("Settings")
        }
        .padding(.top, 8)
    }

    private func currentStatus(now: Date) -> (text: String, live: Bool) {
        if store.denied { return ("Bluetooth access is off", false) }
        if !store.bluetoothReady { return ("Turn on Bluetooth", false) }
        if store.isConnected { return ("Live · connected", true) }
        if let seen = store.lastBroadcast, now.timeIntervalSince(seen) <= Self.freshSeconds {
            return ("Live · nearby", true)
        }
        guard let newest = store.levels.values.map(\.date).max() else { return ("Searching…", false) }
        return ("Last seen \(Durations.ago(newest, now: now))", false)
    }

    private var waiting: some View {
        VStack(spacing: 14) {
            ProgressView()
            Text("Waiting for your earbuds").font(.headline)
            Text("Open the case or put them in your ears.")
                .font(.subheadline).foregroundStyle(.secondary)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity).padding(.vertical, 50)
        .glassCard()
    }
}

// MARK: - Cards

/// Everything a card needs to show one battery.
private struct Reading {
    let level: Level?
    let live: Bool
    let trend: Trend?
    let remaining: TimeInterval?
    let now: Date

    var value: Int? { level?.value }
    var opacity: Double { live || level == nil ? 1 : 0.7 }

    func accessibilityText(_ title: String) -> String {
        guard let level else { return "\(title), not reported" }
        var parts = ["\(title), \(level.value) percent"]
        if trend == .up { parts.append("rising") }
        if trend == .down { parts.append("falling") }
        if !live { parts.append(Durations.ago(level.date, now: now)) }
        return parts.joined(separator: ", ")
    }
}

/// Trend, estimate and age under a value.
private struct Detail: View {
    let reading: Reading

    var body: some View {
        HStack(spacing: 4) {
            if !reading.live, let level = reading.level {
                Text(Durations.ago(level.date, now: reading.now))
            } else {
                switch reading.trend {
                case .up:
                    Image(systemName: "arrow.up").foregroundStyle(.green)
                    Text("Rising")
                case .down:
                    Image(systemName: "arrow.down").foregroundStyle(.orange)
                    Text(reading.remaining.map { "About \(Durations.remaining($0)) left" } ?? "Falling")
                case nil:
                    Text(reading.level == nil ? "Not reported" : "Steady")
                }
            }
        }
        .font(.caption).foregroundStyle(.secondary)
        .lineLimit(1).minimumScaleFactor(0.8)
    }
}

private struct Ring: View {
    let value: Int?

    var body: some View {
        let colors = batteryColors(value ?? 0)
        ZStack {
            Circle().stroke(.white.opacity(0.12), lineWidth: 12)
            Circle().trim(from: 0, to: CGFloat(value ?? 0) / 100)
                .stroke(AngularGradient(colors: colors + [colors[0]], center: .center),
                        style: StrokeStyle(lineWidth: 12, lineCap: .round))
                .rotationEffect(.degrees(-90))
                .opacity(value == nil ? 0 : 1)
                .animation(.easeOut(duration: 0.7), value: value)
            VStack(spacing: 0) {
                Text(value.map(String.init) ?? "—")
                    .font(.system(size: 38, weight: .bold, design: .rounded).monospacedDigit())
                    .contentTransition(.numericText())
                    .animation(.easeOut, value: value)
                Text("%").font(.caption).foregroundStyle(.secondary)
            }
        }
        .frame(width: 118, height: 118)
    }
}

private struct BudCard: View {
    let title: String
    let reading: Reading

    var body: some View {
        VStack(spacing: 14) {
            Ring(value: reading.value)
            Text(title).font(.headline)
            Detail(reading: reading)
        }
        .padding(.horizontal, 8)
        .frame(maxWidth: .infinity).padding(.vertical, 22)
        .glassCard()
        .opacity(reading.opacity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.accessibilityText(title))
    }
}

private struct CaseCard: View {
    let reading: Reading

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                Label("Case", systemImage: "earbuds.case").font(.headline)
                Spacer()
                Text(reading.value.map { "\($0)%" } ?? "—").font(.title2.bold().monospacedDigit())
                    .contentTransition(.numericText())
            }
            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule().fill(.white.opacity(0.12))
                    Capsule()
                        .fill(LinearGradient(colors: batteryColors(reading.value ?? 0),
                                             startPoint: .leading, endPoint: .trailing))
                        .frame(width: geo.size.width * CGFloat(reading.value ?? 0) / 100)
                        .animation(.easeOut(duration: 0.7), value: reading.value)
                }
            }
            .frame(height: 14)
            Detail(reading: reading)
        }
        .padding(22)
        .glassCard()
        .opacity(reading.opacity)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.accessibilityText("Case"))
    }
}
