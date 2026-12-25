# Buds3 Pro for iPhone

[![Build](https://github.com/balax-24/galaxy-buds3pro-ios/actions/workflows/build-ipa.yml/badge.svg?branch=main)](https://github.com/balax-24/galaxy-buds3pro-ios/actions/workflows/build-ipa.yml)
[![Release](https://img.shields.io/github/v/release/balax-24/galaxy-buds3pro-ios)](https://github.com/balax-24/galaxy-buds3pro-ios/releases/latest)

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

1. Download `Buds3ProBattery.ipa` from the [latest release](https://github.com/balax-24/galaxy-buds3pro-ios/releases/latest).
2. Sideload it with Sideloadly, keeping automatic refresh on. The file is unsigned, and a free Apple ID needs a refresh every 7 days.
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

GitHub Actions runs the tests and builds the IPA on every push that changes more than documentation.

## Disclaimer

Unofficial project, not affiliated with or endorsed by Samsung. *Samsung* and *Galaxy Buds* are trademarks of their respective owners.

## License

[MIT](LICENSE). Code from Buds Battery keeps its own MIT notice in [THIRD_PARTY_NOTICES.md](THIRD_PARTY_NOTICES.md).
