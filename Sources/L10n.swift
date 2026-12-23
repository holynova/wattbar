import Foundation

enum AppLanguage: String, CaseIterable {
    case system = "system"
    case zhHans = "zh-Hans"
    case en = "en"

    var effectiveIsChinese: Bool {
        switch self {
        case .zhHans:
            return true
        case .en:
            return false
        case .system:
            let preferred = Locale.preferredLanguages.first?.lowercased() ?? ""
            return preferred.hasPrefix("zh")
        }
    }

    func menuTitle(currentIsChinese: Bool) -> String {
        switch self {
        case .system:
            return currentIsChinese ? "跟随系统" : "System Default"
        case .zhHans:
            return "简体中文"
        case .en:
            return "English"
        }
    }
}

enum L10n {
    private static let prefKey = "WattBar.language"

    static var selectedLanguage: AppLanguage {
        get {
            guard let raw = UserDefaults.standard.string(forKey: prefKey),
                  let lang = AppLanguage(rawValue: raw) else {
                return .system
            }
            return lang
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: prefKey)
        }
    }

    static var isChinese: Bool {
        selectedLanguage.effectiveIsChinese
    }

    static func t(_ zh: String, _ en: String) -> String {
        isChinese ? zh : en
    }

    static var metricSystemInput: String { t("实时输入功率（整机）", "System Input Power") }
    static var metricBatteryNet: String { t("电池净充入功率", "Battery Net Charge") }
    static var metricAdapterRated: String { t("适配器协商功率", "Adapter Rated Power") }

    static var genericPortName: String { t("接口", "Port") }
    static var powerCableName: String { t("电源线", "Power Cable") }
    static var simulatedAdapterName: String { t("USB-C PD 模拟电源", "Simulated USB-C PD") }

    static func toastConnectedCharging(port: String, watts: String) -> String {
        t("\(port) 已接入 · 充电 \(watts)", "\(port) Connected · Charging \(watts)")
    }

    static func toastConnectedChargingNoWatts(port: String) -> String {
        t("\(port) 已接入 · 正在充电", "\(port) Connected · Charging")
    }

    static func toastConnectedNotCharging(port: String) -> String {
        t("\(port) 已接入 · 未充电", "\(port) Connected · Not Charging")
    }

    static var tooltipCharging: String { t("WattBar · 正在充电", "WattBar · Charging") }
    static var tooltipFull: String { t("WattBar · 已接电源（已充满）", "WattBar · Plugged In (Full)") }
    static var tooltipPluggedNotCharging: String { t("WattBar · 已接电源（未充电）", "WattBar · Plugged In (Not Charging)") }
    static var tooltipIdle: String { t("WattBar · 等待充电线接入", "WattBar · Waiting for Cable") }

    static func headerSimCharging(_ watts: String) -> String {
        t("模拟充电中 · \(watts)", "Simulated Charging · \(watts)")
    }
    static func headerCharging(_ watts: String) -> String {
        t("正在充电 · \(watts)", "Charging · \(watts)")
    }
    static var headerNegotiating: String { t("正在充电（正在协商功率…）", "Charging (Negotiating…)") }
    static func headerDesktopInput(_ watts: String) -> String {
        t("台式 Mac（无电池）· 整机输入 \(watts)", "Desktop Mac · System Input \(watts)")
    }
    static var headerDesktopNoBattery: String { t("台式 Mac（无内置电池）", "Desktop Mac (No Battery)") }
    static var headerFull: String { t("已接电源 · 电池已充满", "Power Connected · Fully Charged") }
    static var headerPaused: String { t("已接电源 · 暂停充电", "Power Connected · Charging Paused") }
    static var headerOnBattery: String { t("使用电池供电 · 未接充电线", "On Battery · Unplugged") }
    static var headerReading: String { t("正在读取电源状态…", "Reading power status…") }

    static func rowBattery(_ pct: Int) -> String { t("电池电量：\(pct)%", "Battery: \(pct)%") }
    static func rowSystemInput(_ detail: String) -> String { t("整机输入：\(detail)", "System Input: \(detail)") }
    static func rowBatteryCharge(_ w: String) -> String { t("电池充入：\(w)", "Battery Charge: \(w)") }
    static func rowBatteryDischarge(_ w: String) -> String { t("电池放电：\(w)", "Battery Discharge: \(w)") }
    static func rowAdapterRated(_ detail: String) -> String { t("协商上限：\(detail)", "Adapter Rated: \(detail)") }
    static func rowActivePorts(_ ports: [String]) -> String {
        let joined = ports.joined(separator: isChinese ? "、" : ", ")
        return t("已接接口：\(joined)", "Active Ports: \(joined)")
    }
    static func rowLastEvent(time: String, port: String, inserted: Bool) -> String {
        if isChinese {
            return "最近插拔：\(time) \(port)\(inserted ? "已插入" : "已拔出")"
        }
        return "Last Event: \(time) \(port) \(inserted ? "plugged in" : "unplugged")"
    }

    static var menuMetricTitle: String { t("状态栏显示指标", "Menu Bar Metric") }
    static var menuLanguageTitle: String { t("语言 / Language", "Language / 语言") }
    static var menuToastToggle: String { t("插入线缆时右侧浮窗提示", "Right-Side Toast on Plug-in") }
    static var menuLaunchAtLogin: String { t("开机自动启动", "Launch at Login") }
    static var menuSimStop: String { t("结束模拟充电预览", "Stop Charging Preview") }
    static var menuSimStart: String { t("模拟线缆插入充电（预览）", "Simulate Charging Preview") }
    static var menuRefresh: String { t("立即刷新", "Refresh Now") }
    static var menuAbout: String { t("关于 WattBar", "About WattBar") }
    static var menuQuit: String { t("退出 WattBar", "Quit WattBar") }

    static var loginAlertTitle: String { t("无法切换开机自启", "Cannot Toggle Launch at Login") }
    static func loginAlertBody(_ err: String) -> String {
        t(
            "请先将 WattBar.app 移至「应用程序」文件夹后再开启。\n(\(err))",
            "Please move WattBar.app to /Applications before enabling Launch at Login.\n(\(err))"
        )
    }

    // About window
    static var aboutWindowTitle: String { t("关于 WattBar", "About WattBar") }
    static var aboutSubtitle: String {
        t(
            "极简原生 macOS 菜单栏线缆检测与充电功率显示工具",
            "Tiny native macOS menu bar cable & charging wattage monitor"
        )
    }
    static var aboutMeta: String {
        t(
            "纯 Swift + AppKit + IOKit · 零依赖 · MIT 开源协议",
            "Pure Swift + AppKit + IOKit · Zero Dependencies · MIT License"
        )
    }
    static var aboutOpenGitHub: String { t("访问 GitHub 仓库", "Open GitHub Repository") }
    static var aboutReleases: String { t("查看 Releases", "Releases") }
    static var aboutWebsite: String { t("项目主页", "Website") }
    static var aboutCopyright: String { "© 2026 holynova · github.com/holynova/wattbar" }
}
