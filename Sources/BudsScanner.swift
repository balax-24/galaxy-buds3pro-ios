import Combine
import CoreBluetooth
import Foundation

final class BudsScanner: NSObject, ObservableObject {
    @Published var bluetoothState: CBManagerState = .unknown
    @Published var isScanning: Bool = false
    @Published var latestBattery: BudsBatteryReading?
    @Published var latestProximity: BudsBatteryReading?
    @Published var debugPackets: [String] = []
    @Published var statusMessage: String = "Initializing Bluetooth..."

    private var centralManager: CBCentralManager!
    private let findBeaconUUID = CBUUID(string: "FD69")
    private let maxDebugPackets = 15

    override init() {
        super.init()
        centralManager = CBCentralManager(delegate: self, queue: .main)
    }

    func startScanning() {
        guard centralManager.state == .poweredOn else {
            updateStatusForState(centralManager.state)
            return
        }
        isScanning = true
        statusMessage = "Listening for Galaxy Buds3 Pro BLE packets..."
        // Scan all nearby advertisements with duplicates enabled for live battery & RSSI updates.
        centralManager.scanForPeripherals(
            withServices: nil,
            options: [CBCentralManagerScanOptionAllowDuplicatesKey: true]
        )
    }

    func stopScanning() {
        centralManager.stopScan()
        isScanning = false
        statusMessage = "Paused"
    }

    func toggleScanning() {
        if isScanning {
            stopScanning()
        } else {
            startScanning()
        }
    }

    func clearDebugLog() {
        debugPackets.removeAll()
    }

    private func updateStatusForState(_ state: CBManagerState) {
        switch state {
        case .poweredOn:
            statusMessage = "Bluetooth ready"
        case .poweredOff:
            statusMessage = "Turn on Bluetooth in iOS Settings"
        case .unauthorized:
            statusMessage = "Allow Bluetooth permission in Settings"
        case .unsupported:
            statusMessage = "BLE not supported on this device"
        case .resetting:
            statusMessage = "Bluetooth resetting..."
        default:
            statusMessage = "Waiting for Bluetooth..."
        }
    }
}

extension BudsScanner: CBCentralManagerDelegate {
    func centralManagerDidUpdateState(_ central: CBCentralManager) {
        bluetoothState = central.state
        updateStatusForState(central.state)
        if central.state == .poweredOn {
            startScanning()
        } else {
            isScanning = false
        }
    }

    func centralManager(
        _ central: CBCentralManager,
        didDiscover peripheral: CBPeripheral,
        advertisementData: [String: Any],
        rssi RSSI: NSNumber
    ) {
        let rssiValue = RSSI.intValue
        guard rssiValue != 127 else { return } // 127 means unavailable

        let mfrData = advertisementData[CBAdvertisementDataManufacturerDataKey] as? Data
        let localName = (advertisementData[CBAdvertisementDataLocalNameKey] as? String) ?? peripheral.name
        let serviceData = advertisementData[CBAdvertisementDataServiceDataKey] as? [CBUUID: Data]
        let hasFindBeacon = serviceData?[findBeaconUUID] != nil

        // Capture Samsung 0x0075 packets in debug log for field verification (e.g. charging bit)
        if let data = mfrData, data.count >= 2, data[0] == 0x75, data[1] == 0x00 {
            let entry = "RSSI \(rssiValue) | \(localName ?? "—") | \(data.hexString)"
            if debugPackets.first != entry {
                debugPackets.insert(entry, at: 0)
                if debugPackets.count > maxDebugPackets {
                    debugPackets.removeLast()
                }
            }
        }

        guard let reading = BudsAdvertisementParser.parse(
            manufacturerData: mfrData,
            localName: localName,
            hasFindBeacon: hasFindBeacon,
            rssi: rssiValue
        ) else { return }

        if reading.casePercent != nil || reading.leftPercent != nil || reading.rightPercent != nil {
            latestBattery = reading
            statusMessage = "Live battery updated"
        }

        // Update proximity whenever we see a named Buds3 Pro packet or battery packet
        if reading.localName?.localizedCaseInsensitiveContains("Buds3") == true ||
            reading.localName?.localizedCaseInsensitiveContains("Buds 3") == true ||
            reading.casePercent != nil {
            latestProximity = reading
        }
    }
}
