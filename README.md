# ApexOBD Scanner (Android & iOS)

**Car Scanner-style cross-platform OBD2 diagnostic & live telemetry application** built with Flutter for Android and iOS, featuring a luxury dark automotive cockpit UI, full Georgian (`ქართული`) & English localization, and multi-transport ELM327 connectivity.

## Key Features

- **Multi-Transport ELM327 Connectivity**:
  - **BLE 4.0 / 5.0 (Android & iOS)**: Auto-discovers standard OBD2 GATT services (`FFF0`, `FFE0`, `18F0`, Nordic UART) for Vgate iCar Pro BLE, Veepeak BLE+, OBDLink CX, and generic BLE adapters.
  - **Wi-Fi ELM327 TCP (Android & iOS)**: Connects over local TCP sockets (`192.168.0.10:35000`, `192.168.0.11:35000`, custom IP/port).
  - **Bluetooth Classic SPP/RFCOMM (Android)**: Native Kotlin `BluetoothClassicManager` via `MethodChannel` + `EventChannel` (zero legacy third-party plugin issues; clean iOS builds).
  - **Virtual ECU Demo Simulator**: Physics-driven ELM327 v2.3 simulator speaking real OBD-II hex frames (Idle, City, Highway, Sport 0–100 pull, and fault injection) so you can test every feature without a car.
- **Refined Automotive Dashboard**:
  - Custom `CustomPainter` 60/120fps Radial Tachometer & Speedometer with redline warning zones and glowing sweep trails
  - Motorsport LED-segmented Boost/Vacuum bar gauge
  - Live mini-sparkline telemetry tiles (Coolant, Oil Temp, Battery Voltage, Throttle, Load, Instant L/100km, Fuel Trims, MAF, Timing Advance)
  - Fullscreen OLED **HUD Mode** with horizontal mirror projection for windshield reflection
  - 4 switchable cockpit accent themes (Electric Cyan, Sport Chrono Amber, Emerald Eco, Crimson GT)
- **Full OBD-II Diagnostics**:
  - Mode 03 (Stored), Mode 07 (Pending), Mode 0A (Permanent) DTC scanning
  - Bilingual Georgian & English DTC encyclopedia with severity badges & probable causes
  - Mode 04 DTC / Check Engine (MIL) clear with confirmation dialog
  - Mode 02 Freeze Frame snapshot & Mode 01 PID 01 Emissions I/M Readiness monitors
- **Live Sensors & Multi-Channel Oscilloscope**:
  - 22+ SAE J1979 & derived PIDs with real-time search, category filters, min/max tracking, and simultaneous 3-channel `fl_chart` plotting
- **Performance & Vehicle Identity**:
  - Automatic 0–100 km/h (0–60 mph) acceleration timer with launch detection & best-run history
  - Mode 09 PID 02 VIN decoding (ISO-TP multi-frame), WMI manufacturer detection, active protocol & supported PIDs
- **Raw ELM327 AT Terminal**:
  - Interactive console for direct `ATZ`, `ATRV`, `ATDP`, `010C`, `0902` commands with millisecond latency display

## Quick Start (Android & iOS)

1. Install [Flutter SDK (3.22+)](https://docs.flutter.dev/get-started/install).
2. Open the project folder and bootstrap platform runners if needed:
   ```bash
   cd obd2_car_scanner
   flutter create . --org com.apexobd --platforms=android,ios
   flutter pub get
   ```
   *(Note: keep the custom `AndroidManifest.xml`, `MainActivity.kt`, `BluetoothClassicManager.kt`, `Info.plist`, and `Podfile` already provided in this project.)*
3. Run unit tests:
   ```bash
   flutter test
   ```
4. Run on Android or iOS:
   ```bash
   flutter run
   ```
   - For **iOS**: run `cd ios && pod install && cd ..` on macOS, then open `ios/Runner.xcworkspace` in Xcode or run `flutter run`.
   - For **Android release APK**: `flutter build apk --release`
