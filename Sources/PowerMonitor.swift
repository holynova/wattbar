import Foundation
import IOKit
import IOKit.ps

enum PowerMetricMode: String, CaseIterable {
    case systemInput = "systemInput"
    case batteryNet = "batteryNet"
    case adapterRated = "adapterRated"

    var title: String {
        switch self {
        case .systemInput: return L10n.metricSystemInput
        case .batteryNet: return L10n.metricBatteryNet
        case .adapterRated: return L10n.metricAdapterRated
        }
    }
}

struct PortState: Equatable {
    let id: String
    let displayName: String
    let portType: String
    let connected: Bool
    let plugEventCount: Int
}

struct CableEvent: Equatable {
    let timestamp: Date
    let portName: String
    let inserted: Bool
    let isPowerCable: Bool
}

struct PowerSnapshot: Equatable {
    let batteryInstalled: Bool
    let externalConnected: Bool
    let isCharging: Bool
    let fullyCharged: Bool
    let batteryPercent: Int?

    /// Real-time wall/adapter input power to the Mac (W), from PowerTelemetryData.SystemPowerIn
    let systemInputWatts: Double?
    let systemInputVoltage: Double?
    let systemInputCurrent: Double?

    /// Real-time net power flowing into (+) or out of (-) the battery (W)
    let batteryNetWatts: Double?

    /// Negotiated PD / MagSafe adapter max rating (W)
    let adapterRatedWatts: Double?
    let adapterVoltage: Double?
    let adapterCurrent: Double?
    let adapterName: String?

    /// Active built-in ports (USB-C, MagSafe, HDMI, etc.)
    let ports: [PortState]

    /// True if the Mac is actively charging its battery.
    var shouldShowChargingPower: Bool {
        batteryInstalled && externalConnected && isCharging
    }

    func displayWatts(for mode: PowerMetricMode) -> Double? {
        switch mode {
        case .systemInput:
            return positive(systemInputWatts) ?? positive(batteryNetWatts) ?? positive(adapterRatedWatts)
        case .batteryNet:
            return positive(batteryNetWatts) ?? positive(systemInputWatts) ?? positive(adapterRatedWatts)
        case .adapterRated:
            return positive(adapterRatedWatts) ?? positive(systemInputWatts) ?? positive(batteryNetWatts)
        }
    }

    private func positive(_ value: Double?) -> Double? {
        guard let value, value > 0.05 else { return nil }
        return value
    }

    static func simulatedCharging() -> PowerSnapshot {
        PowerSnapshot(
            batteryInstalled: true,
            externalConnected: true,
            isCharging: true,
            fullyCharged: false,
            batteryPercent: 68,
            systemInputWatts: 63.4,
            systemInputVoltage: 20.0,
            systemInputCurrent: 3.17,
            batteryNetWatts: 49.8,
            adapterRatedWatts: 65.0,
            adapterVoltage: 20.0,
            adapterCurrent: 3.25,
            adapterName: L10n.simulatedAdapterName,
            ports: [
                PortState(id: "sim-usbc-1", displayName: "USB-C 1", portType: "USB-C", connected: true, plugEventCount: 1)
            ]
        )
    }
}

enum PowerParser {
    /// Convert IORegistry NSNumber that may hold a signed 64-bit integer encoded as UInt64.
    static func signedInt64(_ raw: Any?) -> Int64? {
        guard let num = raw as? NSNumber else { return nil }
        let u = num.uint64Value
        return Int64(bitPattern: u)
    }

    static func doubleValue(_ raw: Any?) -> Double? {
        guard let num = raw as? NSNumber else { return nil }
        return num.doubleValue
    }

    static func boolValue(_ raw: Any?) -> Bool? {
        guard let num = raw as? NSNumber else { return nil }
        return num.boolValue
    }

