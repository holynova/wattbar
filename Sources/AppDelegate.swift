import AppKit
import ServiceManagement

final class CableToastController {
    private var panel: NSPanel?
    private var dismissWorkItem: DispatchWorkItem?

    func show(message: String, symbolName: String, accentColor: NSColor, anchorButton: NSStatusBarButton?) {
        dismissWorkItem?.cancel()

        let panel = ensurePanel()
        guard let contentView = panel.contentView else { return }
        contentView.subviews.forEach { $0.removeFromSuperview() }

        let effectView = NSVisualEffectView(frame: contentView.bounds)
        effectView.autoresizingMask = [.width, .height]
        effectView.material = .hudWindow
        effectView.blendingMode = .behindWindow
        effectView.state = .active
        effectView.wantsLayer = true
        effectView.layer?.cornerRadius = 10
        effectView.layer?.masksToBounds = true
        effectView.layer?.borderWidth = 0.5
        effectView.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.35).cgColor

        let iconView = NSImageView()
        let symConfig = NSImage.SymbolConfiguration(pointSize: 13, weight: .semibold)
        iconView.image = NSImage(systemSymbolName: symbolName, accessibilityDescription: nil)?
            .withSymbolConfiguration(symConfig)
        iconView.contentTintColor = accentColor
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let label = NSTextField(labelWithString: message)
        label.font = NSFont.monospacedDigitSystemFont(ofSize: 12.5, weight: .medium)
        label.textColor = .labelColor
        label.lineBreakMode = .byTruncatingTail
        label.translatesAutoresizingMaskIntoConstraints = false

        effectView.addSubview(iconView)
        effectView.addSubview(label)
        contentView.addSubview(effectView)

        NSLayoutConstraint.activate([
            iconView.leadingAnchor.constraint(equalTo: effectView.leadingAnchor, constant: 12),
            iconView.centerYAnchor.constraint(equalTo: effectView.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 7),
            label.trailingAnchor.constraint(equalTo: effectView.trailingAnchor, constant: -14),
            label.centerYAnchor.constraint(equalTo: effectView.centerYAnchor)
        ])

        let textSize = (message as NSString).size(withAttributes: [.font: label.font!])
        let width = max(170, ceil(textSize.width) + 52)
        let height: CGFloat = 34

        let origin = calculateOrigin(size: NSSize(width: width, height: height), anchorButton: anchorButton)
        panel.setFrame(NSRect(origin: origin, size: NSSize(width: width, height: height)), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.16
            panel.animator().alphaValue = 1.0
        }

        let work = DispatchWorkItem { [weak self] in
            self?.hide()
        }
        dismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: work)
    }

    private func hide() {
        guard let panel else { return }
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.25
            panel.animator().alphaValue = 0.0
        }, completionHandler: {
            panel.orderOut(nil)
        })
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 220, height: 34),
            styleMask: [.borderless, .nonactivatingPanel],
            backing: .buffered,
            defer: false
        )
        p.isOpaque = false
        p.backgroundColor = .clear
        p.hasShadow = true
        p.level = .statusBar
        p.ignoresMouseEvents = true
        p.collectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        panel = p
        return p
    }

    private func calculateOrigin(size: NSSize, anchorButton: NSStatusBarButton?) -> NSPoint {
        if let button = anchorButton, let btnWindow = button.window {
            let btnFrame = btnWindow.frame
            let screenFrame = (btnWindow.screen ?? NSScreen.main)?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
            var x = btnFrame.midX - size.width / 2
            x = max(screenFrame.minX + 8, min(x, screenFrame.maxX - size.width - 8))
            let y = btnFrame.minY - size.height - 6
            return NSPoint(x: x, y: y)
        }
        let screenFrame = NSScreen.main?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        return NSPoint(x: screenFrame.maxX - size.width - 16, y: screenFrame.maxY - size.height - 10)
    }
}

final class AppDelegate: NSObject, NSApplicationDelegate {
    private enum PrefKey {
        static let metricMode = "WattBar.metricMode"
        static let showToast = "WattBar.showToast"
    }

    private var statusItem: NSStatusItem!
    private let monitor = PowerMonitor()
    private let toast = CableToastController()

