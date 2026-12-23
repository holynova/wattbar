import AppKit
import ServiceManagement

enum AppLinks {
    static let githubRepo = URL(string: "https://github.com/holynova/wattbar")!
    static let githubReleases = URL(string: "https://github.com/holynova/wattbar/releases")!
    static let website = URL(string: "https://tools.xiaosang.cc/wattbar/")!
}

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
        effectView.layer?.cornerRadius = 11
        effectView.layer?.masksToBounds = true
        effectView.layer?.borderWidth = 0.5
        effectView.layer?.borderColor = NSColor.separatorColor.withAlphaComponent(0.38).cgColor

        let iconView = NSImageView()
        let symConfig = NSImage.SymbolConfiguration(pointSize: 13.5, weight: .semibold)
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
            iconView.leadingAnchor.constraint(equalTo: effectView.leadingAnchor, constant: 13),
            iconView.centerYAnchor.constraint(equalTo: effectView.centerYAnchor),
            label.leadingAnchor.constraint(equalTo: iconView.trailingAnchor, constant: 8),
            label.trailingAnchor.constraint(equalTo: effectView.trailingAnchor, constant: -14),
            label.centerYAnchor.constraint(equalTo: effectView.centerYAnchor)
        ])

        let textSize = (message as NSString).size(withAttributes: [.font: label.font!])
        let width = max(180, min(400, ceil(textSize.width) + 54))
        let height: CGFloat = 36

        let finalOrigin = calculateRightEdgeOrigin(size: NSSize(width: width, height: height), anchorButton: anchorButton)
        let startOrigin = NSPoint(x: finalOrigin.x + 14, y: finalOrigin.y)
        panel.setFrame(NSRect(origin: startOrigin, size: NSSize(width: width, height: height)), display: true)
        panel.alphaValue = 0
        panel.orderFrontRegardless()

        NSAnimationContext.runAnimationGroup { ctx in
            ctx.duration = 0.18
            ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
            panel.animator().alphaValue = 1.0
            panel.animator().setFrameOrigin(finalOrigin)
        }

        let work = DispatchWorkItem { [weak self] in
            self?.hide()
        }
        dismissWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 2.8, execute: work)
    }

    private func hide() {
        guard let panel else { return }
        let exitOrigin = NSPoint(x: panel.frame.origin.x + 10, y: panel.frame.origin.y)
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.22
            ctx.timingFunction = CAMediaTimingFunction(name: .easeIn)
            panel.animator().alphaValue = 0.0
            panel.animator().setFrameOrigin(exitOrigin)
        }, completionHandler: {
            panel.orderOut(nil)
        })
    }

    private func ensurePanel() -> NSPanel {
        if let panel { return panel }
        let p = NSPanel(
            contentRect: NSRect(x: 0, y: 0, width: 220, height: 36),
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

    /// Always anchor neatly to the top-right edge of the active screen (like macOS notification banners).
    private func calculateRightEdgeOrigin(size: NSSize, anchorButton: NSStatusBarButton?) -> NSPoint {
        let screen = anchorButton?.window?.screen ?? NSScreen.main ?? NSScreen.screens.first
        let visibleFrame = screen?.visibleFrame ?? NSRect(x: 0, y: 0, width: 1440, height: 900)
        let x = visibleFrame.maxX - size.width - 14
        let y = visibleFrame.maxY - size.height - 10
        return NSPoint(x: x, y: y)
    }
}

final class AboutWindowController: NSWindowController {
    private let width: CGFloat = 356
    private let height: CGFloat = 306

    init() {
        let window = NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: width, height: height),
            styleMask: [.titled, .closable],
            backing: .buffered,
            defer: false
        )
        window.isReleasedWhenClosed = false
        window.titlebarAppearsTransparent = true
        window.isMovableByWindowBackground = true
        window.standardWindowButton(.miniaturizeButton)?.isHidden = true
        window.standardWindowButton(.zoomButton)?.isHidden = true
        super.init(window: window)
        rebuildContent()
    }

    required init?(coder: NSCoder) {
        fatalError("init(coder:) has not been implemented")
    }

    func showCentered() {
        rebuildContent()
        window?.center()
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }

    func refreshIfVisible() {
        guard window?.isVisible == true else { return }
        rebuildContent()
    }

    private func rebuildContent() {
        guard let window else { return }
        window.title = L10n.aboutWindowTitle

        let root = NSView(frame: NSRect(x: 0, y: 0, width: width, height: height))

        let iconView = NSImageView()
        iconView.image = NSApp.applicationIconImage
        iconView.imageScaling = .scaleProportionallyUpOrDown
        iconView.translatesAutoresizingMaskIntoConstraints = false

        let nameLabel = NSTextField(labelWithString: "WattBar")
        nameLabel.font = NSFont.systemFont(ofSize: 20, weight: .bold)
        nameLabel.alignment = .center
        nameLabel.translatesAutoresizingMaskIntoConstraints = false

        let shortVersion = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "1.1.0"
        let buildNumber = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "2"
        let versionLabel = NSTextField(labelWithString: "v\(shortVersion) (\(buildNumber))")
        versionLabel.font = NSFont.monospacedDigitSystemFont(ofSize: 12, weight: .medium)
        versionLabel.textColor = .secondaryLabelColor
        versionLabel.alignment = .center
        versionLabel.translatesAutoresizingMaskIntoConstraints = false

        let subtitleLabel = NSTextField(wrappingLabelWithString: L10n.aboutSubtitle)
        subtitleLabel.font = NSFont.systemFont(ofSize: 12.5, weight: .regular)
        subtitleLabel.textColor = .labelColor
        subtitleLabel.alignment = .center
        subtitleLabel.translatesAutoresizingMaskIntoConstraints = false

        let metaLabel = NSTextField(labelWithString: L10n.aboutMeta)
        metaLabel.font = NSFont.systemFont(ofSize: 11, weight: .regular)
        metaLabel.textColor = .secondaryLabelColor
        metaLabel.alignment = .center
        metaLabel.translatesAutoresizingMaskIntoConstraints = false

        let githubButton = NSButton(title: L10n.aboutOpenGitHub, target: self, action: #selector(openGitHub))
        githubButton.bezelStyle = .rounded
        githubButton.keyEquivalent = "\r"
        githubButton.translatesAutoresizingMaskIntoConstraints = false

        let releasesButton = NSButton(title: L10n.aboutReleases, target: self, action: #selector(openReleases))
        releasesButton.bezelStyle = .rounded
        releasesButton.translatesAutoresizingMaskIntoConstraints = false

        let websiteButton = NSButton(title: L10n.aboutWebsite, target: self, action: #selector(openWebsite))
        websiteButton.bezelStyle = .rounded
        websiteButton.translatesAutoresizingMaskIntoConstraints = false

        let secondaryRow = NSStackView(views: [releasesButton, websiteButton])
        secondaryRow.orientation = .horizontal
        secondaryRow.spacing = 10
        secondaryRow.distribution = .fillEqually
        secondaryRow.translatesAutoresizingMaskIntoConstraints = false

        let footerLabel = NSTextField(labelWithString: L10n.aboutCopyright)
        footerLabel.font = NSFont.monospacedSystemFont(ofSize: 10.5, weight: .regular)
        footerLabel.textColor = .tertiaryLabelColor
        footerLabel.alignment = .center
        footerLabel.translatesAutoresizingMaskIntoConstraints = false

        for sub in [iconView, nameLabel, versionLabel, subtitleLabel, metaLabel, githubButton, secondaryRow, footerLabel] {
            root.addSubview(sub)
        }

        NSLayoutConstraint.activate([
            iconView.topAnchor.constraint(equalTo: root.topAnchor, constant: 18),
            iconView.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            iconView.widthAnchor.constraint(equalToConstant: 72),
            iconView.heightAnchor.constraint(equalToConstant: 72),

            nameLabel.topAnchor.constraint(equalTo: iconView.bottomAnchor, constant: 10),
            nameLabel.centerXAnchor.constraint(equalTo: root.centerXAnchor),

            versionLabel.topAnchor.constraint(equalTo: nameLabel.bottomAnchor, constant: 2),
            versionLabel.centerXAnchor.constraint(equalTo: root.centerXAnchor),

            subtitleLabel.topAnchor.constraint(equalTo: versionLabel.bottomAnchor, constant: 12),
            subtitleLabel.leadingAnchor.constraint(equalTo: root.leadingAnchor, constant: 26),
            subtitleLabel.trailingAnchor.constraint(equalTo: root.trailingAnchor, constant: -26),

            metaLabel.topAnchor.constraint(equalTo: subtitleLabel.bottomAnchor, constant: 6),
            metaLabel.centerXAnchor.constraint(equalTo: root.centerXAnchor),

            githubButton.topAnchor.constraint(equalTo: metaLabel.bottomAnchor, constant: 18),
            githubButton.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            githubButton.widthAnchor.constraint(equalToConstant: 212),

            secondaryRow.topAnchor.constraint(equalTo: githubButton.bottomAnchor, constant: 8),
            secondaryRow.centerXAnchor.constraint(equalTo: root.centerXAnchor),
            secondaryRow.widthAnchor.constraint(equalToConstant: 212),

            footerLabel.bottomAnchor.constraint(equalTo: root.bottomAnchor, constant: -14),
            footerLabel.centerXAnchor.constraint(equalTo: root.centerXAnchor)
        ])

        window.contentView = root
    }

    @objc private func openGitHub() {
        NSWorkspace.shared.open(AppLinks.githubRepo)
    }

    @objc private func openReleases() {
        NSWorkspace.shared.open(AppLinks.githubReleases)
    }

    @objc private func openWebsite() {
        NSWorkspace.shared.open(AppLinks.website)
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
    private lazy var aboutController = AboutWindowController()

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
            let isGenericPowerName = (event.portName == "电源线" || event.portName == "Power Cable")
            let mergedPortName: String
            if event.inserted && event.isPowerCable && isGenericPowerName,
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

        if let snap = currentSnapshot, snap.shouldShowChargingPower, snap.displayWatts(for: metricMode) != nil {
            presentCableToast(event: event, snapshot: snap)
            return
        }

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
                    message: L10n.toastConnectedCharging(port: event.portName, watts: PowerParser.formatWatts(watts)),
                    symbolName: "bolt.fill",
                    accentColor: .systemGreen,
                    anchorButton: statusItem.button
                )
            } else {
                toast.show(
                    message: L10n.toastConnectedChargingNoWatts(port: event.portName),
                    symbolName: "bolt.fill",
                    accentColor: .systemGreen,
                    anchorButton: statusItem.button
                )
            }
        } else {
            toast.show(
                message: L10n.toastConnectedNotCharging(port: event.portName),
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
            button.toolTip = L10n.tooltipCharging
        } else if let snapshot, snapshot.batteryInstalled && snapshot.externalConnected {
            button.image = makeStatusSymbol("powerplug.fill", fallback: "bolt")
            button.attributedTitle = NSAttributedString(string: "")
            button.toolTip = snapshot.fullyCharged ? L10n.tooltipFull : L10n.tooltipPluggedNotCharging
        } else {
            button.image = makeStatusSymbol("cable.connector", fallback: "bolt.slash")
            button.attributedTitle = NSAttributedString(string: "")
            button.toolTip = L10n.tooltipIdle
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

        let headerText: String
        if let snapshot {
            if snapshot.shouldShowChargingPower {
                if let w = snapshot.displayWatts(for: metricMode) {
                    let formatted = PowerParser.formatWatts(w)
                    headerText = isSimulatingCharging
                        ? L10n.headerSimCharging(formatted)
                        : L10n.headerCharging(formatted)
                } else {
                    headerText = L10n.headerNegotiating
                }
            } else if !snapshot.batteryInstalled {
                if let w = snapshot.systemInputWatts {
                    headerText = L10n.headerDesktopInput(PowerParser.formatWatts(w))
                } else {
                    headerText = L10n.headerDesktopNoBattery
                }
            } else if snapshot.externalConnected {
                headerText = snapshot.fullyCharged ? L10n.headerFull : L10n.headerPaused
            } else {
                headerText = L10n.headerOnBattery
            }
        } else {
            headerText = L10n.headerReading
        }

        addInfoRow(to: menu, title: headerText)

        if let snapshot {
            if let pct = snapshot.batteryPercent, snapshot.batteryInstalled {
                addInfoRow(to: menu, title: L10n.rowBattery(pct))
            }
            if let sysW = snapshot.systemInputWatts, sysW > 0.05 {
                var detail = PowerParser.formatWatts(sysW)
                if let v = snapshot.systemInputVoltage, let a = snapshot.systemInputCurrent {
                    detail += String(format: " (%.1fV × %.2fA)", v, a)
                }
                addInfoRow(to: menu, title: L10n.rowSystemInput(detail))
            }
            if let battW = snapshot.batteryNetWatts, snapshot.batteryInstalled {
                let wStr = PowerParser.formatWatts(abs(battW))
                addInfoRow(to: menu, title: battW >= 0 ? L10n.rowBatteryCharge(wStr) : L10n.rowBatteryDischarge(wStr))
            }
            if let ratedW = snapshot.adapterRatedWatts, ratedW > 0.5 {
                var detail = PowerParser.formatWatts(ratedW)
                if let v = snapshot.adapterVoltage, let a = snapshot.adapterCurrent {
                    detail += String(format: " (%.0fV / %.2fA)", v, a)
                }
                addInfoRow(to: menu, title: L10n.rowAdapterRated(detail))
            }

            let activePorts = snapshot.ports.filter { $0.connected }.map { $0.displayName }
            if !activePorts.isEmpty {
                addInfoRow(to: menu, title: L10n.rowActivePorts(activePorts))
            }
        }

        if let event = lastEvent {
            let time = timeFormatter.string(from: event.timestamp)
            addInfoRow(to: menu, title: L10n.rowLastEvent(time: time, port: event.portName, inserted: event.inserted))
        }

        menu.addItem(.separator())

        // Metric mode submenu
        let modeMenuItem = NSMenuItem(title: L10n.menuMetricTitle, action: nil, keyEquivalent: "")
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

        // Language submenu
        let langMenuItem = NSMenuItem(title: L10n.menuLanguageTitle, action: nil, keyEquivalent: "")
        let langSubmenu = NSMenu()
        let currentLang = L10n.selectedLanguage
        for lang in AppLanguage.allCases {
            let item = NSMenuItem(
                title: lang.menuTitle(currentIsChinese: L10n.isChinese),
                action: #selector(selectLanguage(_:)),
                keyEquivalent: ""
            )
            item.target = self
            item.representedObject = lang.rawValue
            item.state = (lang == currentLang) ? .on : .off
            langSubmenu.addItem(item)
        }
        langMenuItem.submenu = langSubmenu
        menu.addItem(langMenuItem)

        // Right-side toast toggle
        let toastItem = NSMenuItem(title: L10n.menuToastToggle, action: #selector(toggleToast(_:)), keyEquivalent: "")
        toastItem.target = self
        toastItem.state = showToastOnCableEvent ? .on : .off
        menu.addItem(toastItem)

        // Launch at login toggle
        let loginItem = NSMenuItem(title: L10n.menuLaunchAtLogin, action: #selector(toggleLaunchAtLogin(_:)), keyEquivalent: "")
        loginItem.target = self
        loginItem.state = (SMAppService.mainApp.status == .enabled) ? .on : .off
        menu.addItem(loginItem)

        // Simulation preview
        let simItem = NSMenuItem(
            title: isSimulatingCharging ? L10n.menuSimStop : L10n.menuSimStart,
            action: #selector(toggleSimulation(_:)),
            keyEquivalent: ""
        )
        simItem.target = self
        simItem.state = isSimulatingCharging ? .on : .off
        menu.addItem(simItem)

        menu.addItem(.separator())

        let refreshItem = NSMenuItem(title: L10n.menuRefresh, action: #selector(manualRefresh(_:)), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let aboutItem = NSMenuItem(title: L10n.menuAbout, action: #selector(showAbout(_:)), keyEquivalent: "")
        aboutItem.target = self
        menu.addItem(aboutItem)

        let quitItem = NSMenuItem(title: L10n.menuQuit, action: #selector(quitApp(_:)), keyEquivalent: "q")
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

    @objc private func selectLanguage(_ sender: NSMenuItem) {
        guard let raw = sender.representedObject as? String,
              let lang = AppLanguage(rawValue: raw) else { return }
        L10n.selectedLanguage = lang
        aboutController.refreshIfVisible()
        renderUI()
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
            alert.messageText = L10n.loginAlertTitle
            alert.informativeText = L10n.loginAlertBody(error.localizedDescription)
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

    @objc private func showAbout(_ sender: NSMenuItem) {
        aboutController.showCentered()
    }

    @objc private func quitApp(_ sender: NSMenuItem) {
        NSApp.terminate(nil)
    }
}