    static func parseBatteryDictionary(_ dict: [String: Any], ports: [PortState], psPercent: Int? = nil) -> PowerSnapshot {
        let batteryInstalled = boolValue(dict["BatteryInstalled"]) ?? (
            (signedInt64(dict["MaxCapacity"]) ?? 0) > 0 || (signedInt64(dict["Voltage"]) ?? 0) > 0
        )
        let externalConnected = boolValue(dict["ExternalConnected"]) ?? false
        let isCharging = boolValue(dict["IsCharging"]) ?? false
        let fullyCharged = boolValue(dict["FullyCharged"]) ?? false

        var percent = psPercent
        if percent == nil,
           let cur = doubleValue(dict["CurrentCapacity"]),
           let maxCap = doubleValue(dict["MaxCapacity"]),
           maxCap > 0 {
            percent = Int(((cur / maxCap) * 100.0).rounded())
        }

        var systemInputWatts: Double?
        var systemInputVoltage: Double?
        var systemInputCurrent: Double?
        var batteryNetWatts: Double?

        if let telemetry = dict["PowerTelemetryData"] as? [String: Any] {
            if let pInMw = signedInt64(telemetry["SystemPowerIn"]), pInMw > 0 {
                systemInputWatts = Double(pInMw) / 1000.0
            }
            if let vInMv = signedInt64(telemetry["SystemVoltageIn"]), vInMv > 0 {
                systemInputVoltage = Double(vInMv) / 1000.0
            }
            if let cInMa = signedInt64(telemetry["SystemCurrentIn"]), cInMa > 0 {
                systemInputCurrent = Double(cInMa) / 1000.0
            }
            if systemInputWatts == nil, let v = systemInputVoltage, let a = systemInputCurrent {
                systemInputWatts = v * a
            }
            if let battMw = signedInt64(telemetry["BatteryPower"]) {
                let w = Double(battMw) / 1000.0
                if abs(w) > 0.01 {
                    batteryNetWatts = w
                }
            }
        }

        // Fallback for battery net watts using Voltage (mV) * InstantAmperage/Amperage (mA)
        if batteryNetWatts == nil,
           let voltageMv = signedInt64(dict["Voltage"]), voltageMv > 0 {
            let amperageMa = signedInt64(dict["InstantAmperage"]) ?? signedInt64(dict["Amperage"])
            if let amperageMa, amperageMa != 0 {
                batteryNetWatts = (Double(voltageMv) * Double(amperageMa)) / 1_000_000.0
            }
        }

        var adapterRatedWatts: Double?
        var adapterVoltage: Double?
        var adapterCurrent: Double?
        var adapterName: String?

        if let adapter = dict["AdapterDetails"] as? [String: Any] {
            if let w = doubleValue(adapter["Watts"]), w > 0 {
                adapterRatedWatts = w
            }
            if let vMv = doubleValue(adapter["AdapterVoltage"]), vMv > 0 {
                adapterVoltage = vMv / 1000.0
            }
            if let cMa = doubleValue(adapter["Current"]), cMa > 0 {
                adapterCurrent = cMa / 1000.0
            }
            if adapterRatedWatts == nil, let v = adapterVoltage, let a = adapterCurrent {
                adapterRatedWatts = v * a
            }
            adapterName = (adapter["Name"] as? String)
                ?? (adapter["Description"] as? String)
                ?? (adapter["Manufacturer"] as? String)
        }

        return PowerSnapshot(
            batteryInstalled: batteryInstalled,
            externalConnected: externalConnected,
            isCharging: isCharging,
            fullyCharged: fullyCharged,
            batteryPercent: percent,
            systemInputWatts: systemInputWatts,
            systemInputVoltage: systemInputVoltage,
            systemInputCurrent: systemInputCurrent,
            batteryNetWatts: batteryNetWatts,
            adapterRatedWatts: adapterRatedWatts,
            adapterVoltage: adapterVoltage,
            adapterCurrent: adapterCurrent,
            adapterName: adapterName,
            ports: ports
        )
    }

    static func diffPortEvents(previous: [PortState], current: [PortState], now: Date = Date()) -> [CableEvent] {
        let prevMap = Dictionary(uniqueKeysWithValues: previous.map { ($0.id, $0) })
        var events: [CableEvent] = []
        for port in current {
            guard let old = prevMap[port.id] else { continue }
            if !old.connected && port.connected {
                events.append(CableEvent(timestamp: now, portName: port.displayName, inserted: true, isPowerCable: false))
            } else if old.connected && !port.connected {
                events.append(CableEvent(timestamp: now, portName: port.displayName, inserted: false, isPowerCable: false))
            } else if port.connected && port.plugEventCount > old.plugEventCount {
                events.append(CableEvent(timestamp: now, portName: port.displayName, inserted: true, isPowerCable: false))
            }
        }
        return events
    }

    static func formatPortName(rawDescription: String?, portType: String?, portNumber: Int?) -> String {
        let type = (portType?.isEmpty == false ? portType! : nil) ?? {
            if let raw = rawDescription {
                if raw.localizedCaseInsensitiveContains("MagSafe") { return "MagSafe" }
                if raw.localizedCaseInsensitiveContains("USB-C") { return "USB-C" }
                if raw.localizedCaseInsensitiveContains("HDMI") { return "HDMI" }
            }
            return L10n.genericPortName
        }()

        if let num = portNumber, num > 0 {
            return "\(type) \(num)"
        }
        if let raw = rawDescription, let atIdx = raw.lastIndex(of: "@") {
            let suffix = raw[raw.index(after: atIdx)...]
            if !suffix.isEmpty {
                return "\(type) \(suffix)"
            }
        }
        return type
    }

