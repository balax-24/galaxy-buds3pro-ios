import Foundation

struct BudsBatteryReading: Equatable {
    let casePercent: Int?
    let leftPercent: Int?
    let rightPercent: Int?
    let caseChargingFlag: Bool
    let leftChargingFlag: Bool
    let rightChargingFlag: Bool
    let rawHex: String
    let localName: String?
    let rssi: Int
    let seenAt: Date
}

enum BudsAdvertisementParser {
    /// Samsung Electronics Company ID (0x0075 little-endian: 0x75, 0x00)
    static let samsungCompanyID: [UInt8] = [0x75, 0x00]

    /// Verified unmerged Galaxy Buds 3 Pro scan response header (Android HCI log):
    /// 75 00 | 00 03 | 88 b7 ac 99 00 | 45 (case 69%) | 64 (L 100%) | 64 (R 100%) | 00 03 14
    static let budsBatteryHeader: [UInt8] = [0x00, 0x03]

    /// iOS CoreBluetooth merges the primary advertisement + scan response into ONE blob:
    /// [0..<11]  75 00 | 42 09 81 02 14 15 03 21 01
    /// [26]      status byte
    /// [27..<33] 6-byte set token (stable across rotating BLE MACs)
    /// [33...]   case, left, right (1...3 bytes; 0xFF / >100 = unavailable)
    /// [last 3]  suffix (00 03 14)
    static let mergedEasySetupHeader: [UInt8] = [
        0x75, 0x00, 0x42, 0x09, 0x81, 0x02, 0x14, 0x15, 0x03, 0x21, 0x01
    ]

    static func parse(
        manufacturerData: Data?,
        localName: String?,
        hasFindBeacon: Bool,
        rssi: Int,
        now: Date = Date()
    ) -> BudsBatteryReading? {
        guard let data = manufacturerData else {
            // Still allow RSSI/presence-only update if it's clearly Buds3 Pro or Samsung Find beacon
            if let name = localName, name.localizedCaseInsensitiveContains("Buds3") || name.localizedCaseInsensitiveContains("Buds 3") {
                return BudsBatteryReading(
                    casePercent: nil,
                    leftPercent: nil,
                    rightPercent: nil,
                    caseChargingFlag: false,
                    leftChargingFlag: false,
                    rightChargingFlag: false,
                    rawHex: "",
                    localName: name,
                    rssi: rssi,
                    seenAt: now
                )
            }
            if hasFindBeacon {
                return BudsBatteryReading(
                    casePercent: nil,
                    leftPercent: nil,
                    rightPercent: nil,
                    caseChargingFlag: false,
                    leftChargingFlag: false,
                    rightChargingFlag: false,
                    rawHex: "FD69",
                    localName: localName,
                    rssi: rssi,
                    seenAt: now
                )
            }
            return nil
        }

        let bytes = [UInt8](data)

        // 1. iOS-merged Samsung "Easy Setup" advertisement + scan response (primary path on iPhone)
        let valuesStart = 33
        let suffixLength = 3
        if bytes.count >= valuesStart + 1 + suffixLength,
           bytes.starts(with: mergedEasySetupHeader) {
            let valueCount = bytes.count - suffixLength - valuesStart
            if valueCount <= 6 {
                func mergedPct(_ offset: Int) -> Int? {
                    let idx = valuesStart + offset
                    guard idx < bytes.count - suffixLength else { return nil }
                    return decodePercent(bytes[idx])
                }
                let casePct = mergedPct(0)
                let leftPct = mergedPct(1)
                let rightPct = mergedPct(2)
                if casePct != nil || leftPct != nil || rightPct != nil {
                    let rawCase = (valuesStart < bytes.count - suffixLength) ? bytes[valuesStart] : 0
                    let rawLeft = (valuesStart + 1 < bytes.count - suffixLength) ? bytes[valuesStart + 1] : 0
                    let rawRight = (valuesStart + 2 < bytes.count - suffixLength) ? bytes[valuesStart + 2] : 0
                    return BudsBatteryReading(
                        casePercent: casePct,
                        leftPercent: leftPct,
                        rightPercent: rightPct,
                        caseChargingFlag: (rawCase & 0x80) != 0 && casePct != nil,
                        leftChargingFlag: (rawLeft & 0x80) != 0 && leftPct != nil,
                        rightChargingFlag: (rawRight & 0x80) != 0 && rightPct != nil,
                        rawHex: data.hexString,
                        localName: localName,
                        rssi: rssi,
                        seenAt: now
                    )
                }
            }
        }

        // 2. Unmerged scan response (0x75 0x00 0x00 0x03)
        guard bytes.count >= 12,
              bytes[0] == samsungCompanyID[0],
              bytes[1] == samsungCompanyID[1],
              bytes[2] == budsBatteryHeader[0],
              bytes[3] == budsBatteryHeader[1] else {
            // Check name fallback for RSSI-only proximity tracking
            if let name = localName,
               (name.localizedCaseInsensitiveContains("Buds3") || name.localizedCaseInsensitiveContains("Buds 3")) {
                return BudsBatteryReading(
                    casePercent: nil,
                    leftPercent: nil,
                    rightPercent: nil,
                    caseChargingFlag: false,
                    leftChargingFlag: false,
                    rightChargingFlag: false,
                    rawHex: data.hexString,
                    localName: name,
                    rssi: rssi,
                    seenAt: now
                )
            }
            return nil
        }

        let rawCase = bytes[9]
        let rawLeft = bytes[10]
        let rawRight = bytes[11]

        let casePct = decodePercent(rawCase)
        let leftPct = decodePercent(rawLeft)
        let rightPct = decodePercent(rawRight)

        // Ensure at least one valid percentage was decoded (0..100)
        guard casePct != nil || leftPct != nil || rightPct != nil else {
            return nil
        }

        return BudsBatteryReading(
            casePercent: casePct,
            leftPercent: leftPct,
            rightPercent: rightPct,
            caseChargingFlag: (rawCase & 0x80) != 0 && casePct != nil,
            leftChargingFlag: (rawLeft & 0x80) != 0 && leftPct != nil,
            rightChargingFlag: (rawRight & 0x80) != 0 && rightPct != nil,
            rawHex: data.hexString,
            localName: localName,
            rssi: rssi,
            seenAt: now
        )
    }

    /// Decodes a 0..100 percentage byte; bit 7 (0x80) is treated as a tentative charging indicator.
    static func decodePercent(_ raw: UInt8) -> Int? {
        if raw == 0xFF { return nil }
        let value = Int(raw & 0x7F)
        guard (0...100).contains(value) else { return nil }
        return value
    }

    /// Converts RSSI (dBm) into a rough 0...1 signal strength bar value for Finder mode.
    static func signalStrength(from rssi: Int) -> Double {
        let clamped = max(-100, min(-35, rssi))
        return Double(clamped + 100) / 65.0
    }

    static func proximityLabel(from rssi: Int) -> String {
        switch rssi {
        case -55...0: return "Immediate"
        case -70 ..< -55: return "Near"
        case -85 ..< -70: return "Across room"
        default: return "Far"
        }
    }
}

extension Data {
    var hexString: String {
        map { String(format: "%02x", $0) }.joined(separator: " ")
    }
}
