# NanoBeacon LIVE! (Android)

Production Android app for InPlay IN120 BLE advertising-only labels and broadcast devices.

## Run
1. Open `android-app` in Android Studio Giraffe+.
2. Sync Gradle and run `app` on Android 12+ device/emulator.
3. Grant Bluetooth scan permission when prompted.

## Permissions
- `BLUETOOTH_SCAN` (Android 12+): required to scan advertisements.
- `BLUETOOTH_CONNECT`: declared for compatibility with adapter APIs.
- `ACCESS_FINE_LOCATION` (maxSdkVersion 30): scan compatibility on older Android.

`BLUETOOTH_SCAN` uses `neverForLocation` because the app does not derive location.

## Connected Definition
`Connected` means the device is matched by filters and has been seen in recent advertisements (`lastSeen <= 10s`).
This app does not pair and does not connect with GATT.

## Architecture
- `ble/`: shared BLE observer manager using `BluetoothLeScanner` + `ScanCallback`.
- `data/`: Room entities/DAOs and repositories.
- `domain/`: parser and device key logic.
- `ui/`: Compose screens + view models.

## Key Behaviors
- Stable Add Label list ordering via frozen order list.
- Device dedupe via deterministic `deviceKey` from company ID + name + payload unique bytes/hash.
- Per-device parsing profile persisted with offsets/slope and `vccDataOffset`.
- Dashboard keeps updating in foreground observer mode.
