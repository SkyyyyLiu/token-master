import AppKit
import Combine
import Foundation

@MainActor
final class QuotaMonitor: ObservableObject {
    @Published var snapshots: [ProviderID: ToolQuotaSnapshot] = [
        .antigravity: .placeholder(for: .antigravity),
        .codex: .placeholder(for: .codex),
        .deepseek: .placeholder(for: .deepseek),
        .claude: .placeholder(for: .claude),
        .workbuddy: .placeholder(for: .workbuddy),
        .battery: .placeholder(for: .battery)
    ]

    @Published var isRefreshing: Bool = false
    @Published var lastRefreshDate: Date = Date()
    @Published var tickNow: Date = Date()
    @Published var activeRefillEvents: [ProviderID: QuotaRefillEvent] = [:]
    @Published var latestRefillEvent: QuotaRefillEvent? = nil

    private var hasCompletedInitialFetch = false
    private var lastResetTriggeredAt: [ProviderID: Date] = [:]

    private let settings: AppSettings
    private let isLab: Bool
    private let codexProvider = CodexQuotaProvider()
    private let antigravityProvider = AntigravityQuotaProvider()
    private let deepSeekProvider = DeepSeekQuotaProvider()
    private let claudeProvider = ClaudeQuotaProvider()
    private let workBuddyProvider = WorkBuddyQuotaProvider()
    private let batteryProvider = SystemBatteryProvider()
    private var batteryWatcher: SystemBatteryWatcher?

    private var pollTimer: Timer?
    private var criticalPollTimer: Timer?
    private var clockTimer: Timer?
    private var isCriticalRefreshing: Bool = false
    private var cancellables = Set<AnyCancellable>()

    /// Fast polling interval (seconds) when any visible token provider is in the critical 0% < remaining < 5% zone.
    static let criticalFastRefreshInterval: TimeInterval = 15

    init(settings: AppSettings, isLab: Bool = false) {
        self.settings = settings
        #if TOKEN_MASTER_UPDATE_LAB
        self.isLab = isLab
        if isLab {
            for (provider, value) in [(ProviderID.antigravity, 0.78), (.codex, 0.95), (.deepseek, 0.67), (.claude, 0.82), (.battery, 1.0)] {
                var snapshot = ToolQuotaSnapshot.placeholder(for: provider)
                snapshot.primaryRemainingFraction = value
                snapshot.primaryValueText = "\(Int(value * 100))%"
                snapshot.primaryTimeText = "演示"
                snapshot.secondarySummaryText = "隔离测试 · 演示数据"
                snapshots[provider] = snapshot
            }
            return
        }
        #else
        self.isLab = false
        #endif

        settings.$refreshIntervalSeconds
            .dropFirst()
            .sink { [weak self] _ in
                self?.restartPollingTimer()
            }
            .store(in: &cancellables)

        settings.$workBuddyAnchor
            .dropFirst()
            .sink { [weak self] _ in
                Task { await self?.refreshWorkBuddyOnly() }
            }
            .store(in: &cancellables)

        settings.$enabledProviders
            .dropFirst()
            .sink { [weak self] _ in
                self?.syncCriticalFastPollingTimer()
            }
            .store(in: &cancellables)

        start()
    }

    func snapshot(for id: ProviderID) -> ToolQuotaSnapshot {
        snapshots[id] ?? .placeholder(for: id)
    }

    var visibleProviders: [ProviderID] {
        settings.orderedEnabledProviders
    }

    var orderedSnapshots: [ToolQuotaSnapshot] {
        visibleProviders.map { snapshot(for: $0) }
    }

    var hasAnyLowQuota: Bool {
        orderedSnapshots.contains { snap in
            isLowQuota(snap)
        }
    }

    func isLowQuota(_ snap: ToolQuotaSnapshot) -> Bool {
        lowQuotaUrgency(snap) > 0
    }

    /// Returns 0 when healthy, or 0.05...1.0 when below the alert threshold
    /// (higher urgency = closer to 0 remaining -> faster breathing up to the max cap).
    func lowQuotaUrgency(_ snap: ToolQuotaSnapshot) -> Double {
        guard case .ok = snap.status else { return 0 }
        switch snap.provider {
        case .deepseek:
            guard let ds = snap.deepSeekBalance else { return 0 }
            if !ds.isAvailable || ds.totalBalance <= 0 { return 1.0 }
            guard ds.totalBalance < 10.0 else { return 0 }
            return max(0.05, min(1.0, (10.0 - ds.totalBalance) / 10.0))

        case .workbuddy:
            guard let rem = snap.workBuddyRemainingCredits, rem < 100.0 else { return 0 }
            if rem <= 0 { return 1.0 }
            return max(0.05, min(1.0, (100.0 - rem) / 100.0))

        case .antigravity, .codex, .claude:
            guard let f = snap.primaryRemainingFraction else { return 0 }
            let threshold = max(0.01, settings.lowQuotaThreshold)
            guard f < threshold else { return 0 }
            if f <= 0 { return 1.0 }
            return max(0.05, min(1.0, (threshold - f) / threshold))

        case .battery:
            guard let detail = snap.batteryDetail else { return 0 }
            // Only pulse red urgently when actively losing charge at <= 10% (plugging in stops the alarm immediately)
            let isDraining = (detail.powerState == .discharging) || detail.isSlowChargingDraining
            guard isDraining, detail.percentage <= 10 else { return 0 }
            if detail.percentage <= 1 { return 1.0 }
            return max(0.08, min(1.0, Double(11 - detail.percentage) / 10.0))
        }
    }

