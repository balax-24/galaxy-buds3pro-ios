# Buds3 Pro for iPhone

Battery levels for Samsung Galaxy Buds3 Pro (`SM-R630`) on iPhone: left, right and case. SwiftUI, iOS 16+, no account and no network use.

Based on [Buds Battery](https://github.com/ZASAonSK/BudsBattery) by ZASAonSK (MIT, see `THIRD_PARTY_NOTICES.md`).

## Features

- Pairs with your own earbuds, so other people's Buds nearby are ignored
- Live levels while connected, or from the Bluetooth broadcast when nearby
- Last known levels, history chart and time-remaining estimate
- Low battery alerts at 10, 20 or 30 %, also in the background while connected
- Finder that shows whether you are getting closer

## Limits

- No ANC, ambient or EQ control: these use Classic Bluetooth RFCOMM, which iOS closes to third-party apps. Set them once on an Android phone; they stay saved on the earbuds.
- Background alerts need the earbuds connected to the iPhone. Swiping the app away in the app switcher stops them.
- The broadcast layout is inferred from captured frames, not from published documentation.

## Install

1. Download `Buds3ProBattery-ipa` from the latest run in the **Actions** tab and unzip it.
2. Sideload `Buds3ProBattery.ipa` with Sideloadly, keeping automatic refresh on.
3. Open the app, open the earbuds case near the phone and choose your earbuds.

## Develop

| Path | Purpose |
| --- | --- |
| `Sources/Core` | Decoder, history, alert and signal logic (Foundation only, tested) |
| `Sources/Bluetooth` | CoreBluetooth and notifications |
| `Sources/Views` | Screens |
| `App/Info.plist` | Permissions and background mode |

On a Mac: `xcodegen generate`, then open the project. Tests run anywhere with Swift:

```sh
swiftc Sources/Core/*.swift Tests/main.swift -o /tmp/buds-tests && /tmp/buds-tests
```

GitHub Actions runs the tests and builds the IPA on every push.
