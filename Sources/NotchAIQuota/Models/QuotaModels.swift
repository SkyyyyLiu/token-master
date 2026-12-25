import Foundation
import SwiftUI

enum ProviderID: String, CaseIterable, Identifiable, Codable {
    case antigravity
    case codex
    case deepseek
    case claude
    case workbuddy
    case battery

    var id: String { rawValue }

    var displayName: String {
        switch self {
        case .antigravity: return "Antigravity"
        case .codex: return "Codex"
        case .deepseek: return "DeepSeek"
        case .claude: return "Claude"
        case .workbuddy: return "WorkBuddy"
        case .battery: return "系统电量"
        }
    }

    var shortName: String {
        switch self {
        case .antigravity: return "AGY"
        case .codex: return "Codex"
        case .deepseek: return "DeepSeek"
        case .claude: return "Claude"
        case .workbuddy: return "WB"
        case .battery: return "电量"
        }
    }

    var appBundlePaths: [String] {
        switch self {
        case .antigravity:
            return ["/Applications/Antigravity.app"]
        case .codex:
            return ["/Applications/ChatGPT.app", "/Applications/Codex.app"]
        case .deepseek:
            return ["/Applications/DeepSeek.app"]
        case .claude:
            return ["/Applications/Claude.app"]
        case .workbuddy:
            return ["/Applications/WorkBuddy.app"]
        case .battery:
            return []
        }
    }

    var webDashboardURL: URL? {
        switch self {
        case .deepseek: return URL(string: "https://platform.deepseek.com/usage")
        case .claude: return URL(string: "https://claude.ai/settings/usage")
        case .battery: return URL(string: "x-apple.systempreferences:com.apple.Battery-Settings.extension")
        default: return nil
        }
    }
}

enum DockEdge: String, CaseIterable, Codable, Identifiable {
    case topNotch = "top"
    case leftEdge = "left"
    case rightEdge = "right"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .topNotch: return "顶部刘海 / 居中"
        case .leftEdge: return "屏幕左侧"
        case .rightEdge: return "屏幕右侧"
        }
    }

    var isVertical: Bool {
        self == .leftEdge || self == .rightEdge
    }
}

enum CollapsedDisplayStyle: String, CaseIterable, Codable, Identifiable {
    case twoLine = "twoLine"
    case compactSingleLine = "singleLine"
    case hoverOnly = "hoverOnly"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .twoLine: return "双行（额度 + 倒计时）"
        case .compactSingleLine: return "单行极简（仅额度）"
        case .hoverOnly: return "隐藏胶囊（悬停触发）"
        }
    }
}

enum DualWindowDisplayMode: String, CaseIterable, Codable, Identifiable {
    case sideBySide = "sideBySide"
    case concentric = "concentric"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .sideBySide: return "并排显示"
        case .concentric: return "套环显示模式"
        }
    }
}

enum MultiScreenStrategy: String, CaseIterable, Codable, Identifiable {
    case mainScreenOnly = "mainOnly"
    case followMouse = "followMouse"

    var id: String { rawValue }

    var label: String {
        switch self {
        case .mainScreenOnly: return "固定主屏"
        case .followMouse: return "跟随鼠标"
        }
    }
}

enum PopoverTab: Hashable, Identifiable {
    case overview
    case detail(ProviderID)

    var id: String {
        switch self {
        case .overview: return "overview"
        case .detail(let p): return p.rawValue
        }
    }
}

struct QuotaBucket: Identifiable, Equatable {
    let id: String
    let label: String
    let remainingFraction: Double // 0.0 ... 1.0
    let resetDate: Date?
    let windowMinutes: Int?
    let subtitle: String?
    /// True when the provider marks this window as not currently applicable (e.g. 5h limit while weekly cap is exhausted)
    var isDisabled: Bool = false
    /// No confirmed reading: distinguish from a genuine exhausted quota.
    var isUnavailable: Bool = false
    /// Optional model-family group name (e.g. "Gemini", "Claude/GPT") for structured detail display.
    var groupName: String? = nil

    var remainingPercent: Int {
        Int((max(0, min(1, remainingFraction)) * 100).rounded())
    }
}

struct WorkBuddySessionItem: Identifiable, Equatable {
    let id: String
    let title: String
    let credits: Double
    let turnCount: Int
    let updatedAt: Date
}