    var maxLowQuotaUrgency: Double {
        orderedSnapshots.map { lowQuotaUrgency($0) }.max() ?? 0
    }

    func start() {
        restartPollingTimer()

        clockTimer?.invalidate()
        clockTimer = Timer.scheduledTimer(withTimeInterval: 20, repeats: true) { [weak self] _ in
            Task { @MainActor in
                self?.tickNow = Date()
                self?.recomputeRelativeTimeTexts()
                self?.refreshBatteryOnly()
                self?.checkExpiredResetWindows()
            }
        }

        if settings.hasInternalBattery {
            batteryWatcher = SystemBatteryWatcher { [weak self] in
                Task { @MainActor in
                    self?.refreshBatteryOnly()
                }
            }
            refreshBatteryOnly()
        }

        Task {
            await refreshAll(forceLive: false)
        }
    }

    func restartPollingTimer() {
        pollTimer?.invalidate()
        let interval = TimeInterval(max(30, settings.refreshIntervalSeconds))
        pollTimer = Timer.scheduledTimer(withTimeInterval: interval, repeats: true) { [weak self] _ in
            Task { @MainActor in
                await self?.refreshAll(forceLive: false)
            }
        }
    }

    func refreshAll(forceLive: Bool = true) async {
        guard !isLab, !isRefreshing else { return }
        isRefreshing = true
        defer {
            isRefreshing = false
            lastRefreshDate = Date()
            tickNow = Date()
        }

        let customAgy = settings.customAgyCLIPath
        let anchor = settings.workBuddyAnchor

        async let agy = antigravityProvider.fetch(customCLIPath: customAgy)
        async let codex = codexProvider.fetch(forceLiveRPC: forceLive)
        async let ds = deepSeekProvider.fetch()
        async let claude = claudeProvider.fetch()
        async let wb = workBuddyProvider.fetch(anchor: anchor)

        let (agySnap, codexSnap, dsSnap, claudeSnap, wbSnap) = await (agy, codex, ds, claude, wb)
        applySnapshotWithResetDetection(agySnap)
        applySnapshotWithResetDetection(codexSnap)
        applySnapshotWithResetDetection(dsSnap)
        applySnapshotWithResetDetection(claudeSnap)
        applySnapshotWithResetDetection(wbSnap)
        if settings.hasInternalBattery {
            applyBatterySnapshot(batteryProvider.fetch())
        }
        hasCompletedInitialFetch = true
        syncCriticalFastPollingTimer()
    }

    /// True when a token-based AI provider is in the critical danger zone (`0% < remaining < 5%`),
    /// where fast 15s polling catches exhaustion to `0%` immediately instead of lingering at stale 1%–4%.
    /// Automatically turns off once confirmed at `0%` (blocked until reset) or once back at `>= 5%`.
    nonisolated static func needsCriticalFastRefresh(_ snap: ToolQuotaSnapshot) -> Bool {
        guard case .ok = snap.status else { return false }
        guard snap.provider == .antigravity || snap.provider == .codex || snap.provider == .claude else { return false }
        if snap.isCompactWeeklyExhausted { return false }
        if let f = snap.primaryRemainingFraction, f <= 0.005 { return false }
        if let f = snap.primaryRemainingFraction, f < 0.05 { return true }
        return snap.compactScopeBuckets.contains { b in
            !b.isDisabled && !b.isUnavailable && b.remainingFraction > 0.005 && b.remainingFraction < 0.05
        }
    }

    var criticalLowTokenProviders: [ProviderID] {
        visibleProviders.filter { id in
            guard let snap = snapshots[id] else { return false }
            return Self.needsCriticalFastRefresh(snap)
        }
    }

