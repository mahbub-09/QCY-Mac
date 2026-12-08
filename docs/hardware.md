# Hardware and build environment

The physical test record covers one QCY MeloBuds N20 Pro pair on firmware **V2.2.11**. Product ID **32889 (0x8079)** identifies the model. The verified advertisement prefix is **1C 52 80 79**. These are model-level values shared by compatible units.

The official Android app and Bluetooth HCI logging provided the reference traffic. ADB collection worked without root. The CLI subsequently exchanged packets with the physical earbuds over CoreBluetooth. App-level hardware acceptance remains pending.

| Tool or platform | Observed development environment |
|---|---|
| Architecture | Apple silicon, arm64 |
| macOS / Xcode | 27.2.1 / 27.2 |
| Swift | 6.4.2 |
| Git | 2.54.0 |
| TShark | 5.0.0 |
| Android / Platform Tools | Android 16 / ADB 37.0.3 |

The application deployment target is macOS 13. The recorded tests establish behavior on the development configuration only. Android, ADB and TShark are research tools and are optional for application builds.
