import Foundation

func check(_ condition: Bool, _ message: String, line: Int = #line) {
    guard condition else {
        print("FAILED line \(line): \(message)")
        exit(1)
    }
}
func data(_ s: String) -> Data { Data(s.split(separator: " ").map { UInt8($0, radix: 16)! }) }

// MARK: Decoder
// Buds3 Pro broadcast with a dummy set token: case 44, left 88, right 88.
let frame = data("75 00 42 09 81 02 14 15 03 21 01 08 A2 0C 01 54 06 3C 00 00 00 00 00 00 00 00 00 11 22 33 44 55 66 2C 58 58 00 03 14")
let full = BudsDecoder.decode(frame)
check(full?.caseLevel == 44 && full?.left == 88 && full?.right == 88, "full frame")
check(full?.token == data("11 22 33 44 55 66"), "set token")
for index in 33...35 {
    var b = [UInt8](frame); b[index] = 255
    let p = BudsDecoder.decode(Data(b))
    let values = [p?.caseLevel, p?.left, p?.right]
    check(values[index - 33] == nil, "0xFF means unavailable")
    check(values.compactMap { $0 }.count == 2, "other channels are unaffected")
}
var zero = [UInt8](frame); zero[34] = 0
check(BudsDecoder.decode(Data(zero))?.left == 0, "zero is a valid level")
for n in 0..<37 { check(BudsDecoder.decode(Data(frame.prefix(n))) == nil, "truncated frame \(n)") }
check(BudsDecoder.decode(data("4C 00") + frame.dropFirst(2)) == nil, "other company")

// MARK: History
let t0 = Date(timeIntervalSince1970: 1_000_000)
func at(_ minutes: Double, _ l: Int?) -> Sample {
    Sample(date: t0.addingTimeInterval(minutes * 60), l: l, r: nil, c: nil)
}
func later(_ minutes: Double) -> Date { t0.addingTimeInterval(minutes * 60) }
let drain = [at(0, 90), at(30, 85), at(60, 80)]
check(drain.trend(.left, now: later(61)) == .down, "falling")
check(drain.trend(.left, now: later(300)) == nil, "stale trend")
check(abs((drain.remaining(.left) ?? 0) - 8 * 3600) < 1, "10 % per hour from 80 % is 8 h")
check([at(0, 50), at(20, 60)].trend(.left, now: later(21)) == .up, "rising")
check([at(0, 50), at(20, 60)].remaining(.left) == nil, "no estimate while charging")
check([at(0, 90), at(5, 88)].remaining(.left) == nil, "too short to estimate")
// A day in the case must not make the drain look slow.
let afterBreak = [at(0, 90), at(1440, 80), at(1470, 75), at(1500, 70)]
check(abs((afterBreak.remaining(.left) ?? 0) - 7 * 3600) < 1, "idle gap ignored")
check(drain.remaining(.right) == nil, "missing channel")

// MARK: Low battery
var monitor = LowBatteryMonitor(threshold: 20)
check(monitor.newlyLow([.left: 21, .right: 50]).isEmpty, "above threshold")
check(monitor.newlyLow([.left: 20, .right: 50]) == [.left], "reaches threshold")
check(monitor.newlyLow([.left: 19]).isEmpty, "alerts once")
check(monitor.newlyLow([.left: 22]).isEmpty && monitor.newlyLow([.left: 20]).isEmpty, "wobble does not repeat")
check(monitor.newlyLow([.left: 25]).isEmpty && monitor.newlyLow([.left: 18]) == [.left], "re-arms after charging")

// MARK: Signal
var filter = SignalFilter()
check(filter.add(127, at: t0) == nil, "127 is invalid")
check(filter.add(-60, at: t0) == -60, "first reading is used as is")
check(filter.add(-80, at: t0.addingTimeInterval(1)) == -65, "a spike is damped")
check(filter.add(-90, at: t0.addingTimeInterval(20)) == -90, "resets after silence")
check(Proximity(rssi: -50) == .here && Proximity(rssi: -70) == .near && Proximity(rssi: -95) == .far, "proximity")
check(Proximity.fraction(rssi: -120) == 0 && Proximity.fraction(rssi: -30) == 1, "fraction is clamped")

print("All checks passed")
