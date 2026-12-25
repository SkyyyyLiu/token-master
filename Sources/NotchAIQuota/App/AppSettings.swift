import Foundation
import SwiftUI
import ServiceManagement

@MainActor
final class AppSettings: ObservableObject {
    static let shared = AppSettings()

    private enum Keys {
        static let dockEdge = "dockEdge"
        static let sideVerticalRatio = "sideVerticalRatio"
        static let sideAutoHide = "sideAutoHide"
        static let hideInFullScreen = "hideInFullScreen"
        static let collapsedStyle = "collapsedStyle"
        static let dualWindowDisplayMode = "dualWindowDisplayMode"
        static let multiScreenStrategy = "multiScreenStrategy"
        static let refreshIntervalSeconds = "refreshIntervalSeconds"
        static let workBuddyAnchor = "workBuddyAnchor"
        static let agyCLIPath = "agyCLIPath"
        static let enabledProviders = "enabledProviders"
        static let providerOrder = "providerOrder"
        static let didMigrateDefaultBattery = "didMigrateDefaultBattery"
    }

    /// True on MacBooks with an internal battery; false on desktop Macs (Mac mini / Mac Studio / iMac).
    let hasInternalBattery: Bool

    @Published var dockEdge: DockEdge {
        didSet { defaults.set(dockEdge.rawValue, forKey: Keys.dockEdge) }
    }

    /// Vertical position ratio (0.14...0.84) when docked on left or right screen edge
    @Published var sideVerticalRatio: Double {
        didSet { defaults.set(sideVerticalRatio, forKey: Keys.sideVerticalRatio) }
    }

    /// When docked on left/right edge, collapse into an ultra-slim curved frosted ear tab until hovered
    @Published var sideAutoHide: Bool {
        didSet { defaults.set(sideAutoHide, forKey: Keys.sideAutoHide) }
    }

    /// Automatically hide floating overlay when watching fullscreen videos or giving fullscreen presentations
    @Published var hideInFullScreen: Bool {
        didSet { defaults.set(hideInFullScreen, forKey: Keys.hideInFullScreen) }
    }

    @Published var collapsedStyle: CollapsedDisplayStyle {
        didSet { defaults.set(collapsedStyle.rawValue, forKey: Keys.collapsedStyle) }
    }

    @Published var dualWindowDisplayMode: DualWindowDisplayMode {
        didSet { defaults.set(dualWindowDisplayMode.rawValue, forKey: Keys.dualWindowDisplayMode) }
    }

    @Published var multiScreenStrategy: MultiScreenStrategy {
        didSet { defaults.set(multiScreenStrategy.rawValue, forKey: Keys.multiScreenStrategy) }
    }

    @Published var refreshIntervalSeconds: Int {
        didSet { defaults.set(refreshIntervalSeconds, forKey: Keys.refreshIntervalSeconds) }
    }

    /// Fixed alert threshold for percentage-based tools (< 10%)
    let lowQuotaThreshold: Double = 0.10

    @Published var enabledProviders: Set<ProviderID> {
        didSet {
            let raw = enabledProviders.map(\.rawValue)
            defaults.set(raw, forKey: Keys.enabledProviders)
        }
    }

    @Published var providerOrder: [ProviderID] {
        didSet {
            defaults.set(providerOrder.map(\.rawValue), forKey: Keys.providerOrder)
        }
    }

    @Published var workBuddyAnchor: WorkBuddyAnchor? {
        didSet {
            if let anchor = workBuddyAnchor, let data = try? JSONEncoder().encode(anchor) {
                defaults.set(data, forKey: Keys.workBuddyAnchor)
            } else {
                defaults.removeObject(forKey: Keys.workBuddyAnchor)
            }
        }
    }

    @Published var customAgyCLIPath: String {
        didSet { defaults.set(customAgyCLIPath, forKey: Keys.agyCLIPath) }
    }

    @Published var launchAtLogin: Bool = false

    private let defaults: UserDefaults

    var orderedEnabledProviders: [ProviderID] {
        let active = providerOrder.filter { provider in
            if provider == .battery && !hasInternalBattery { return false }
            return enabledProviders.contains(provider)
        }
        return active.isEmpty ? [.antigravity, .codex] : active
    }

