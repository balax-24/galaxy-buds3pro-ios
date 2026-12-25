import CoreBluetooth
import Foundation

struct Level: Codable, Equatable {
    var value: Int
    var date: Date
}

/// A Buds set heard nearby that the user can choose during setup.
struct Candidate: Identifiable {
    let token: Data
    var name: String
    var rssi: Int
    var levels: [Channel: Int]
    var lastSeen: Date
    var id: Data { token }
}

/// Two battery sources, merged per channel:
/// - GATT Battery Service, while the earbuds are connected to this phone (preferred,
///   and it keeps delivering changes while the app is in the background);
/// - the Bluetooth broadcast (foreground scan), which needs no connection.
///
/// All CoreBluetooth callbacks arrive on the main queue.
final class BudsStore: NSObject, ObservableObject {
    private enum Key {
        static let token = "token", name = "name", gattID = "gatt-id"
        static let levels = "levels", history = "history"
        static let alertsOn = "alerts-on", threshold = "alert-threshold", alerted = "alerted"
    }

    static let thresholds = [10, 20, 30]

    @Published private(set) var levels: [Channel: Level] = [:]
    @Published private(set) var history: [Sample] = []
    @Published private(set) var bluetoothReady = false
    @Published private(set) var denied = false
    @Published private(set) var gattChannels: Set<Channel> = []
    @Published private(set) var lastBroadcast: Date?
    @Published private(set) var candidates: [Candidate] = []
    @Published private(set) var deviceName = "Galaxy Buds"
    @Published private(set) var signal: Int?
    @Published private(set) var signalDate: Date?
    @Published private(set) var lastFrame: String?
    @Published private(set) var alertsOn: Bool
    @Published private(set) var alertThreshold: Int

    private let defaults = UserDefaults.standard
    private var central: CBCentralManager!
    private var active = false
    private var token: Data?
    private var monitor: LowBatteryMonitor
    private var filter = SignalFilter()
    private var connectedSignalDate: Date?

    private let batteryService = CBUUID(string: "180F")
    private let infoService = CBUUID(string: "180A")
    private let vendorService = CBUUID(string: "A7A473E9-19C6-491B-AEA6-7EA92B8F043A")
    private let batteryChar = CBUUID(string: "2A19")
    private let modelChar = CBUUID(string: "2A24")
    private let formatDescriptor = CBUUID(string: "2904")
    private var gatt: CBPeripheral?
    private var gattKinds: [ObjectIdentifier: UInt16] = [:]
    private var gattValues: [ObjectIdentifier: Int] = [:]
    private var model: String?

    override init() {
        let defaults = UserDefaults.standard
        let savedThreshold = defaults.integer(forKey: Key.threshold)
        let threshold = BudsStore.thresholds.contains(savedThreshold) ? savedThreshold : 20
        let alerted = (defaults.stringArray(forKey: Key.alerted) ?? []).compactMap { Channel(rawValue: $0) }
        alertsOn = defaults.bool(forKey: Key.alertsOn)
        alertThreshold = threshold
        monitor = LowBatteryMonitor(threshold: threshold, alerted: Set(alerted))
        super.init()

        token = defaults.data(forKey: Key.token)
        deviceName = defaults.string(forKey: Key.name) ?? "Galaxy Buds"
        if let data = defaults.data(forKey: Key.levels),
           let saved = try? JSONDecoder().decode([String: Level].self, from: data) {
            for (key, level) in saved {
                if let channel = Channel(rawValue: key) { levels[channel] = level }
            }
        }
        if let data = defaults.data(forKey: Key.history),
           let saved = try? JSONDecoder().decode([Sample].self, from: data) {
            history = saved
        }
        // The restore identifier lets iOS relaunch the app for a battery change
        // after it has been unloaded from memory.
        central = CBCentralManager(delegate: self, queue: .main,
                                   options: [CBCentralManagerOptionRestoreIdentifierKey: "buds-central"])
    }

    var isSetUp: Bool { token != nil }
    var isConnected: Bool { !gattChannels.isEmpty }