struct DeepSeekBalanceDetail: Equatable {
    let isAvailable: Bool
    let currency: String // "CNY" or "USD"
    let totalBalance: Double
    let grantedBalance: Double
    let toppedUpBalance: Double

    var currencySymbol: String {
        switch currency.uppercased() {
        case "CNY", "RMB": return "¥"
        case "USD": return "$"
        default: return "\(currency) "
        }
    }

    func formatted(_ amount: Double) -> String {
        "\(currencySymbol)\(String(format: "%.2f", amount))"
    }
}

enum BatteryPowerState: Equatable {
    case discharging
    case charging
    case chargedFull
    case acPaused
}

struct SystemBatteryDetail: Equatable {
    let percentage: Int
    let powerState: BatteryPowerState
    let isLowPowerMode: Bool
    let estimatedMinutes: Int?
    let isSlowChargingDraining: Bool
    let watts: Double?
    let adapterWatts: Int?
    let healthPercent: Int?
    let cycleCount: Int?
    let temperatureCelsius: Double?
    let voltageVolts: Double?

    var isPluggedIn: Bool {
        powerState != .discharging
    }

    var isWarningAmber: Bool {
        isLowPowerMode || (powerState == .discharging && percentage > 10 && percentage <= 20)
    }

    var formattedWatts: String {
        guard let w = watts else { return "--" }
        if abs(w) < 0.05 { return "0.0W" }
        let sign = w > 0 ? "+" : ""
        return "\(sign)\(String(format: "%.1f", w))W"
    }
}

enum ProviderStatus: Equatable {
    case ok
    case needsSetup(title: String, hint: String, actionCommand: String?)
    case needsCalibration(hint: String)
    case error(String)
}

struct ToolQuotaSnapshot: Identifiable, Equatable {
    let provider: ProviderID
    var status: ProviderStatus
    var planBadge: String?
    /// Primary ring fraction (0.0 ... 1.0)
    var primaryRemainingFraction: Double?
    /// Primary formatted value shown in compact & card view (e.g. "82%" or "1,240")
    var primaryValueText: String
    /// Unit suffix if applicable (e.g. "积分" for WorkBuddy)
    var primaryUnitText: String?
    /// Short countdown or expiry for compact pill (e.g. "2h15m", "31d", "--")
    var primaryTimeText: String
    /// Exact reset or expiry date
    var primaryResetDate: Date?
    /// Secondary caption under main card (e.g. "周剩余 91%" or "有效期至 01/21")
    var secondarySummaryText: String
    /// Detailed buckets (for Antigravity model groups or Codex 5h + Weekly)
    var buckets: [QuotaBucket]
    /// Extra WorkBuddy details
    var workBuddyRemainingCredits: Double? = nil
    var workBuddyCumulativeDBCredits: Double?
    var workBuddyTodayCredits: Double?
    var workBuddyRecentSessions: [WorkBuddySessionItem]
    /// Extra DeepSeek API balance details
    var deepSeekBalance: DeepSeekBalanceDetail? = nil
    var deepSeekSpend: DeepSeekSpendSummary? = nil
    /// Extra macOS System Battery telemetry
    var batteryDetail: SystemBatteryDetail? = nil
    /// Last synced timestamp
    var updatedAt: Date
    var sourceNote: String

    var id: ProviderID { provider }

    var isLowQuota: Bool {
        guard case .ok = status, let frac = primaryRemainingFraction else { return false }
        return frac <= 0.15
    }

    var compactScopeBuckets: [QuotaBucket] {
        if provider == .antigravity {
            let gemini = buckets.filter { $0.groupName == "Gemini" }
            if !gemini.isEmpty { return gemini }
        }
        return buckets
    }

    var compactShortBucket: QuotaBucket? {
        compactScopeBuckets
            .filter { ($0.windowMinutes ?? 99999) < 10080 }
            .min(by: { ($0.windowMinutes ?? 99999) < ($1.windowMinutes ?? 99999) })
    }

    var compactWeeklyBucket: QuotaBucket? {
        compactScopeBuckets.first { $0.windowMinutes == 10080 }
    }

    var isCompactWeeklyExhausted: Bool {
        guard let w = compactWeeklyBucket else { return false }
        return !w.isDisabled && !w.isUnavailable && w.remainingFraction <= 0.005
    }

    /// True when this provider has both an active 5h short window and an active 7d weekly window suitable for dual-ring display.
    var hasCompactDualWindows: Bool {
        guard case .ok = status else { return false }
        guard provider == .antigravity || provider == .codex || provider == .claude else { return false }
        guard let s = compactShortBucket, let w = compactWeeklyBucket else { return false }
        return !s.isUnavailable && !w.isUnavailable && !w.isDisabled
    }