    private func syncCriticalFastPollingTimer() {
        guard !isLab else { return }
        let needsFast = !criticalLowTokenProviders.isEmpty
        if needsFast && criticalPollTimer == nil {
            criticalPollTimer = Timer.scheduledTimer(
                withTimeInterval: Self.criticalFastRefreshInterval,
                repeats: true
            ) { [weak self] _ in
                Task { @MainActor in
                    await self?.refreshCriticalProvidersOnly()
                }
            }
        } else if !needsFast && criticalPollTimer != nil {
            criticalPollTimer?.invalidate()
            criticalPollTimer = nil
        }
    }

    /// Fast-refreshes ONLY the visible token providers currently in `(0%, 5%)` without hammering healthy providers.
    private func refreshCriticalProvidersOnly() async {
        guard !isLab, !isRefreshing, !isCriticalRefreshing else { return }
        let targets = criticalLowTokenProviders
        guard !targets.isEmpty else {
            syncCriticalFastPollingTimer()
            return
        }
        isCriticalRefreshing = true
        defer {
            isCriticalRefreshing = false
            lastRefreshDate = Date()
            tickNow = Date()
            syncCriticalFastPollingTimer()
        }

        let customAgy = settings.customAgyCLIPath
        for id in targets {
            switch id {
            case .antigravity:
                let snap = await antigravityProvider.fetch(customCLIPath: customAgy)
                applySnapshotWithResetDetection(snap)
            case .codex:
                let snap = await codexProvider.fetch(forceLiveRPC: true)
                applySnapshotWithResetDetection(snap)
            case .claude:
                let snap = await claudeProvider.fetch()
                applySnapshotWithResetDetection(snap)
            default:
                break
            }
        }
    }

    /// Detect when a 5h or weekly window refills / resets and fire the ring refill celebration
    private func applySnapshotWithResetDetection(_ newSnap: ToolQuotaSnapshot) {
        let provider = newSnap.provider
        let oldSnap = snapshots[provider]

        // Preserve previous valid reading if a background poll experiences a transient error/timeout
        if case .error(let errMsg) = newSnap.status,
           let old = oldSnap,
           case .ok = old.status {
            var preserved = old
            preserved.sourceNote = "\(old.sourceNote)（上次刷新暂超时：\(errMsg)）"
            snapshots[provider] = preserved
            return
        }

        snapshots[provider] = newSnap

        guard hasCompletedInitialFetch,
              provider == .antigravity || provider == .codex || provider == .claude,
              let old = oldSnap,
              case .ok = old.status,
              case .ok = newSnap.status,
              let oldFrac = old.primaryRemainingFraction,
              let newFrac = newSnap.primaryRemainingFraction
        else { return }

        let now = Date()
        let fractionJumped = (newFrac - oldFrac) >= 0.12
        let windowRolledOver: Bool = {
            if let oldReset = old.primaryResetDate, oldReset <= now, newFrac > oldFrac + 0.03 {
                return true
            }
            if let oldReset = old.primaryResetDate, let newReset = newSnap.primaryResetDate,
               newReset.timeIntervalSince(oldReset) > 1800, newFrac > oldFrac + 0.03 {
                return true
            }
            return false
        }()

        // Also detect weekly bucket refill even if 5h didn't jump much
        let weeklyRefilled: Bool = {
            let oldWeekly = old.buckets.first(where: { $0.windowMinutes == 10080 })
            let newWeekly = newSnap.buckets.first(where: { $0.windowMinutes == 10080 })
            if let ow = oldWeekly, let nw = newWeekly, !ow.isUnavailable, !nw.isUnavailable, (nw.remainingFraction - ow.remainingFraction) >= 0.12 {
                return true
            }
            return false
        }()

        if fractionJumped || windowRolledOver || weeklyRefilled {
            let label = weeklyRefilled && !fractionJumped ? "周额已刷新" : "已重置"
            emitRefillEvent(QuotaRefillEvent(
                provider: provider,
                fromFraction: min(oldFrac, 0.85),
                toFraction: newFrac,
                message: label
            ))
        }
    }

    private func emitRefillEvent(_ event: QuotaRefillEvent) {
        activeRefillEvents[event.provider] = event
        latestRefillEvent = event
        NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .now)

