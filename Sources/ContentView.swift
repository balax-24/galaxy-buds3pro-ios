import SwiftUI

struct ContentView: View {
    @EnvironmentObject private var scanner: BudsScanner
    @State private var showDebug = false

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(spacing: 18) {
                    headerCard
                    batteryGrid
                    finderCard
                    ridingTipCard
                    debugSection
                }
                .padding(.horizontal, 16)
                .padding(.vertical, 12)
            }
            .background(Color(red: 0.05, green: 0.06, blue: 0.09).ignoresSafeArea())
            .navigationTitle("Buds3 Pro")
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button {
                        scanner.toggleScanning()
                    } label: {
                        Label(
                            scanner.isScanning ? "Pause" : "Scan",
                            systemImage: scanner.isScanning ? "pause.circle.fill" : "dot.radiowaves.left.and.right"
                        )
                    }
                    .tint(scanner.isScanning ? .green : .blue)
                }
            }
        }
    }

    private var headerCard: some View {
        HStack(spacing: 14) {
            ZStack {
                Circle()
                    .fill(scanner.isScanning ? Color.green.opacity(0.18) : Color.gray.opacity(0.18))
                    .frame(width: 48, height: 48)
                Image(systemName: "earbuds.case.fill")
                    .font(.system(size: 22))
                    .foregroundStyle(scanner.isScanning ? .green : .gray)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(scanner.latestBattery?.localName ?? "Galaxy Buds3 Pro")
                    .font(.headline)
                    .foregroundStyle(.white)
                Text(scanner.statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }

            Spacer()

            if let seen = scanner.latestBattery?.seenAt {
                Text(seen, style: .relative)
                    .font(.caption2.monospacedDigit())
                    .foregroundStyle(.secondary)
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private var batteryGrid: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("BATTERY")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)
                Spacer()
                if scanner.latestBattery == nil {
                    Text("Open case briefly to broadcast")
                        .font(.caption2)
                        .foregroundStyle(.orange)
                }
            }

            HStack(spacing: 12) {
                BatteryTile(
                    title: "Left",
                    systemImage: "earbud.left",
                    percent: scanner.latestBattery?.leftPercent,
                    charging: scanner.latestBattery?.leftChargingFlag ?? false
                )
                BatteryTile(
                    title: "Right",
                    systemImage: "earbud.right",
                    percent: scanner.latestBattery?.rightPercent,
                    charging: scanner.latestBattery?.rightChargingFlag ?? false
                )
                BatteryTile(
                    title: "Case",
                    systemImage: "earbuds.case",
                    percent: scanner.latestBattery?.casePercent,
                    charging: scanner.latestBattery?.caseChargingFlag ?? false
                )
            }
        }
    }

    private var finderCard: some View {
        let rssi = scanner.latestProximity?.rssi
        let strength = rssi.map { BudsAdvertisementParser.signalStrength(from: $0) } ?? 0
        let label = rssi.map { BudsAdvertisementParser.proximityLabel(from: $0) } ?? "Not seen yet"

        return VStack(alignment: .leading, spacing: 10) {
            HStack {
                Label("Proximity Finder", systemImage: "wave.3.right")
                    .font(.subheadline.weight(.semibold))
                    .foregroundStyle(.white)
                Spacer()
                Text(rssi.map { "\($0) dBm · \(label)" } ?? label)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(rssi != nil ? .cyan : .secondary)
            }

            GeometryReader { geo in
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(Color.white.opacity(0.08))
                    Capsule()
                        .fill(LinearGradient(colors: [.orange, .yellow, .green], startPoint: .leading, endPoint: .trailing))
                        .frame(width: max(0, geo.size.width * strength))
                        .animation(.easeOut(duration: 0.25), value: strength)
                }
            }
            .frame(height: 10)

            Text("Uses live BLE signal strength from your Buds3 Pro advertisements.")
                .font(.caption2)
                .foregroundStyle(.secondary)
        }
        .padding(16)
        .background(cardBackground)
    }

    private var ridingTipCard: some View {
        VStack(alignment: .leading, spacing: 6) {
            Label("Riding Controls Tip", systemImage: "bicycle")
                .font(.subheadline.weight(.semibold))
                .foregroundStyle(.white)
            Text("Samsung restricts ANC, Ambient, Adaptive, and EQ to Classic RFCOMM (blocked on non-jailbroken iOS). Set stem pinch-and-hold once on your Samsung phone — those gestures stay saved on the earbuds when riding with your iPhone.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(cardBackground)
    }

    private var debugSection: some View {
        VStack(alignment: .leading, spacing: 10) {
            Button {
                withAnimation { showDebug.toggle() }
            } label: {
                HStack {
                    Label("Raw Samsung BLE Packets (0x0075)", systemImage: "antenna.radiowaves.left.and.right")
                        .font(.caption.weight(.semibold))
                    Spacer()
                    Image(systemName: showDebug ? "chevron.up" : "chevron.down")
                        .font(.caption)
                }
                .foregroundStyle(.secondary)
            }

            if showDebug {
                if scanner.debugPackets.isEmpty {
                    Text("No Samsung 0x0075 packets captured yet.")
                        .font(.caption2.monospaced())
                        .foregroundStyle(.secondary)
                } else {
                    HStack {
                        Spacer()
                        Button("Clear") { scanner.clearDebugLog() }
                            .font(.caption2)
                    }
                    ForEach(scanner.debugPackets, id: \.self) { pkt in
                        Text(pkt)
                            .font(.system(size: 10, design: .monospaced))
                            .foregroundStyle(.mint)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .padding(8)
                            .background(Color.black.opacity(0.35))
                            .clipShape(RoundedRectangle(cornerRadius: 8))
                    }
                }
            }
        }
        .padding(16)
        .background(cardBackground)
    }

    private var cardBackground: some View {
        RoundedRectangle(cornerRadius: 18, style: .continuous)
            .fill(Color.white.opacity(0.06))
            .overlay(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .stroke(Color.white.opacity(0.08), lineWidth: 1)
            )
    }
}

private struct BatteryTile: View {
    let title: String
    let systemImage: String
    let percent: Int?
    let charging: Bool

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: systemImage)
                .font(.system(size: 24))
                .foregroundStyle(accentColor)

            Text(percent.map { "\($0)%" } ?? "—")
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundStyle(.white)

            HStack(spacing: 4) {
                Text(title)
                    .font(.caption.weight(.medium))
                    .foregroundStyle(.secondary)
                if charging {
                    Image(systemName: "bolt.fill")
                        .font(.caption2)
                        .foregroundStyle(.yellow)
                }
            }
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 18)
        .background(
            RoundedRectangle(cornerRadius: 16, style: .continuous)
                .fill(Color.white.opacity(0.06))
                .overlay(
                    RoundedRectangle(cornerRadius: 16, style: .continuous)
                        .stroke(accentColor.opacity(percent == nil ? 0.1 : 0.35), lineWidth: 1)
                )
        )
    }

    private var accentColor: Color {
        guard let percent else { return .gray }
        if percent <= 20 { return .red }
        if percent <= 40 { return .orange }
        return .green
    }
}
