# Buds3ProBattery (iOS)

Native **SwiftUI + CoreBluetooth** app for **iPhone 14 Pro** that reads **live Case, Left, and Right battery percentages** and **signal proximity (RSSI)** from **Samsung Galaxy Buds3 Pro (`SM-R630`)** using plaintext Samsung BLE advertisements (`0x0075` / `0x0003` `"Buds3 Pro"`).

> **Note:** Galaxy Buds3 Pro send ANC, Ambient, Adaptive, EQ, and touch settings strictly over **Classic Bluetooth RFCOMM/SPP (`DLCI 54`)**, which non-jailbroken iOS blocks for third-party apps. Set those gestures once on an Android/Samsung device — they persist directly on the earbuds when used with iPhone.

## Verified BLE Packet Format (`SM-R630NZWAINU`)

From `btsnoop_hci.log` scan response:
```text
10 ff 75 00 00 03 88 b7 ac 99 00 45 64 64 00 03 14  0a 09 "Buds3 Pro"
```
- `bytes[0..1]`: `75 00` — Samsung Electronics (`0x0075`)
- `bytes[2..3]`: `00 03` — Buds popup / battery status header
- `bytes[9]`: `0x45` → **Case battery (`69%`)**
- `bytes[10]`: `0x64` → **Left bud (`100%`)**
- `bytes[11]`: `0x64` → **Right bud (`100%`)**

## Option A — Build & deploy locally with `xtool` (Linux / WSL2)
Requires:
1. Swift toolchain (`https://swift.org/install/linux`)
2. `usbmuxd` (`sudo apt-get install usbmuxd libimobiledevice-utils`)
3. Xcode `.xip` downloaded from Apple Developer portal (for the iOS SDK)

Then:
```bash
xtool setup
cd "Buds3ProBattery"
xtool dev
```

## Option B — Build unsigned `.ipa` via GitHub Actions (no Mac / no Xcode `.xip`)
1. Push this folder to a GitHub repo on branch `main`.
2. Open the **Actions** tab → download `Buds3ProBattery.ipa`.
3. Sideload onto your iPhone 14 Pro using **AltStore** or **Sideloadly**.