    private var currentSnapshot: PowerSnapshot?
    private var lastEvent: CableEvent?
    private var isSimulatingCharging = false
    private var pendingInsertToastWorkItem: DispatchWorkItem?
    private var recentInsertedPortName: String?
    private var recentInsertedPortTime: Date?

    private var metricMode: PowerMetricMode {
        get {
            guard let raw = UserDefaults.standard.string(forKey: PrefKey.metricMode),
                  let mode = PowerMetricMode(rawValue: raw) else {
                return .systemInput
            }
            return mode
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: PrefKey.metricMode)
            renderUI()
        }
    }

    private var showToastOnCableEvent: Bool {
        get {
            if UserDefaults.standard.object(forKey: PrefKey.showToast) == nil {
                return true
            }
            return UserDefaults.standard.bool(forKey: PrefKey.showToast)
        }
        set {
            UserDefaults.standard.set(newValue, forKey: PrefKey.showToast)
            renderUI()
        }
    }

    private lazy var timeFormatter: DateFormatter = {
        let f = DateFormatter()
        f.dateFormat = "HH:mm:ss"
        return f
    }()

    func applicationDidFinishLaunching(_ notification: Notification) {
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.variableLength)
        statusItem.button?.imagePosition = .imageLeading

        monitor.onUpdate = { [weak self] snapshot, event in
            self?.handleMonitorUpdate(snapshot: snapshot, event: event)
        }
        monitor.start()
    }

    func applicationWillTerminate(_ notification: Notification) {
        monitor.stop()
    }

    private func handleMonitorUpdate(snapshot: PowerSnapshot, event: CableEvent?) {
        currentSnapshot = snapshot
        if let event {
            // Merge power-cable event with the physical port name if it arrived within 4 seconds
            let mergedPortName: String
            if event.inserted && event.isPowerCable && event.portName == "电源线",
               let recentName = recentInsertedPortName,
               let recentTime = recentInsertedPortTime,
               Date().timeIntervalSince(recentTime) < 4.0 {
                mergedPortName = recentName
            } else {
                mergedPortName = event.portName
            }

            if event.inserted && !event.isPowerCable {
                recentInsertedPortName = event.portName
                recentInsertedPortTime = event.timestamp
            }

            let mergedEvent = CableEvent(
                timestamp: event.timestamp,
                portName: mergedPortName,
                inserted: event.inserted,
                isPowerCable: event.isPowerCable
            )
            lastEvent = mergedEvent

            if showToastOnCableEvent && mergedEvent.inserted && !isSimulatingCharging {
                scheduleInsertToast(event: mergedEvent)
            }
        }
        renderUI()
    }

    private func scheduleInsertToast(event: CableEvent) {
        pendingInsertToastWorkItem?.cancel()

        // If already charging with a valid wattage reading, show immediately.
        if let snap = currentSnapshot, snap.shouldShowChargingPower, snap.displayWatts(for: metricMode) != nil {
            presentCableToast(event: event, snapshot: snap)
            return
        }

        // Otherwise wait briefly for USB-C PD negotiation to settle so we avoid flickering "未充电" -> "充电中".
        let work = DispatchWorkItem { [weak self] in
            guard let self, let snap = self.currentSnapshot, !self.isSimulatingCharging else { return }
            self.presentCableToast(event: event, snapshot: snap)
        }
        pendingInsertToastWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 1.4, execute: work)
    }

    private func presentCableToast(event: CableEvent, snapshot: PowerSnapshot) {
        if snapshot.shouldShowChargingPower {
            if let watts = snapshot.displayWatts(for: metricMode) {
                toast.show(
                    message: "\(event.portName) 已接入 · 充电 \(PowerParser.formatWatts(watts))",
                    symbolName: "bolt.fill",
                    accentColor: .systemGreen,
                    anchorButton: statusItem.button
                )
            } else {
                toast.show(
                    message: "\(event.portName) 已接入 · 正在充电",
                    symbolName: "bolt.fill",
                    accentColor: .systemGreen,
                    anchorButton: statusItem.button
                )
            }
        } else {
            toast.show(
                message: "\(event.portName) 已接入 · 未充电",
                symbolName: "cable.connector",
                accentColor: .secondaryLabelColor,
                anchorButton: statusItem.button
            )
        }
    }

    private var effectiveSnapshot: PowerSnapshot? {
        if isSimulatingCharging {
            return .simulatedCharging()
        }
        return currentSnapshot
    }

    private func renderUI() {
        guard let button = statusItem.button else { return }
        let snapshot = effectiveSnapshot

        if let snapshot, snapshot.shouldShowChargingPower {
            button.image = makeStatusSymbol("bolt.fill", fallback: "bolt")
            if let watts = snapshot.displayWatts(for: metricMode) {
                let title = " " + PowerParser.formatWatts(watts)
                button.attributedTitle = NSAttributedString(
                    string: title,
                    attributes: [
                        .font: NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
                    ]
                )
            } else {
                button.attributedTitle = NSAttributedString(string: "")
            }
            button.toolTip = "WattBar · 正在充电"
        } else if let snapshot, snapshot.batteryInstalled && snapshot.externalConnected {
            button.image = makeStatusSymbol("powerplug.fill", fallback: "bolt")
            button.attributedTitle = NSAttributedString(string: "")
            button.toolTip = snapshot.fullyCharged ? "WattBar · 已接电源（已充满）" : "WattBar · 已接电源（未充电）"
        } else {
            button.image = makeStatusSymbol("cable.connector", fallback: "bolt.slash")
            button.attributedTitle = NSAttributedString(string: "")
            button.toolTip = "WattBar · 等待充电线接入"
        }

        statusItem.menu = buildMenu(snapshot: snapshot)
    }

    private func makeStatusSymbol(_ name: String, fallback: String) -> NSImage? {
        let config = NSImage.SymbolConfiguration(pointSize: 13, weight: .medium)
        let img = (NSImage(systemSymbolName: name, accessibilityDescription: "WattBar")
            ?? NSImage(systemSymbolName: fallback, accessibilityDescription: "WattBar"))?
            .withSymbolConfiguration(config)
        img?.isTemplate = true
        return img
    }

    private func buildMenu(snapshot: PowerSnapshot?) -> NSMenu {
        let menu = NSMenu()
        menu.autoenablesItems = false

        // Status header
        let headerText: String
        if let snapshot {
            if snapshot.shouldShowChargingPower {
                if let w = snapshot.displayWatts(for: metricMode) {
                    headerText = isSimulatingCharging
                        ? "模拟充电中 · \(PowerParser.formatWatts(w))"
                        : "正在充电 · \(PowerParser.formatWatts(w))"
                } else {
                    headerText = "正在充电（正在协商功率…）"
                }
            } else if !snapshot.batteryInstalled {
                if let w = snapshot.systemInputWatts {
                    headerText = "台式 Mac（无电池）· 整机输入 \(PowerParser.formatWatts(w))"
                } else {
                    headerText = "台式 Mac（无内置电池）"
                }
            } else if snapshot.externalConnected {
                headerText = snapshot.fullyCharged ? "已接电源 · 电池已充满" : "已接电源 · 暂停充电"
            } else {
                headerText = "使用电池供电 · 未接充电线"
            }
        } else {
            headerText = "正在读取电源状态…"
        }

        let headerItem = NSMenuItem(title: headerText, action: nil, keyEquivalent: "")
        headerItem.isEnabled = false
        menu.addItem(headerItem)

        // Detailed telemetry rows
        if let snapshot {
            if let pct = snapshot.batteryPercent, snapshot.batteryInstalled {
                addInfoRow(to: menu, title: "电池电量：\(pct)%")
            }
            if let sysW = snapshot.systemInputWatts, sysW > 0.05 {
                var detail = "整机输入：\(PowerParser.formatWatts(sysW))"
                if let v = snapshot.systemInputVoltage, let a = snapshot.systemInputCurrent {
                    detail += String(format: " (%.1fV × %.2fA)", v, a)
                }
                addInfoRow(to: menu, title: detail)
            }
            if let battW = snapshot.batteryNetWatts, snapshot.batteryInstalled {
                let label = battW >= 0 ? "电池充入" : "电池放电"
                addInfoRow(to: menu, title: "\(label)：\(PowerParser.formatWatts(abs(battW)))")
            }
            if let ratedW = snapshot.adapterRatedWatts, ratedW > 0.5 {
                var detail = "协商上限：\(PowerParser.formatWatts(ratedW))"
                if let v = snapshot.adapterVoltage, let a = snapshot.adapterCurrent {
                    detail += String(format: " (%.0fV / %.2fA)", v, a)
                }
                addInfoRow(to: menu, title: detail)
            }

            let activePorts = snapshot.ports.filter { $0.connected }.map { $0.displayName }
            if !activePorts.isEmpty {
                addInfoRow(to: menu, title: "已接接口：\(activePorts.joined(separator: "、"))")
            }
        }

        if let event = lastEvent {
            let verb = event.inserted ? "已插入" : "已拔出"
            let time = timeFormatter.string(from: event.timestamp)
            addInfoRow(to: menu, title: "最近插拔：\(time) \(event.portName)\(verb)")
        }

        menu.addItem(.separator())

        // Metric mode submenu
        let modeMenuItem = NSMenuItem(title: "状态栏显示指标", action: nil, keyEquivalent: "")
        let modeSubmenu = NSMenu()
        for mode in PowerMetricMode.allCases {
            let item = NSMenuItem(title: mode.title, action: #selector(selectMetricMode(_:)), keyEquivalent: "")
            item.target = self
            item.representedObject = mode.rawValue
            item.state = (mode == metricMode) ? .on : .off
            modeSubmenu.addItem(item)
        }
        modeMenuItem.submenu = modeSubmenu
        menu.addItem(modeMenuItem)

        // Toast toggle
        let toastItem = NSMenuItem(title: "插入线缆时浮窗提示", action: #selector(toggleToast(_:)), keyEquivalent: "")
        toastItem.target = self
        toastItem.state = showToastOnCableEvent ? .on : .off
        menu.addItem(toastItem)

        // Launch at login toggle
        let loginItem = NSMenuItem(title: "开机自动启动", action: #selector(toggleLaunchAtLogin(_:)), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        menu.addItem(loginItem)

        // Simulation preview (especially helpful on desktop Macs without a battery)
        let simItem = NSMenuItem(
            title: isSimulatingCharging ? "结束模拟充电预览" : "模拟线缆插入充电（预览）",
            action: #selector(toggleSimulation(_:)),
            keyEquivalent: ""
        )
        simItem.target = self
        simItem.state = isSimulatingCharging ? .on : .off
        menu.addItem(simItem)

        menu.addItem(.separator())

        let refreshItem = NSMenuItem(title: "立即刷新", action: #selector(manualRefresh(_:)), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let quitItem = NSMenuItem(title: "退出 WattBar", action: #selector(quitApp(_:)), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        return menu
    }

    private func addInfoRow(to menu: NSMenu, title: String) {
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.isEnabled = false
        menu.addItem(item)
    }

    @objc private func selectMetricMode(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let mode = PowerMetricMode(rawValue: raw) else { return }
        metricMode = mode
    }

    @objc private func toggleToast(_ sender: NSMenuItem) {
        showToastOnCableEvent.toggle()
    }

    @objc private func toggleLaunchAtLogin(_ sender: NSMenuItem) {
        do {
            if SMAppService.mainApp.status == .enabled {
                try SMAppService.mainApp.unregister()
            } else {
                try SMAppService.mainApp.register()
            }
        } catch {
            let alert = NSAlert()
            alert.messageText = "无法切换开机自启"
            alert.informativeText = "请先将 WattBar.app 移至「应用程序」文件夹后再开启。\n(\(error.localizedDescription))"
            alert.runModal()
        }
        renderUI()
    }

    @objc private func toggleSimulation(_ sender: NSMenuItem) {
        isSimulatingCharging.toggle()
        if isSimulatingCharging && showToastOnCableEvent {
            let sim = PowerSnapshot.simulatedCharging()
            let simEvent = CableEvent(timestamp: Date(), portName: "USB-C 1", inserted: true, isPowerCable: true)
            presentCableToast(event: simEvent, snapshot: sim)
        }
        renderUI()
    }

    @objc private func manualRefresh(_ sender: NSMenuItem) {
        monitor.triggerImmediateRefresh(withNegotiationBurst: false)
    }

    @objc private func quitApp(_ sender: NSMenuItem) {
        NSApp.terminate(nil)
    }
}