    func setActive(_ value: Bool) {
        active = value
        updateScan()
        if value { connectGatt() }
    }

    // MARK: Setup

    /// Locks onto the chosen set; broadcasts of other sets are ignored from now on.
    func choose(_ candidate: Candidate) {
        token = candidate.token
        deviceName = candidate.name
        defaults.set(candidate.token, forKey: Key.token)
        defaults.set(candidate.name, forKey: Key.name)
        candidates = []
        update(candidate.levels, fromGatt: false)
        connectGatt()
    }

    func forget() {
        let old = gatt
        gatt = nil   // cleared first, so the disconnect callback does not reconnect
        resetGatt()
        if let old, central.state == .poweredOn { central.cancelPeripheralConnection(old) }
        token = nil
        levels = [:]
        history = []
        lastBroadcast = nil
        lastFrame = nil
        signal = nil
        signalDate = nil
        filter = SignalFilter()
        deviceName = "Galaxy Buds"
        monitor = LowBatteryMonitor(threshold: alertThreshold)
        for key in [Key.token, Key.name, Key.gattID, Key.levels, Key.history, Key.alerted] {
            defaults.removeObject(forKey: key)
        }
    }

    // MARK: Alerts

    func setAlerts(on: Bool, threshold: Int) {
        if threshold != alertThreshold || (on && !alertsOn) {
            monitor = LowBatteryMonitor(threshold: threshold)
        }
        alertsOn = on
        alertThreshold = threshold
        defaults.set(on, forKey: Key.alertsOn)
        defaults.set(threshold, forKey: Key.threshold)
        defaults.set(monitor.alerted.map(\.rawValue), forKey: Key.alerted)
    }

    private func checkAlerts(_ values: [Channel: Int]) {
        guard alertsOn else { return }
        let low = monitor.newlyLow(values)
        defaults.set(monitor.alerted.map(\.rawValue), forKey: Key.alerted)
        guard !low.isEmpty else { return }
        let text = Channel.allCases
            .filter { low.contains($0) }
            .compactMap { channel in values[channel].map { "\(channel.title) \($0)%" } }
            .joined(separator: ", ")
        Notifier.shared.send(title: "\(deviceName) battery low", body: text)
    }

    // MARK: Merging

    /// GATT wins: a broadcast never overwrites a channel GATT currently supplies.
    private func update(_ values: [Channel: Int], fromGatt: Bool) {
        let now = Date()
        var changed = false
        var accepted: [Channel: Int] = [:]
        for (channel, value) in values where fromGatt || !gattChannels.contains(channel) {
            accepted[channel] = value
            let old = levels[channel]
            if old?.value != value { changed = true }
            // Broadcasts repeat many times a second; do not redraw for each one.
            if let old, old.value == value, now.timeIntervalSince(old.date) < 1 { continue }
            levels[channel] = Level(value: value, date: now)
        }
        guard changed else { return }
        history.append(Sample(date: now, l: levels[.left]?.value, r: levels[.right]?.value,
                              c: levels[.box]?.value))
        if history.count > 1500 { history.removeFirst(history.count - 1500) }
        let saved = Dictionary(uniqueKeysWithValues: levels.map { ($0.key.rawValue, $0.value) })
        if let data = try? JSONEncoder().encode(saved) { defaults.set(data, forKey: Key.levels) }
        if let data = try? JSONEncoder().encode(history) { defaults.set(data, forKey: Key.history) }
        checkAlerts(accepted)
    }

    // MARK: Signal

    /// Called every second while the finder is open. Connected earbuds may stop
    /// broadcasting, so their connection strength is used when there is one.
    func pollSignal() {
        if let gatt, gatt.state == .connected { gatt.readRSSI() }
    }

    private func addSignal(_ rssi: Int, at now: Date) {
        guard let value = filter.add(rssi, at: now) else { return }
        if signal != value { signal = value }
        if signalDate.map({ now.timeIntervalSince($0) >= 1 }) ?? true { signalDate = now }
    }

    // MARK: Scanning

