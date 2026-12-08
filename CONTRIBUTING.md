# Contributing

QCY-Mac is an unofficial macOS companion for the QCY MeloBuds N20 Pro. Contributions are welcome for reproducible bugs, compatibility observations, documentation, tests and carefully validated protocol research.

## Get started

```sh
git clone https://github.com/smmahbub09/QCY-Mac.git
cd QCY-Mac
swift test
swift build --product qcy-discovery
```

Use Xcode to build the native app. The tested environment is Apple Silicon with the macOS 13 deployment target; other Macs, macOS versions and QCY models remain unverified.

## Changes and pull requests

Keep changes focused, explain the user-visible or technical reason, and add or update offline tests where appropriate. Run `swift test`, the CLI build and the relevant Release build before opening a pull request. Describe limitations and distinguish implementation tests from live-device observations.

## Hardware and protocol research

Report the model, firmware, application or CLI operation, expected result and observed result. For protocol work, provide only small sanitized fixtures with direction, item, sequence, relative timing and repeat observations. Do not transmit undocumented commands, modify firmware or infer support for another model from one device.

## Privacy and licensing

Do not upload raw Bluetooth captures, Android reports, device addresses, peripheral identifiers, nearby names, private screenshots, credentials, signing material or personal filesystem paths. Keep research artifacts local and use relative paths in examples. Document the origin and license of proposed third-party code; independently authored project source is MIT-licensed.