    static func formatWatts(_ watts: Double) -> String {
        if watts >= 100.0 {
            return String(format: "%.0fW", watts)
        }
        return String(format: "%.1fW", watts)
    }
}

final class PowerMonitor {
    var onUpdate: ((PowerSnapshot, CableEvent?) -> Void)?

    private var notifyPort: IONotificationPortRef?
    private var powerSourceRunLoopSource: CFRunLoopSource?
    private var interestNotifiers: [io_object_t] = []
    private var pollingTimer: Timer?
    private var burstWorkItems: [DispatchWorkItem] = []

    private var lastSnapshot: PowerSnapshot?
    private var lastPorts: [PortState] = []

    func start() {
        setupPowerSourceNotification()
        setupIOKitNotifications()
        refresh(emitEvents: false)
    }

    func stop() {
        pollingTimer?.invalidate()
        pollingTimer = nil
        cancelBurstRefreshes()

        if let source = powerSourceRunLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .defaultMode)
            powerSourceRunLoopSource = nil
        }
        for notifier in interestNotifiers {
            IOObjectRelease(notifier)
        }
        interestNotifiers.removeAll()

        if let port = notifyPort {
            IONotificationPortDestroy(port)
            notifyPort = nil
        }
    }

    func triggerImmediateRefresh(withNegotiationBurst: Bool = false) {
        refresh(emitEvents: true)
        if withNegotiationBurst {
            scheduleNegotiationBurst()
        }
    }

    private func setupPowerSourceNotification() {
        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOPowerSourceCallbackType = { ctx in
            guard let ctx else { return }
            let monitor = Unmanaged<PowerMonitor>.fromOpaque(ctx).takeUnretainedValue()
            DispatchQueue.main.async {
                monitor.triggerImmediateRefresh(withNegotiationBurst: true)
            }
        }
        if let source = IOPSNotificationCreateRunLoopSource(callback, context)?.takeRetainedValue() {
            powerSourceRunLoopSource = source
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .defaultMode)
        }
    }

    private func setupIOKitNotifications() {
        guard let port = IONotificationPortCreate(kIOMainPortDefault) else { return }
        notifyPort = port
        let runLoopSource = IONotificationPortGetRunLoopSource(port).takeUnretainedValue()
        CFRunLoopAddSource(CFRunLoopGetMain(), runLoopSource, .defaultMode)

        registerInterest(matchingClass: "AppleSmartBattery", notifyPort: port)
        registerInterest(matchingClass: "IOPort", notifyPort: port)
    }

    private func registerInterest(matchingClass: String, notifyPort: IONotificationPortRef) {
        guard let matching = IOServiceMatching(matchingClass) else { return }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return
        }
        defer { IOObjectRelease(iterator) }

        let context = Unmanaged.passUnretained(self).toOpaque()
        let callback: IOServiceInterestCallback = { refcon, _, _, _ in
            guard let refcon else { return }
            let monitor = Unmanaged<PowerMonitor>.fromOpaque(refcon).takeUnretainedValue()
            DispatchQueue.main.async {
                monitor.triggerImmediateRefresh(withNegotiationBurst: true)
            }
        }

        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            if matchingClass == "IOPort" {
                let props = readProperties(for: service)
                if PowerParser.boolValue(props["BuiltIn"]) == false {
                    continue
                }
            }
            var notifier: io_object_t = 0
            let kr = IOServiceAddInterestNotification(
                notifyPort,
                service,
                kIOGeneralInterest,
                callback,
                context,
                &notifier
            )
            if kr == KERN_SUCCESS {
                interestNotifiers.append(notifier)
            }
        }
    }

    private func scheduleNegotiationBurst() {
        cancelBurstRefreshes()
        // USB-C PD negotiation typically settles 0.5s - 3.0s after physical cable insertion.
        let delays: [TimeInterval] = [0.6, 1.6, 3.2]
        for delay in delays {
            let item = DispatchWorkItem { [weak self] in
                self?.refresh(emitEvents: true)
            }
            burstWorkItems.append(item)
            DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: item)
        }
    }

    private func cancelBurstRefreshes() {
        for item in burstWorkItems {
            item.cancel()
        }
        burstWorkItems.removeAll()
    }

    private func updatePollingSchedule(isCharging: Bool) {
        if isCharging {
            guard pollingTimer == nil else { return }
            pollingTimer = Timer.scheduledTimer(withTimeInterval: 2.0, repeats: true) { [weak self] _ in
                self?.refresh(emitEvents: true)
            }
            pollingTimer?.tolerance = 0.5
        } else {
            pollingTimer?.invalidate()
            pollingTimer = nil
        }
    }

    private func refresh(emitEvents: Bool) {
        let ports = readBuiltInPorts()
        let batteryDict = readBatteryProperties()
        let psPercent = readPowerSourcePercent()
        let snapshot = PowerParser.parseBatteryDictionary(batteryDict, ports: ports, psPercent: psPercent)

        var event: CableEvent?
        if emitEvents, let prev = lastSnapshot {
            let portEvents = PowerParser.diffPortEvents(previous: lastPorts, current: ports)
            if let insertedPort = portEvents.first(where: { $0.inserted }) {
                event = CableEvent(
                    timestamp: insertedPort.timestamp,
                    portName: insertedPort.portName,
                    inserted: true,
                    isPowerCable: snapshot.externalConnected && !prev.externalConnected
                )
            } else if !prev.externalConnected && snapshot.externalConnected {
                event = CableEvent(timestamp: Date(), portName: L10n.powerCableName, inserted: true, isPowerCable: true)
            } else if prev.externalConnected && !snapshot.externalConnected {
                event = CableEvent(timestamp: Date(), portName: L10n.powerCableName, inserted: false, isPowerCable: true)
            } else if let removedPort = portEvents.first(where: { !$0.inserted }) {
                event = removedPort
            }
        }

        lastPorts = ports
        lastSnapshot = snapshot
        updatePollingSchedule(isCharging: snapshot.shouldShowChargingPower)
        onUpdate?(snapshot, event)
    }

    private func readBatteryProperties() -> [String: Any] {
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        guard service != 0 else { return [:] }
        defer { IOObjectRelease(service) }
        return readProperties(for: service)
    }

    private func readBuiltInPorts() -> [PortState] {
        guard let matching = IOServiceMatching("IOPort") else { return [] }
        var iterator: io_iterator_t = 0
        guard IOServiceGetMatchingServices(kIOMainPortDefault, matching, &iterator) == KERN_SUCCESS else {
            return []
        }
        defer { IOObjectRelease(iterator) }

        var result: [PortState] = []
        while case let service = IOIteratorNext(iterator), service != 0 {
            defer { IOObjectRelease(service) }
            let props = readProperties(for: service)
            if PowerParser.boolValue(props["BuiltIn"]) == false {
                continue
            }
            guard let connected = PowerParser.boolValue(props["ConnectionActive"]) else {
                continue
            }
            let rawDesc = (props["PortDescription"] as? String) ?? (props["Description"] as? String)
            let portType = props["PortTypeDescription"] as? String ?? ""
            let portNumber = PowerParser.signedInt64(props["PortNumber"]).map(Int.init)
            let plugCount = PowerParser.signedInt64(props["Plug Event Count"]).map(Int.init) ?? 0

            var entryId: UInt64 = 0
            IORegistryEntryGetRegistryEntryID(service, &entryId)
            let id = entryId != 0 ? String(entryId) : (rawDesc ?? UUID().uuidString)
            let displayName = PowerParser.formatPortName(rawDescription: rawDesc, portType: portType, portNumber: portNumber)

            result.append(PortState(
                id: id,
                displayName: displayName,
                portType: portType,
                connected: connected,
                plugEventCount: plugCount
            ))
        }

        return result.sorted { $0.displayName < $1.displayName }
    }

    private func readProperties(for service: io_registry_entry_t) -> [String: Any] {
        var unmanaged: Unmanaged<CFMutableDictionary>?
        let kr = IORegistryEntryCreateCFProperties(service, &unmanaged, kCFAllocatorDefault, 0)
        guard kr == KERN_SUCCESS, let dict = unmanaged?.takeRetainedValue() as? [String: Any] else {
            return [:]
        }
        return dict
    }

    private func readPowerSourcePercent() -> Int? {
        guard let blob = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
              let list = IOPSCopyPowerSourcesList(blob)?.takeRetainedValue() as? [CFTypeRef] else {
            return nil
        }
        for ps in list {
            guard let desc = IOPSGetPowerSourceDescription(blob, ps)?.takeUnretainedValue() as? [String: Any],
                  let type = desc[kIOPSTypeKey] as? String,
                  type == kIOPSInternalBatteryType else {
                continue
            }
            if let cur = desc[kIOPSCurrentCapacityKey] as? Int,
               let maxCap = desc[kIOPSMaxCapacityKey] as? Int,
               maxCap > 0 {
                return Int((Double(cur) / Double(maxCap) * 100.0).rounded())
            }
        }
        return nil
    }
}