    static func placeholder(for provider: ProviderID) -> ToolQuotaSnapshot {
        ToolQuotaSnapshot(
            provider: provider,
            status: .ok,
            planBadge: nil,
            primaryRemainingFraction: nil,
            primaryValueText: "--",
            primaryUnitText: nil,
            primaryTimeText: "--",
            primaryResetDate: nil,
            secondarySummaryText: "正在读取...",
            buckets: [],
            workBuddyCumulativeDBCredits: nil,
            workBuddyTodayCredits: nil,
            workBuddyRecentSessions: [],
            updatedAt: Date(),
            sourceNote: "初始化中"
        )
    }
}

struct WorkBuddyAnchor: Codable, Equatable {
    var remainingCredits: Double
    var totalPlanCredits: Double
    var expiresAt: Date?
    var baselineDBCumulativeCredits: Double
    var calibratedAt: Date
}

struct QuotaRefillEvent: Identifiable, Equatable {
    let id: UUID
    let provider: ProviderID
    let fromFraction: Double
    let toFraction: Double
    let message: String
    let createdAt: Date

    init(
        id: UUID = UUID(),
        provider: ProviderID,
        fromFraction: Double,
        toFraction: Double,
        message: String = "已重置"
    ) {
        self.id = id
        self.provider = provider
        self.fromFraction = max(0.02, min(1.0, fromFraction))
        self.toFraction = max(0.02, min(1.0, toFraction))
        self.message = message
        self.createdAt = Date()
    }
}

enum TimeFormatters {
    static func shortCountdown(to date: Date?, now: Date = Date()) -> String {
        guard let date = date else { return "--" }
        let seconds = Int(date.timeIntervalSince(now))
        if seconds <= 0 {
            return "已重置"
        }
        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        let minutes = (seconds % 3600) / 60
        if days > 0 {
            return hours > 0 ? "\(days)d\(hours)h" : "\(days)d"
        } else if hours > 0 {
            return "\(hours)h\(String(format: "%02d", minutes))m"
        } else {
            return "\(max(1, minutes))m"
        }
    }

    static func mediumCountdown(to date: Date?, now: Date = Date()) -> String {
        guard let date = date else { return "--" }
        let seconds = Int(date.timeIntervalSince(now))
        if seconds <= 0 {
            return "即将重置"
        }
        let days = seconds / 86400
        let hours = (seconds % 86400) / 3600
        let minutes = (seconds % 3600) / 60
        if days > 0 {
            return "\(days)天 \(hours)小时"
        } else if hours > 0 {
            return "\(hours)h \(minutes)m"
        } else {
            return "\(max(1, minutes))m"
        }
    }

    static func exactResetClock(_ date: Date?) -> String {
        guard let date = date else { return "--" }
        let cal = Calendar.current
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        if cal.isDateInToday(date) {
            fmt.dateFormat = "今日 HH:mm"
        } else if cal.isDateInTomorrow(date) {
            fmt.dateFormat = "明日 HH:mm"
        } else {
            fmt.dateFormat = "MM/dd HH:mm"
        }
        return fmt.string(from: date)
    }

    static func shortDate(_ date: Date?) -> String {
        guard let date = date else { return "未设置" }
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = "MM/dd"
        return fmt.string(from: date)
    }

    static func relativeUpdated(_ date: Date, now: Date = Date()) -> String {
        let diff = max(0, Int(now.timeIntervalSince(date)))
        if diff < 15 { return "刚刚" }
        if diff < 60 { return "\(diff)秒前" }
        let mins = diff / 60
        if mins < 60 { return "\(mins)分钟前" }
        return "\(mins / 60)小时前"
    }

    static func formatCredits(_ value: Double) -> String {
        if value >= 10000 {
            return String(format: "%.1fk", value / 1000.0)
        }
        let nf = NumberFormatter()
        nf.numberStyle = .decimal
        nf.maximumFractionDigits = value < 100 ? 1 : 0
        return nf.string(from: NSNumber(value: value)) ?? "\(Int(value))"
    }

    static func compactCredits(_ value: Double) -> String {
        if value >= 1000 {
            return String(format: "%.1fk", value / 1000.0)
        }
        return "\(Int(value.rounded()))"
    }
}