    func moveVisibleProvider(_ provider: ProviderID, toVisibleIndex targetIndex: Int) {
        let visible = orderedEnabledProviders
        guard let fromIdx = visible.firstIndex(of: provider),
              targetIndex >= 0, targetIndex < visible.count,
              fromIdx != targetIndex
        else { return }

        let targetProvider = visible[targetIndex]
        var full = providerOrder
        guard let fullFrom = full.firstIndex(of: provider),
              let fullTo = full.firstIndex(of: targetProvider)
        else { return }

        full.remove(at: fullFrom)
        full.insert(provider, at: fullTo)
        providerOrder = full
    }

    func setProvider(_ provider: ProviderID, enabled: Bool) {
        if provider == .battery && !hasInternalBattery { return }
        var next = enabledProviders
        if enabled {
            next.insert(provider)
        } else if next.count > 1 {
            // Keep at least 1 tool enabled
            next.remove(provider)
        }
        enabledProviders = next
    }

    private init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let detectedBattery = SystemBatteryProvider.hasInternalBattery()
        self.hasInternalBattery = detectedBattery
        self.dockEdge = DockEdge(rawValue: defaults.string(forKey: Keys.dockEdge) ?? "") ?? .topNotch
        let savedRatio = defaults.double(forKey: Keys.sideVerticalRatio)
        self.sideVerticalRatio = savedRatio > 0 ? min(0.84, max(0.14, savedRatio)) : 0.38
        if defaults.object(forKey: Keys.sideAutoHide) != nil {
            self.sideAutoHide = defaults.bool(forKey: Keys.sideAutoHide)
        } else {
            self.sideAutoHide = true
        }
        if defaults.object(forKey: Keys.hideInFullScreen) != nil {
            self.hideInFullScreen = defaults.bool(forKey: Keys.hideInFullScreen)
        } else {
            self.hideInFullScreen = true
        }
        self.collapsedStyle = CollapsedDisplayStyle(rawValue: defaults.string(forKey: Keys.collapsedStyle) ?? "") ?? .twoLine
        self.dualWindowDisplayMode = DualWindowDisplayMode(rawValue: defaults.string(forKey: Keys.dualWindowDisplayMode) ?? "") ?? .sideBySide
        self.multiScreenStrategy = MultiScreenStrategy(rawValue: defaults.string(forKey: Keys.multiScreenStrategy) ?? "") ?? .mainScreenOnly
        let savedInterval = defaults.integer(forKey: Keys.refreshIntervalSeconds)
        self.refreshIntervalSeconds = savedInterval > 0 ? savedInterval : 120
        self.customAgyCLIPath = defaults.string(forKey: Keys.agyCLIPath) ?? ""

        if let rawOrder = defaults.stringArray(forKey: Keys.providerOrder) {
            var parsedOrder = rawOrder.compactMap { ProviderID(rawValue: $0) }
            for p in ProviderID.allCases where !parsedOrder.contains(p) {
                parsedOrder.append(p)
            }
            self.providerOrder = parsedOrder
        } else {
            self.providerOrder = ProviderID.allCases
        }

        if let rawList = defaults.stringArray(forKey: Keys.enabledProviders) {
            var parsed = Set(rawList.compactMap { ProviderID(rawValue: $0) })
            if parsed.isEmpty {
                parsed = [.antigravity, .codex, .deepseek, .claude]
            }
            // One-time migration for existing laptop users: enable System Battery at the far right by default
            if !defaults.bool(forKey: Keys.didMigrateDefaultBattery) {
                defaults.set(true, forKey: Keys.didMigrateDefaultBattery)
                if detectedBattery {
                    parsed.insert(.battery)
                }
            }
            if !detectedBattery {
                parsed.remove(.battery)
            }
            self.enabledProviders = parsed
        } else {
            // Fresh install default: auto-detect tools actually installed on this Mac + System Battery on laptops.
            defaults.set(true, forKey: Keys.didMigrateDefaultBattery)
            let customPath = defaults.string(forKey: Keys.agyCLIPath) ?? ""
            self.enabledProviders = Self.detectInstalledProviders(
                hasInternalBattery: detectedBattery,
                customAgyCLIPath: customPath
            )
        }