        let eventId = event.id
        let provider = event.provider
        DispatchQueue.main.asyncAfter(deadline: .now() + 3.4) { [weak self] in
            guard let self = self else { return }
            if self.activeRefillEvents[provider]?.id == eventId {
                self.activeRefillEvents.removeValue(forKey: provider)
            }
        }
    }

    /// Preview button in Settings: demonstrates the refill animation on visible quota rings without mutating real data
    func previewRefillAnimation() {
        let targets = visibleProviders.filter { $0 == .antigravity || $0 == .codex || $0 == .claude }
        let list = targets.isEmpty ? visibleProviders : targets
        for (idx, provider) in list.enumerated() {
            let snap = snapshot(for: provider)
            let realTarget = snap.primaryRemainingFraction ?? 1.0
            let startFrom = max(0.18, min(0.35, realTarget * 0.35))
            DispatchQueue.main.asyncAfter(deadline: .now() + Double(idx) * 0.18) { [weak self] in
                self?.emitRefillEvent(QuotaRefillEvent(
                    provider: provider,
                    fromFraction: startFrom,
                    toFraction: realTarget,
                    message: "已重置"
                ))
            }
        }
    }

    /// Immediately trigger a fresh poll right when any tool's reset countdown crosses zero
    private func checkExpiredResetWindows() {
        let now = Date()
        for id in visibleProviders where id == .antigravity || id == .codex || id == .claude {
            guard let snap = snapshots[id], let reset = snap.primaryResetDate, reset <= now else { continue }
            if let lastTry = lastResetTriggeredAt[id], now.timeIntervalSince(lastTry) < 90 {
                continue
            }
            lastResetTriggeredAt[id] = now
            Task { await refreshAll(forceLive: true) }
            break
        }
    }

    func refreshBatteryOnly() {
        guard settings.hasInternalBattery else { return }
        applyBatterySnapshot(batteryProvider.fetch())
    }

    /// Updates battery snapshot and triggers the ring refill celebration when reaching 100% / Fully Charged on AC power
    private func applyBatterySnapshot(_ newSnap: ToolQuotaSnapshot) {
        let oldDetail = snapshots[.battery]?.batteryDetail
        snapshots[.battery] = newSnap

        guard let old = oldDetail, let curr = newSnap.batteryDetail else { return }
        let wasNotFull = (old.powerState != .chargedFull && old.percentage < 100)
        let nowFullOnAC = (curr.powerState == .chargedFull) || (curr.isPluggedIn && curr.percentage >= 100)
        if wasNotFull && nowFullOnAC {
            let startFrac = max(0.30, min(0.86, Double(old.percentage) / 100.0))
            emitRefillEvent(QuotaRefillEvent(
                provider: .battery,
                fromFraction: startFrac,
                toFraction: 1.0,
                message: "已充满"
            ))
        }
    }

    func refreshWorkBuddyOnly() async {
        guard !isLab else { return }
        let snap = await workBuddyProvider.fetch(anchor: settings.workBuddyAnchor)
        snapshots[.workbuddy] = snap
        tickNow = Date()
    }

    func refreshDeepSeekOnly() async {
        guard !isLab else { return }
        let snap = await deepSeekProvider.fetch()
        snapshots[.deepseek] = snap
        tickNow = Date()
    }

    func saveDeepSeekConfig(apiKey: String) {
        guard !isLab else { return }
        _ = KeychainHelper.save(apiKey, account: DeepSeekQuotaProvider.keychainAccount)
        Task { await refreshDeepSeekOnly() }
    }

    func clearDeepSeekKey() {
        guard !isLab else { return }
        KeychainHelper.delete(account: DeepSeekQuotaProvider.keychainAccount)
        Task { await refreshDeepSeekOnly() }
    }

    func saveWorkBuddyCalibration(remaining: Double, total: Double, expiresAt: Date?) {
        guard !isLab else { return }
        let currentCumulative = snapshots[.workbuddy]?.workBuddyCumulativeDBCredits
            ?? workBuddyProvider.currentCumulativeCredits()

        settings.workBuddyAnchor = WorkBuddyAnchor(
            remainingCredits: max(0, remaining),
            totalPlanCredits: max(1, total),
            expiresAt: expiresAt,
            baselineDBCumulativeCredits: currentCumulative,
            calibratedAt: Date()
        )
    }

    func openNativeApp(for provider: ProviderID) {
        let fm = FileManager.default
        for path in provider.appBundlePaths where fm.fileExists(atPath: path) {
            NSWorkspace.shared.openApplication(at: URL(fileURLWithPath: path), configuration: NSWorkspace.OpenConfiguration())
            return
        }
        if let url = provider.webDashboardURL {
            NSWorkspace.shared.open(url)
        }
    }

    func copyToClipboard(_ text: String) {
        let pb = NSPasteboard.general
        pb.clearContents()
        pb.setString(text, forType: .string)
    }

    private func recomputeRelativeTimeTexts() {
        let now = tickNow
        for id in ProviderID.allCases {
            guard var snap = snapshots[id], let reset = snap.primaryResetDate else { continue }
            if id == .workbuddy {
                let days = max(0, Int(ceil(reset.timeIntervalSince(now) / 86400.0)))
                snap.primaryTimeText = days > 0 ? "\(days)d" : "已到期"
            } else {
                snap.primaryTimeText = TimeFormatters.shortCountdown(to: reset, now: now)
            }
            snapshots[id] = snap
        }
    }
}
