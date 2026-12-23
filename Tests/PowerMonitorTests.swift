import Foundation

func expect(_ condition: @autoclosure () -> Bool, _ message: String) {
    if !condition() {
        fputs("FAIL: \(message)\n", stderr)
        exit(1)
    }
}

func expectClose(_ a: Double?, _ b: Double, tol: Double = 0.05, _ message: String) {
    guard let a else {
        fputs("FAIL: \(message) (got nil, expected \(b))\n", stderr)
        exit(1)
    }
    if abs(a - b) > tol {
        fputs("FAIL: \(message) (got \(a), expected \(b))\n", stderr)
        exit(1)
    }
}

@main
struct PowerMonitorTests {
    static func main() {
        // 1. Apple Silicon MacBook charging via USB-C PD
        let mbChargingDict: [String: Any] = [
            "BatteryInstalled": true,
            "ExternalConnected": true,
            "IsCharging": true,
            "FullyCharged": false,
            "CurrentCapacity": 64,
            "MaxCapacity": 100,
            "Voltage": 12400,
            "InstantAmperage": 3800,
            "PowerTelemetryData": [
                "SystemPowerIn": 62400,
                "SystemVoltageIn": 20000,
                "SystemCurrentIn": 3120,
                "BatteryPower": 47120
            ],
            "AdapterDetails": [
                "Watts": 65,
                "AdapterVoltage": 20000,
                "Current": 3250,
                "Name": "USB-C PD"
            ]
        ]
        let snap1 = PowerParser.parseBatteryDictionary(mbChargingDict, ports: [])
        expect(snap1.shouldShowChargingPower, "MacBook charging should show charging power")
        expect(snap1.batteryPercent == 64, "Battery percent should be 64")
        expectClose(snap1.systemInputWatts, 62.4, "System input watts should be 62.4W")
        expectClose(snap1.batteryNetWatts, 47.12, "Battery net watts should be 47.12W")
        expectClose(snap1.adapterRatedWatts, 65.0, "Adapter rated watts should be 65W")
        expectClose(snap1.displayWatts(for: .systemInput), 62.4, "systemInput mode")
        expectClose(snap1.displayWatts(for: .batteryNet), 47.12, "batteryNet mode")
        expectClose(snap1.displayWatts(for: .adapterRated), 65.0, "adapterRated mode")

        // 2. Intel MacBook fallback (no PowerTelemetryData, signed negative/positive Amperage)
        let intelDict: [String: Any] = [
            "BatteryInstalled": true,
            "ExternalConnected": true,
            "IsCharging": true,
            "Voltage": 12500,
            "Amperage": 4000,
            "AdapterDetails": ["Watts": 96]
        ]
        let snap2 = PowerParser.parseBatteryDictionary(intelDict, ports: [], psPercent: 51)
        expect(snap2.shouldShowChargingPower, "Intel MacBook charging should show power")
        expectClose(snap2.batteryNetWatts, 50.0, "V*A fallback should compute 50.0W")
        expectClose(snap2.displayWatts(for: .systemInput), 50.0, "Fallback to batteryNet when telemetry missing")
        expectClose(snap2.displayWatts(for: .adapterRated), 96.0, "Adapter watts 96W")

        // 3. Negative discharging amperage encoded as UInt64 two's complement
        let negMa: Int64 = -1500
        let dischargingDict: [String: Any] = [
            "BatteryInstalled": true,
            "ExternalConnected": false,
            "IsCharging": false,
            "Voltage": 12000,
            "InstantAmperage": NSNumber(value: UInt64(bitPattern: negMa))
        ]
        let snap3 = PowerParser.parseBatteryDictionary(dischargingDict, ports: [])
        expect(!snap3.shouldShowChargingPower, "Discharging should not show charging power")
        expectClose(snap3.batteryNetWatts, -18.0, "Two's complement negative amperage should yield -18W")

        // 4. Desktop Mac (Mac mini, BatteryInstalled = false)
        let miniDict: [String: Any] = [
            "BatteryInstalled": false,
            "ExternalConnected": true,
            "IsCharging": false,
            "PowerTelemetryData": [
                "SystemPowerIn": 28842,
                "SystemVoltageIn": 12553,
                "SystemCurrentIn": 2297,
                "BatteryPower": 0
            ]
        ]
        let snap4 = PowerParser.parseBatteryDictionary(miniDict, ports: [])
        expect(!snap4.shouldShowChargingPower, "Desktop Mac without battery should not claim charging")
        expectClose(snap4.systemInputWatts, 28.84, "Desktop Mac should still parse SystemPowerIn")

        // 5. Port cable insertion diffing
        let pOld = [
            PortState(id: "1", displayName: "USB-C 1", portType: "USB-C", connected: false, plugEventCount: 0),
            PortState(id: "2", displayName: "USB-C 2", portType: "USB-C", connected: true, plugEventCount: 1)
        ]
        let pNew = [
            PortState(id: "1", displayName: "USB-C 1", portType: "USB-C", connected: true, plugEventCount: 1),
            PortState(id: "2", displayName: "USB-C 2", portType: "USB-C", connected: true, plugEventCount: 1)
        ]
        let events = PowerParser.diffPortEvents(previous: pOld, current: pNew)
        expect(events.count == 1 && events[0].inserted && events[0].portName == "USB-C 1", "Should detect USB-C 1 insertion")

        // 6. Formatting
        expect(PowerParser.formatWatts(62.44) == "62.4W", "Format <100W with 1 decimal")
        expect(PowerParser.formatWatts(138.2) == "138W", "Format >=100W rounded integer")
        expect(PowerParser.formatPortName(rawDescription: "Port-USB-C@2", portType: "USB-C", portNumber: 2) == "USB-C 2", "Port name formatting")

        // 7. Localization switching (zh-Hans / en)
        let savedLang = L10n.selectedLanguage
        L10n.selectedLanguage = .zhHans
        expect(L10n.isChinese, "zhHans should set isChinese = true")
        expect(L10n.menuAbout == "关于 WattBar", "Chinese About label")
        expect(L10n.toastConnectedCharging(port: "USB-C 1", watts: "63.4W") == "USB-C 1 已接入 · 充电 63.4W", "Chinese toast")

        L10n.selectedLanguage = .en
        expect(!L10n.isChinese, "en should set isChinese = false")
        expect(L10n.menuAbout == "About WattBar", "English About label")
        expect(L10n.toastConnectedCharging(port: "USB-C 1", watts: "63.4W") == "USB-C 1 Connected · Charging 63.4W", "English toast")
        L10n.selectedLanguage = savedLang

        print("ALL TESTS PASSED (7/7)")
    }
}