    private func updateScan() {
        guard central.state == .poweredOn else { return }
        central.stopScan()
        if active {
            central.scanForPeripherals(withServices: nil,
                                       options: [CBCentralManagerScanOptionAllowDuplicatesKey: true])
        }
    }

    private func track(_ reading: BudsBattery, name: String?, rssi: Int) {
        guard rssi < 0 else { return }
        let now = Date()
        candidates.removeAll { now.timeIntervalSince($0.lastSeen) > 30 }
        // "Galaxy Buds3 Pro (1A2B) LE" -> "Galaxy Buds3 Pro"
        let clean = name?.replacingOccurrences(of: #"\s*\([0-9A-Fa-f]{4}\)|\s+LE$"#, with: "",
                                               options: .regularExpression)
        let title = clean.flatMap { $0.lowercased().contains("buds") ? $0 : nil }
        guard let i = candidates.firstIndex(where: { $0.token == reading.token }) else {
            candidates.append(Candidate(token: reading.token, name: title ?? "Galaxy Buds", rssi: rssi,
                                        levels: reading.levels, lastSeen: now))
            candidates.sort { $0.rssi > $1.rssi }
            return
        }
        var c = candidates[i]
        let merged = c.levels.merging(reading.levels) { _, new in new }
        // Publish a real change, or a keep-alive every 3 s.
        guard abs(c.rssi - rssi) >= 4 || merged != c.levels || now.timeIntervalSince(c.lastSeen) >= 3
        else { return }
        c.rssi = rssi
        c.lastSeen = now
        c.levels = merged
        if let title { c.name = title }
        candidates[i] = c
        candidates.sort { $0.rssi > $1.rssi }
    }

    // MARK: GATT connection

    /// Samsung earbuds already connected to iOS are found by their vendor service,
    /// so a renamed device ("My buds") is still recognised.
    private func connectGatt() {
        guard central.state == .poweredOn, gatt == nil, isSetUp else { return }
        let vendor = central.retrieveConnectedPeripherals(withServices: [vendorService])
        let named = central.retrieveConnectedPeripherals(withServices: [batteryService])
            .filter { ($0.name ?? "").lowercased().contains("buds") }
        let savedID = defaults.string(forKey: Key.gattID).flatMap { UUID(uuidString: $0) }
        let saved = savedID.flatMap { central.retrievePeripherals(withIdentifiers: [$0]).first }
        let connected = vendor + named
        guard let p = connected.first(where: { $0.identifier == savedID }) ?? connected.first ?? saved
        else { return }
        gatt = p
        p.delegate = self
        central.connect(p)   // pends until the earbuds are reachable
    }

    private func resetGatt() {
        gattChannels = []
        gattKinds.removeAll()
        gattValues.removeAll()
        model = nil
        connectedSignalDate = nil
    }

    /// Description ids 0x010D / 0x010E label left / right. 0x0110 ("external") is the
    /// case on SM-R630 (Buds3 Pro); for other models it is not mapped rather than guessed.
    private func publishGatt() {
        var out: [Channel: Int] = [:]
        for (id, value) in gattValues {
            switch gattKinds[id] {
            case 0x010D: out[.left] = value
            case 0x010E: out[.right] = value
            case 0x0110 where model?.hasPrefix("SM-R630") == true: out[.box] = value
            default: break
            }
        }
        gattChannels = Set(out.keys)
        update(out, fromGatt: true)
    }
}

// MARK: - CBCentralManagerDelegate