        if let data = defaults.data(forKey: Keys.workBuddyAnchor),
           let decoded = try? JSONDecoder().decode(WorkBuddyAnchor.self, from: data) {
            self.workBuddyAnchor = decoded
        } else {
            self.workBuddyAnchor = nil
        }

        if #available(macOS 13.0, *) {
            self.launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }

    /// Pure local filesystem & Keychain detection for fresh-install defaults (zero network/subprocess overhead).
    static func detectInstalledProviders(
        hasInternalBattery: Bool,
        customAgyCLIPath: String = "",
        fileManager: FileManager = .default,
        homeDirectory: URL? = nil,
        hasDeepSeekKey: Bool? = nil
    ) -> Set<ProviderID> {
        let home = (homeDirectory ?? fileManager.homeDirectoryForCurrentUser).path
        var detected: Set<ProviderID> = []

        // Antigravity: agy CLI binary, Antigravity.app, or ~/.gemini/antigravity
        let hasAgy = AntigravityQuotaProvider.findAgyBinary(customPath: customAgyCLIPath) != nil
            || fileManager.fileExists(atPath: "/Applications/Antigravity.app")
            || fileManager.fileExists(atPath: "\(home)/Applications/Antigravity.app")
            || fileManager.fileExists(atPath: "\(home)/.gemini/antigravity")
        if hasAgy { detected.insert(.antigravity) }

        // Codex: ~/.codex directory, Codex.app, or codex CLI
        let hasCodex = fileManager.fileExists(atPath: "\(home)/.codex")
            || fileManager.fileExists(atPath: "/Applications/Codex.app")
            || fileManager.fileExists(atPath: "\(home)/Applications/Codex.app")
            || fileManager.isExecutableFile(atPath: "/opt/homebrew/bin/codex")
            || fileManager.isExecutableFile(atPath: "/usr/local/bin/codex")
            || fileManager.isExecutableFile(atPath: "\(home)/.local/bin/codex")
        if hasCodex { detected.insert(.codex) }

        // Claude Code / Claude App: ~/.claude, statusline bridge file, Claude.app, or claude CLI
        let hasClaude = fileManager.fileExists(atPath: "\(home)/.claude")
            || fileManager.fileExists(atPath: "\(home)/.notch-ai-quota/claude-rate-limits.json")
            || fileManager.fileExists(atPath: "/Applications/Claude.app")
            || fileManager.fileExists(atPath: "\(home)/Applications/Claude.app")
            || fileManager.isExecutableFile(atPath: "/opt/homebrew/bin/claude")
            || fileManager.isExecutableFile(atPath: "/usr/local/bin/claude")
            || fileManager.isExecutableFile(atPath: "\(home)/.local/bin/claude")
        if hasClaude { detected.insert(.claude) }

        // WorkBuddy: ~/.workbuddy/workbuddy.db or WorkBuddy.app
        let hasWorkBuddy = fileManager.fileExists(atPath: "\(home)/.workbuddy/workbuddy.db")
            || fileManager.fileExists(atPath: "/Applications/WorkBuddy.app")
            || fileManager.fileExists(atPath: "\(home)/Applications/WorkBuddy.app")
        if hasWorkBuddy { detected.insert(.workbuddy) }

        // DeepSeek: cloud API only -> auto-enable only when an API key is already saved in Keychain
        let dsKeyPresent = hasDeepSeekKey ?? {
            guard let key = KeychainHelper.load(account: DeepSeekQuotaProvider.keychainAccount) else { return false }
            return !key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        }()
        if dsKeyPresent { detected.insert(.deepseek) }

        // System Battery: auto-enable on laptops, auto-hide on desktop Macs
        if hasInternalBattery { detected.insert(.battery) }

        // Safety fallback so a desktop Mac with zero detected tools still shows at least 1 entry
        if detected.isEmpty { detected.insert(.antigravity) }
        return detected
    }

    func setLaunchAtLogin(_ enabled: Bool) {
        guard !AppUpdateManager.isLab else { return }
        if #available(macOS 13.0, *) {
            do {
                if enabled {
                    try SMAppService.mainApp.register()
                } else {
                    try SMAppService.mainApp.unregister()
                }
                self.launchAtLogin = SMAppService.mainApp.status == .enabled
            } catch {
                self.launchAtLogin = SMAppService.mainApp.status == .enabled
            }
        }
    }
}