extension BudsStore: CBCentralManagerDelegate {
    /// Runs before `centralManagerDidUpdateState` when iOS relaunches the app.
    func centralManager(_ central: CBCentralManager, willRestoreState dict: [String: Any]) {
        guard isSetUp,
              let restored = dict[CBCentralManagerRestoredStatePeripheralsKey] as? [CBPeripheral],
              let p = restored.first else { return }
        gatt = p
        p.delegate = self
    }

    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        bluetoothReady = central.state == .poweredOn
        denied = central.state == .unauthorized
        guard bluetoothReady else {
            resetGatt()
            gatt = nil
            return
        }
        if let gatt {
            central.connect(gatt)   // restored: reports didConnect even if already connected
        } else {
            connectGatt()
        }
        updateScan()
    }

    func centralManager(_ central: CBCentralManager, didDiscover peripheral: CBPeripheral,
                        advertisementData: [String: Any], rssi RSSI: NSNumber) {
        guard let data = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data,
              let reading = BudsDecoder.decode(data) else { return }
        guard let token else {
            let name = advertisementData[CBAdvertisementDataLocalNameKey] as? String ?? peripheral.name
            track(reading, name: name, rssi: RSSI.intValue)
            return
        }
        guard reading.token == token else { return }
        let now = Date()
        if lastBroadcast.map({ now.timeIntervalSince($0) >= 1 }) ?? true {
            lastBroadcast = now
            lastFrame = data.map { String(format: "%02X", $0) }.joined(separator: " ")
        }
        if connectedSignalDate.map({ now.timeIntervalSince($0) > 3 }) ?? true {
            addSignal(RSSI.intValue, at: now)
        }
        update(reading.levels, fromGatt: false)
    }

    func centralManager(_ central: CBCentralManager, didConnect p: CBPeripheral) {
        guard p === gatt else { return }
        defaults.set(p.identifier.uuidString, forKey: Key.gattID)
        p.discoverServices([batteryService, infoService])
    }

    func centralManager(_ central: CBCentralManager, didFailToConnect p: CBPeripheral, error: Error?) {
        if p === gatt { gatt = nil }   // retried the next time the app becomes active
    }

    func centralManager(_ central: CBCentralManager, didDisconnectPeripheral p: CBPeripheral, error: Error?) {
        guard p === gatt else { return }
        resetGatt()
        if central.state == .poweredOn { central.connect(p) }   // pends until it is back
    }
}

// MARK: - CBPeripheralDelegate

extension BudsStore: CBPeripheralDelegate {
    func peripheral(_ p: CBPeripheral, didReadRSSI RSSI: NSNumber, error: Error?) {
        guard p === gatt, error == nil else { return }
        let now = Date()
        connectedSignalDate = now
        addSignal(RSSI.intValue, at: now)
    }

    func peripheral(_ p: CBPeripheral, didDiscoverServices error: Error?) {
        for s in p.services ?? [] {
            p.discoverCharacteristics(s.uuid == batteryService ? [batteryChar] : [modelChar], for: s)
        }
    }

    func peripheral(_ p: CBPeripheral, didDiscoverCharacteristicsFor s: CBService, error: Error?) {
        for c in s.characteristics ?? [] {
            if c.uuid == modelChar { p.readValue(for: c) }
            if c.uuid == batteryChar {
                p.discoverDescriptors(for: c)
                p.readValue(for: c)
                if c.properties.contains(.notify) { p.setNotifyValue(true, for: c) }
            }
        }
    }

    func peripheral(_ p: CBPeripheral, didDiscoverDescriptorsFor c: CBCharacteristic, error: Error?) {
        for d in c.descriptors ?? [] where d.uuid == formatDescriptor { p.readValue(for: d) }
    }

    /// 2904 Characteristic Presentation Format: namespace 1 + description id.
    func peripheral(_ p: CBPeripheral, didUpdateValueFor d: CBDescriptor, error: Error?) {
        guard p === gatt, let c = d.characteristic, let data = d.value as? Data, data.count >= 7 else { return }
        let b = [UInt8](data)
        guard b[4] == 1 else { return }
        gattKinds[ObjectIdentifier(c)] = UInt16(b[5]) | UInt16(b[6]) << 8
        publishGatt()
    }

    func peripheral(_ p: CBPeripheral, didUpdateValueFor c: CBCharacteristic, error: Error?) {
        guard p === gatt, let data = c.value, let first = data.first else { return }
        if c.uuid == modelChar {
            model = String(data: data, encoding: .utf8)?.trimmingCharacters(in: .controlCharacters)
        } else if c.uuid == batteryChar, first <= 100 {
            gattValues[ObjectIdentifier(c)] = Int(first)
        }
        publishGatt()
    }
}
