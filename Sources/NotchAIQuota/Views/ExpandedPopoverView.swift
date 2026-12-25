import SwiftUI

struct ExpandedPopoverView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Namespace private var glassTabNamespace

    @ObservedObject var monitor: QuotaMonitor
    @ObservedObject var updates: AppUpdateManager
    @ObservedObject var settings: AppSettings

    @Binding var activeTab: PopoverTab
    @Binding var showSettings: Bool
    let revealToken: Int

    // Inline WorkBuddy calibration state
    @State private var showCalibrationEditor: Bool = false
    @State private var inputRemaining: String = ""
    @State private var inputTotal: String = ""
    @State private var hasExpiryDate: Bool = true
    @State private var inputExpiryDate: Date = Calendar.current.date(byAdding: .day, value: 30, to: Date()) ?? Date()

    // Inline DeepSeek API Key state
    @State private var showDeepSeekEditor: Bool = false
    @State private var inputDeepSeekKey: String = ""

    @State private var copiedCommandNotice: Bool = false

    let onClose: () -> Void
    let onSelectDockEdge: (DockEdge) -> Void

    private var preferredPanelWidth: CGFloat {
        if showSettings { return 328 }
        switch activeTab {
        case .detail:
            return 328
        case .overview:
            let count = monitor.visibleProviders.count
            if count <= 2 { return 296 }
            return 378
        }
    }

    var body: some View {
        VStack(spacing: 10) {
            headerBar

            if showSettings {
                SettingsPopoverView(
                    settings: settings,
                    updates: updates,
                    onCheckForUpdates: { onClose(); updates.checkForUpdates() },
                    onSelectDockEdge: onSelectDockEdge,
                    onBack: { withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) { showSettings = false } }
                )
            } else {
                switch activeTab {
                case .overview:
                    overviewGrid
                case .detail(let provider):
                    providerDetailView(for: provider)
                }
            }
        }
        .padding(11)
        .frame(width: preferredPanelWidth)
        .frostedGlass(cornerRadius: 20, material: .popover)
        .padding(5)
        .onChange(of: revealToken) { _, _ in
            showDeepSeekEditor = false
            showCalibrationEditor = false
        }
    }

    // MARK: - Apple Liquid Glass Segmented Switcher & Action Buttons
    private var headerBar: some View {
        HStack(spacing: 6) {
            // Liquid Glass translucent segmented track
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 2) {
                    glassTabButton(title: "总览", tab: .overview)
                    ForEach(monitor.visibleProviders) { p in
                        glassTabButton(title: p.shortName, tab: .detail(p))
                    }
                }
                .padding(2.5)
            }
            .background(LiquidGlassCapsuleBackground(isProminent: false))
            .clipShape(Capsule())

            Spacer(minLength: 2)

            // Liquid Glass circular refresh button
            Button {
                Task { await monitor.refreshAll(forceLive: true) }
            } label: {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(.primary.opacity(0.85))
                    .rotationEffect(.degrees(monitor.isRefreshing ? 360 : 0))
                    .animation(
                        monitor.isRefreshing ? .linear(duration: 0.85).repeatForever(autoreverses: false) : .default,
                        value: monitor.isRefreshing
                    )
                    .frame(width: 24, height: 24)
                    .background(LiquidGlassCapsuleBackground(isProminent: false))
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help("刷新（上次更新：\(TimeFormatters.relativeUpdated(monitor.lastRefreshDate, now: monitor.tickNow))）")

            if let version = updates.availableVersion {
                Button {
                    onClose()
                    updates.checkForUpdates()
                } label: {
                    HStack(spacing: 3) {
                        Image(systemName: "arrow.up.circle.fill").font(.system(size: 10, weight: .semibold))
                        Text("v" + version).font(.system(size: 9.5, weight: .semibold))
                    }
                    .foregroundStyle(Color(red: 0.09, green: 0.43, blue: 0.96))
                    .padding(.horizontal, 5)
                    .frame(height: 24)
                    .background(Color.blue.opacity(0.12), in: Capsule())
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
                .help("查看新版内容并安装更新")
                .accessibilityLabel("更新软件到 v" + version)
            }

            // Highlighted Apple-Blue Liquid Glass circular settings button (clearly visible interactive control)
            Button {
                withAnimation(.spring(response: 0.28, dampingFraction: 0.86)) {
                    showSettings.toggle()
                }
            } label: {
                let blueAccent = Color(red: 0.04, green: 0.52, blue: 1.00)
                Image(systemName: showSettings ? "xmark" : "gearshape.fill")
                    .font(.system(size: 11, weight: .semibold))
                    .foregroundStyle(showSettings ? Color.white : blueAccent)
                    .frame(width: 24, height: 24)
                    .background(
                        ZStack {
                            Circle()
                                .fill(
                                    showSettings
                                        ? AnyShapeStyle(
                                            LinearGradient(
                                                colors: [Color(red: 0.16, green: 0.60, blue: 1.00), blueAccent],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                        : AnyShapeStyle(
                                            LinearGradient(
                                                colors: colorScheme == .dark
                                                    ? [blueAccent.opacity(0.30), blueAccent.opacity(0.18)]
                                                    : [blueAccent.opacity(0.20), blueAccent.opacity(0.11)],
                                                startPoint: .top,
                                                endPoint: .bottom
                                            )
                                        )
                                )
                            Circle()
                                .strokeBorder(
                                    LinearGradient(
                                        colors: showSettings
                                            ? [Color.white.opacity(0.65), blueAccent.opacity(0.45)]
                                            : [Color.white.opacity(colorScheme == .dark ? 0.36 : 0.85), blueAccent.opacity(0.42)],
                                        startPoint: .top,
                                        endPoint: .bottom
                                    ),
                                    lineWidth: 0.9
                                )
                        }
                        .shadow(color: blueAccent.opacity(showSettings ? 0.35 : 0.16), radius: 4, y: 1)
                    )
            }
            .buttonStyle(.plain)
            .pointingHandCursor()
            .help(showSettings ? "返回" : "设置")
        }
    }

    private func glassTabButton(title: String, tab: PopoverTab) -> some View {
        let isSelected = !showSettings && activeTab == tab
        return Button {
            withAnimation(.spring(response: 0.30, dampingFraction: 0.82)) {
                showSettings = false
                activeTab = tab
            }
        } label: {
            Text(title)
                .font(.system(size: 10.5, weight: isSelected ? .semibold : .medium))
                .foregroundStyle(isSelected ? .primary : .secondary)
                .padding(.horizontal, 8)
                .padding(.vertical, 4)
                .background {
                    if isSelected {
                        LiquidGlassCapsuleBackground(isProminent: true)
                            .matchedGeometryEffect(id: "activeGlassTab", in: glassTabNamespace)
                    }
                }
                .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    // MARK: - Compact Overview Grid (2, 3, or 4-5 tools)
    private var overviewGrid: some View {
        let providers = monitor.visibleProviders
        let columns: [GridItem] = Array(
            repeating: GridItem(.flexible(), spacing: 8),
            count: providers.count <= 3 ? max(1, providers.count) : 3
        )

        return LazyVGrid(columns: columns, spacing: 8) {
            ForEach(Array(providers.enumerated()), id: \.element.id) { idx, provider in
                overviewCard(for: monitor.snapshot(for: provider), staggerIndex: idx)
            }
        }
    }

    private func overviewCard(for snap: ToolQuotaSnapshot, staggerIndex: Int) -> some View {
        let urgency = monitor.lowQuotaUrgency(snap)
        let low = urgency > 0

        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                activeTab = .detail(snap.provider)
                if snap.provider == .workbuddy, case .needsCalibration = snap.status {
                    prefillCalibrationFields()
                    showCalibrationEditor = true
                }
                if snap.provider == .deepseek, case .needsSetup = snap.status {
                    prefillDeepSeekFields()
                    showDeepSeekEditor = true
                }
            }
        } label: {
            VStack(spacing: 6) {
                ActivityRingView(
                    provider: snap.provider,
                    fraction: snap.primaryRemainingFraction,
                    isLowQuota: low,
                    lowQuotaUrgency: urgency,
                    diameter: 60,
                    lineWidth: 7.8,
                    showLogoInside: true,
                    animateFromZero: true,
                    revealToken: revealToken,
                    animationDelay: Double(staggerIndex) * 0.05,
                    refillEvent: monitor.activeRefillEvents[snap.provider],
                    batteryDetail: snap.batteryDetail
                )
                .padding(.top, 2)

                VStack(spacing: 2) {
                    Text(snap.provider.displayName)
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.primary)
                        .lineLimit(1)

                    Text(snap.primaryValueText)
                        .font(.system(size: 13.5, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(low ? Color.red : .primary)
                        .urgentBreathing(urgency)
                        .lineLimit(1)

                    if snap.provider == .battery {
                        HStack(spacing: 2.5) {
                            Image(systemName: snap.batteryDetail?.powerState == .charging ? "bolt.fill" : (snap.batteryDetail?.isPluggedIn == true ? "powerplug.fill" : "clock"))
                                .font(.system(size: 8.5, weight: .medium))
                            Text(snap.primaryTimeText.replacingOccurrences(of: "⚡", with: ""))
                                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                                .monospacedDigit()
                        }
                        .foregroundStyle(low ? Color.red : .secondary)
                    } else if let reset = snap.primaryResetDate, snap.provider != .workbuddy {
                        HStack(spacing: 2.5) {
                            Image(systemName: "clock")
                                .font(.system(size: 8.5, weight: .medium))
                            Text(TimeFormatters.shortCountdown(to: reset, now: monitor.tickNow))
                                .font(.system(size: 9.5, weight: .medium, design: .rounded))
                                .monospacedDigit()
                        }
                        .foregroundStyle(low ? Color.red : .secondary)
                    } else {
                        Text(snap.secondarySummaryText)
                            .font(.system(size: 9.5, weight: .medium))
                            .foregroundStyle(.secondary)
                            .lineLimit(1)
                    }
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 9)
            .padding(.horizontal, 6)
            .background(innerGlassTile(cornerRadius: 14, isLow: low))
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
    }

    // MARK: - Compact Single Provider Detail View (328pt wide)
    private func providerDetailView(for provider: ProviderID) -> some View {
        let snap = monitor.snapshot(for: provider)
        let urgency = monitor.lowQuotaUrgency(snap)
        let low = urgency > 0
        // Fully exhausted (0%) quota windows are shown in monochrome in the detail card
        let exhausted: Bool = {
            guard case .ok = snap.status, provider != .deepseek, provider != .workbuddy, provider != .battery,
                  let f = snap.primaryRemainingFraction else { return false }
            return f <= 0.005
        }()

        return VStack(alignment: .leading, spacing: 9) {
            // Compact Hero Header Row (Ring + Core Numbers + Quick Glass Action Buttons)
            HStack(spacing: 11) {
                ActivityRingView(
                    provider: provider,
                    fraction: snap.primaryRemainingFraction,
                    isLowQuota: low && !exhausted,
                    lowQuotaUrgency: exhausted ? 0 : urgency,
                    diameter: 56,
                    lineWidth: 7.4,
                    showLogoInside: true,
                    animateFromZero: true,
                    revealToken: revealToken,
                    animationDelay: 0,
                    refillEvent: monitor.activeRefillEvents[provider],
                    batteryDetail: snap.batteryDetail
                )
                .grayscale(exhausted ? 1.0 : 0.0)
                .opacity(exhausted ? 0.8 : 1.0)

                VStack(alignment: .leading, spacing: 2.5) {
                    HStack(spacing: 5) {
                        Text(provider.displayName)
                            .font(.system(size: 14, weight: .bold))
                        if let badge = snap.planBadge {
                            let badgeAccent = ProviderThemePalette.accentColor(for: provider, isLowQuota: low, batteryDetail: snap.batteryDetail, colorScheme: colorScheme)
                            Text(badge)
                                .font(.system(size: 9.5, weight: .semibold))
                                .padding(.horizontal, 5.5)
                                .padding(.vertical, 1.5)
                                .background(
                                    Capsule().fill(badgeAccent.opacity(0.16))
                                )
                                .foregroundStyle(badgeAccent)
                        }
                    }

                    HStack(alignment: .firstTextBaseline, spacing: 5) {
                        Text(snap.primaryValueText)
                            .font(.system(size: 20, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(exhausted ? Color.secondary : (low ? Color.red : .primary))
                            .urgentBreathing(exhausted ? 0 : urgency)

                        if let unit = snap.primaryUnitText, case .ok = snap.status {
                            Text(unit)
                                .font(.system(size: 10.5, weight: .medium))
                                .foregroundStyle(.secondary)
                        }

                        if provider == .battery, snap.primaryTimeText != "--" {
                            Text("· \(snap.primaryTimeText)")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(low ? Color.red : .secondary)
                        } else if provider != .workbuddy, let reset = snap.primaryResetDate {
                            Text("· \(TimeFormatters.shortCountdown(to: reset, now: monitor.tickNow))")
                                .font(.system(size: 11, weight: .medium, design: .rounded))
                                .monospacedDigit()
                                .foregroundStyle(low ? Color.red : .secondary)
                        }
                    }

                    Text(snap.secondarySummaryText)
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }

                Spacer(minLength: 2)

                // Compact right-aligned glass action icon buttons
                VStack(spacing: 5) {
                    Button {
                        monitor.openNativeApp(for: provider)
                    } label: {
                        Image(systemName: "arrow.up.forward.app")
                            .font(.system(size: 11, weight: .semibold))
                            .frame(width: 26, height: 24)
                            .background(LiquidGlassCapsuleBackground(isProminent: false))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help(provider == .battery ? "打开系统电池设置" : "打开 \(provider.displayName)")

                    if provider == .deepseek {
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                if !showDeepSeekEditor { prefillDeepSeekFields() }
                                showDeepSeekEditor.toggle()
                            }
                        } label: {
                            Image(systemName: showDeepSeekEditor ? "xmark" : "key.fill")
                                .font(.system(size: 10.5, weight: .semibold))
                                .frame(width: 26, height: 24)
                                .background(LiquidGlassCapsuleBackground(isProminent: showDeepSeekEditor))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("配置 DeepSeek API Key")
                    } else if provider == .workbuddy {
                        Button {
                            withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                                if !showCalibrationEditor { prefillCalibrationFields() }
                                showCalibrationEditor.toggle()
                            }
                        } label: {
                            Image(systemName: showCalibrationEditor ? "xmark" : "slider.horizontal.3")
                                .font(.system(size: 10.5, weight: .semibold))
                                .frame(width: 26, height: 24)
                                .background(LiquidGlassCapsuleBackground(isProminent: showCalibrationEditor))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .help("校准积分锚点")
                    }
                }
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 9)
            .background(innerGlassTile(cornerRadius: 14, isLow: low && !exhausted))

            // Compact Detail Body
            switch snap.status {
            case .needsSetup(let title, let hint, let cmd):
                if provider == .deepseek {
                    deepSeekConfigCard(hint: hint)
                } else {
                    setupGuidanceCard(title: title, hint: hint, command: cmd)
                }

            case .error(let message):
                VStack(alignment: .leading, spacing: 5) {
                    Label("读取失败", systemImage: "exclamationmark.triangle.fill")
                        .font(.system(size: 11.5, weight: .semibold))
                        .foregroundStyle(.orange)
                    Text(message)
                        .font(.system(size: 10.5))
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(innerGlassTile(cornerRadius: 13, isLow: false))

            case .needsCalibration(let hint):
                workBuddyCalibrationSection(promptHint: hint)

            case .ok:
                if provider == .battery {
                    batteryDetailBody(snap: snap)
                } else if provider == .deepseek {
                    if showDeepSeekEditor {
                        deepSeekConfigCard(hint: "API Key 加密保存于 macOS 系统钥匙串中。")
                    } else {
                        deepSeekDetailBody(snap: snap)
                    }
                } else if provider == .workbuddy {
                    workBuddyDetailBody(snap: snap)
                } else {
                    bucketsListCard(buckets: snap.buckets, provider: provider)
                }
            }
        }
    }

    // MARK: - System Battery Hardware Detail (Live Watts, Health, Cycle Count, Temp, Adapter)
    private func batteryDetailBody(snap: ToolQuotaSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let b = snap.batteryDetail {
                HStack(spacing: 7) {
                    miniStatTile(
                        title: b.powerState == .charging ? "实时充电功率" : "实时功率",
                        value: b.formattedWatts
                    )
                    miniStatTile(
                        title: "最大容量",
                        value: b.healthPercent != nil ? "\(b.healthPercent!)%" : "--"
                    )
                    miniStatTile(
                        title: "循环次数",
                        value: b.cycleCount != nil ? "\(b.cycleCount!) 次" : "--"
                    )
                }

                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        Label(batteryPowerSourceTitle(b), systemImage: batteryPowerSourceIcon(b))
                            .font(.system(size: 11, weight: .semibold))
                            .foregroundStyle(ProviderThemePalette.accentColor(for: .battery, isLowQuota: monitor.isLowQuota(snap), batteryDetail: b, colorScheme: colorScheme))
                        Spacer()
                        if let adapterW = b.adapterWatts, b.isPluggedIn {
                            Text("\(adapterW)W 电源适配器")
                                .font(.system(size: 10, weight: .medium, design: .rounded))
                                .foregroundStyle(.secondary)
                        } else if let volts = b.voltageVolts {
                            Text(String(format: "%.2fV", volts))
                                .font(.system(size: 10, weight: .medium, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                    }

                    HStack(spacing: 10) {
                        if let temp = b.temperatureCelsius {
                            Label(String(format: "电池温度 %.1f°C", temp), systemImage: "thermometer.medium")
                                .font(.system(size: 10))
                                .foregroundStyle(.secondary)
                        }
                        if b.isLowPowerMode {
                            Label("低电量模式已开启", systemImage: "leaf.fill")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(Color(red: 1.00, green: 0.68, blue: 0.08))
                        }
                        if b.isSlowChargingDraining {
                            Label("负载高于输入功率，电量缓慢下降", systemImage: "exclamationmark.triangle.fill")
                                .font(.system(size: 10, weight: .medium))
                                .foregroundStyle(.orange)
                        }
                    }

                    if b.temperatureCelsius == nil && !b.isLowPowerMode && !b.isSlowChargingDraining {
                        Text(batteryFootnote(b))
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                }
                .padding(10)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(innerGlassTile(cornerRadius: 13, isLow: false))
            }
        }
    }

    private func batteryPowerSourceTitle(_ b: SystemBatteryDetail) -> String {
        switch b.powerState {
        case .charging:
            return b.isSlowChargingDraining ? "电源已接入（慢充）" : "正在通过电源充电"
        case .chargedFull:
            return "已充满 · 电源适配器供电"
        case .acPaused:
            return "电源适配器直供 · 已暂停充电"
        case .discharging:
            return "内置电池供电"
        }
    }

    private func batteryPowerSourceIcon(_ b: SystemBatteryDetail) -> String {
        switch b.powerState {
        case .charging: return "bolt.fill"
        case .chargedFull, .acPaused: return "powerplug.fill"
        case .discharging: return "battery.75percent"
        }
    }

    private func batteryFootnote(_ b: SystemBatteryDetail) -> String {
        switch b.powerState {
        case .charging:
            return "插拔电源时实时响应，无需轮询等待。"
        case .acPaused:
            return "macOS 优化电池充电或限充保护已生效，不会过充电池。"
        case .chargedFull:
            return "当前直接由电源供电，电池处于满电保护状态。"
        case .discharging:
            return "基于 macOS IOKit 实时功耗采样动态估算剩余待机时长。"
        }
    }

    // MARK: - Buckets List (Antigravity / Codex / Claude)
    @ViewBuilder
    private func bucketsListCard(buckets: [QuotaBucket], provider: ProviderID) -> some View {
        let grouped = Self.groupedBuckets(buckets)
        if grouped.count > 1 {
            VStack(spacing: 7) {
                ForEach(Array(grouped.enumerated()), id: \.element.title) { gIdx, section in
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 5) {
                            Text(section.title)
                                .font(.system(size: 10.5, weight: .bold))
                                .foregroundStyle(.primary.opacity(0.85))
                            Spacer()
                            if section.buckets.allSatisfy({ $0.isDisabled || $0.isUnavailable || $0.remainingFraction <= 0.005 }) {
                                Text("已耗尽")
                                    .font(.system(size: 9.5, weight: .semibold))
                                    .foregroundStyle(.secondary)
                            }
                        }
                        ForEach(Array(section.buckets.enumerated()), id: \.element.id) { bIdx, bucket in
                            bucketRow(
                                bucket: bucket,
                                displayLabel: Self.stripGroupPrefix(bucket.label, groupName: section.title),
                                provider: provider,
                                animationIndex: gIdx * 2 + bIdx
                            )
                        }
                    }
                    .padding(10)
                    .background(innerGlassTile(cornerRadius: 14, isLow: false))
                }
            }
        } else {
            VStack(spacing: 8) {
                ForEach(Array(buckets.enumerated()), id: \.element.id) { idx, bucket in
                    bucketRow(bucket: bucket, displayLabel: bucket.label, provider: provider, animationIndex: idx)
                }
            }
            .padding(10)
            .background(innerGlassTile(cornerRadius: 14, isLow: false))
        }
    }

    private func bucketRow(bucket: QuotaBucket, displayLabel: String, provider: ProviderID, animationIndex: Int) -> some View {
        let bucketDead = bucket.isDisabled || bucket.isUnavailable || bucket.remainingFraction <= 0.005
        let bucketLow = bucket.remainingFraction <= settings.lowQuotaThreshold && !bucketDead
        return VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline) {
                Text(displayLabel)
                    .font(.system(size: 11.5, weight: .semibold))
                Spacer()
                Text(bucket.isUnavailable ? "--" : (provider == .codex && bucket.remainingFraction > 0 && bucket.remainingFraction < 0.01 ? "<1%" : "\(bucket.remainingPercent)%"))
                    .font(.system(size: 12, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(bucketDead ? Color.secondary : (bucketLow ? Color.red : .primary))
                if let reset = bucket.resetDate {
                    Text("· \(TimeFormatters.shortCountdown(to: reset, now: monitor.tickNow))")
                        .font(.system(size: 10.5, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(bucketDead ? Color.secondary.opacity(0.8) : (bucketLow ? Color.red : .secondary))
                }
            }

            if bucket.isUnavailable {
                Capsule().fill(Color.primary.opacity(0.08)).frame(height: 5)
            } else {
                QuotaProgressBarView(
                    provider: provider,
                    fraction: bucket.remainingFraction,
                    isLowQuota: bucketLow,
                    revealToken: revealToken,
                    animationDelay: Double(animationIndex) * 0.055
                )
                .grayscale(bucketDead ? 1.0 : 0.0)
                .opacity(bucketDead ? 0.55 : 1.0)
            }

            if let sub = bucket.subtitle {
                Text(sub)
                    .font(.system(size: 9.5))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
    }

    private static func groupedBuckets(_ buckets: [QuotaBucket]) -> [(title: String, buckets: [QuotaBucket])] {
        var order: [String] = []
        var map: [String: [QuotaBucket]] = [:]
        for bucket in buckets {
            guard let group = bucket.groupName, !group.isEmpty else { continue }
            if map[group] == nil { order.append(group) }
            map[group, default: []].append(bucket)
        }
        return order.compactMap { title in
            map[title].map { (title: title, buckets: $0) }
        }
    }

    private static func stripGroupPrefix(_ label: String, groupName: String) -> String {
        let prefix = "\(groupName) · "
        if label.hasPrefix(prefix) {
            return String(label.dropFirst(prefix.count))
        }
        return label
    }

    // MARK: - DeepSeek API Balance Detail & 24h Local Diff Spend Stats
    private func deepSeekDetailBody(snap: ToolQuotaSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if let ds = snap.deepSeekBalance {
                HStack(spacing: 7) {
                    miniStatTile(title: "总可用余额", value: ds.formatted(ds.totalBalance))
                    miniStatTile(title: "充值余额", value: ds.formatted(ds.toppedUpBalance))
                    miniStatTile(title: "赠送余额", value: ds.formatted(ds.grantedBalance))
                }

                if let spend = snap.deepSeekSpend {
                    VStack(alignment: .leading, spacing: 7) {
                        HStack(spacing: 12) {
                            VStack(alignment: .leading, spacing: 1.5) {
                                Text("过去 24h 消耗")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                                Text(ds.formatted(spend.last24hSpend))
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                            }

                            VStack(alignment: .leading, spacing: 1.5) {
                                Text("今日消耗")
                                    .font(.system(size: 9.5))
                                    .foregroundStyle(.secondary)
                                Text(ds.formatted(spend.todaySpend))
                                    .font(.system(size: 13, weight: .bold, design: .rounded))
                                    .monospacedDigit()
                            }

                            Spacer()
                        }

                        // Compact 24-hour mini bar sparkline
                        DeepSeekHourlySparkline(buckets: spend.hourlyBuckets24h)

                        if !spend.recentEvents.isEmpty {
                            Divider().opacity(0.25)
                            VStack(spacing: 4) {
                                ForEach(spend.recentEvents.prefix(3)) { ev in
                                    HStack {
                                        Text(shortEventTime(ev.timestamp))
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                        Text(ev.isTopUp ? "余额入账" : "API 消耗")
                                            .font(.system(size: 10.5))
                                            .foregroundStyle(.primary.opacity(0.85))
                                        Spacer()
                                        Text("\(ev.isTopUp ? "+" : "-")\(ds.formatted(ev.amount))")
                                            .font(.system(size: 10.5, weight: .semibold, design: .rounded))
                                            .monospacedDigit()
                                            .foregroundStyle(
                                                ev.isTopUp
                                                    ? Color.green
                                                    : ProviderThemePalette.accentColor(for: .deepseek, isLowQuota: false)
                                            )
                                    }
                                }
                            }
                        } else {
                            Text("暂无近期消耗记录")
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary.opacity(0.85))
                        }
                    }
                    .padding(10)
                    .background(innerGlassTile(cornerRadius: 13, isLow: false))
                }
            }
        }
    }

    private func shortEventTime(_ date: Date) -> String {
        let fmt = DateFormatter()
        fmt.locale = Locale(identifier: "zh_CN")
        fmt.dateFormat = Calendar.current.isDateInToday(date) ? "HH:mm" : "MM/dd HH:mm"
        return fmt.string(from: date)
    }

    private func deepSeekConfigCard(hint: String) -> some View {
        let hasSavedKey = (DeepSeekQuotaProvider.resolveAPIKey() != nil)

        return VStack(alignment: .leading, spacing: 8) {
            if hasSavedKey {
                HStack(spacing: 5) {
                    Image(systemName: "lock.shield.fill")
                        .font(.system(size: 11))
                        .foregroundStyle(.green)
                    Text("API Key 已加密存于系统钥匙串（不可查看/拷贝）")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)
                }
            } else {
                Text(hint)
                    .font(.system(size: 10.5))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }

            VStack(alignment: .leading, spacing: 3) {
                Text(hasSavedKey ? "更换 DeepSeek API Key" : "DeepSeek API Key")
                    .font(.system(size: 10, weight: .medium))
                    .foregroundStyle(.secondary)
                SecureField(hasSavedKey ? "输入新 Key 以覆盖（不显示原 Key）" : "粘贴 sk-...（仅写入，不可查看）", text: $inputDeepSeekKey)
                    .textFieldStyle(.roundedBorder)
                    .font(.system(size: 11.5, design: .monospaced))
            }

            HStack(spacing: 8) {
                if hasSavedKey {
                    Button("清除 Key") {
                        monitor.clearDeepSeekKey()
                        inputDeepSeekKey = ""
                        showDeepSeekEditor = false
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .font(.system(size: 10.5, weight: .medium))
                    .foregroundStyle(.red)
                }

                Spacer()

                Button("保存并查询") {
                    let keyToSave = inputDeepSeekKey.trimmingCharacters(in: .whitespacesAndNewlines)
                    inputDeepSeekKey = "" // Immediately wipe plaintext input state from UI memory
                    if !keyToSave.isEmpty {
                        monitor.saveDeepSeekConfig(apiKey: keyToSave)
                    }
                    withAnimation(.spring(response: 0.25, dampingFraction: 0.85)) {
                        showDeepSeekEditor = false
                    }
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
                .pointingHandCursor(!inputDeepSeekKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                .disabled(inputDeepSeekKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(10)
        .background(innerGlassTile(cornerRadius: 13, isLow: false))
    }

    // MARK: - Setup Guidance Card (Antigravity / Claude)
    private func setupGuidanceCard(title: String, hint: String, command: String?) -> some View {
        VStack(alignment: .leading, spacing: 7) {
            Label(title, systemImage: "terminal")
                .font(.system(size: 11.5, weight: .semibold))
            Text(hint)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)

            if let cmd = command {
                HStack(spacing: 6) {
                    Text(cmd)
                        .font(.system(size: 9.5, design: .monospaced))
                        .lineLimit(3)
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)

                    Button {
                        monitor.copyToClipboard(cmd)
                        copiedCommandNotice = true
                        DispatchQueue.main.asyncAfter(deadline: .now() + 2) {
                            copiedCommandNotice = false
                        }
                    } label: {
                        Text(copiedCommandNotice ? "已复制" : "复制")
                            .font(.system(size: 10.5, weight: .semibold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(LiquidGlassCapsuleBackground(isProminent: true))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                }
                .padding(7)
                .background(RoundedRectangle(cornerRadius: 10, style: .continuous).fill(Color.primary.opacity(0.05)))
            }
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(innerGlassTile(cornerRadius: 13, isLow: false))
    }

    // MARK: - WorkBuddy Detail & Inline Calibration
    private func workBuddyDetailBody(snap: ToolQuotaSnapshot) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            if showCalibrationEditor {
                calibrationForm
            } else {
                HStack(spacing: 7) {
                    miniStatTile(title: "今日消耗", value: "\(TimeFormatters.formatCredits(snap.workBuddyTodayCredits ?? 0))")
                    miniStatTile(title: "有效期", value: snap.primaryResetDate != nil ? TimeFormatters.shortDate(snap.primaryResetDate) : "--")
                    if let anchor = settings.workBuddyAnchor {
                        miniStatTile(title: "套餐总额", value: TimeFormatters.formatCredits(anchor.totalPlanCredits))
                    }
                }

                if !snap.workBuddyRecentSessions.isEmpty {
                    VStack(alignment: .leading, spacing: 5) {
                        Text("近期消耗")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundStyle(.secondary)
                        ForEach(snap.workBuddyRecentSessions.prefix(3)) { item in
                            HStack {
                                Text(item.title)
                                    .font(.system(size: 11))
                                    .lineLimit(1)
                                Spacer()
                                Text("-\(String(format: "%.1f", item.credits))")
                                    .font(.system(size: 11, weight: .semibold, design: .rounded))
                                    .monospacedDigit()
                                    .foregroundStyle(ProviderThemePalette.accentColor(for: .workbuddy, isLowQuota: false))
                            }
                        }
                    }
                    .padding(10)
                    .background(innerGlassTile(cornerRadius: 13, isLow: false))
                }
            }
        }
    }

    private func workBuddyCalibrationSection(promptHint: String) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            Text(promptHint)
                .font(.system(size: 10.5))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            calibrationForm
        }
    }

    private var calibrationForm: some View {
        VStack(alignment: .leading, spacing: 7) {
            HStack(spacing: 7) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("当前剩余积分").font(.system(size: 10)).foregroundStyle(.secondary)
                    TextField("1371", text: $inputRemaining)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11.5, design: .rounded))
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("套餐总积分").font(.system(size: 10)).foregroundStyle(.secondary)
                    TextField("2566", text: $inputTotal)
                        .textFieldStyle(.roundedBorder)
                        .font(.system(size: 11.5, design: .rounded))
                }
            }

            HStack {
                Toggle("到期日", isOn: $hasExpiryDate)
                    .toggleStyle(.checkbox)
                    .font(.system(size: 11))
                if hasExpiryDate {
                    DatePicker("", selection: $inputExpiryDate, displayedComponents: .date)
                        .labelsHidden()
                        .datePickerStyle(.compact)
                }
                Spacer()
                Button("保存") {
                    let rem = Double(inputRemaining.trimmingCharacters(in: .whitespaces)) ?? 0
                    let tot = max(rem, Double(inputTotal.trimmingCharacters(in: .whitespaces)) ?? max(rem, 1000))
                    monitor.saveWorkBuddyCalibration(
                        remaining: rem,
                        total: tot,
                        expiresAt: hasExpiryDate ? inputExpiryDate : nil
                    )
                    showCalibrationEditor = false
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
        }
        .padding(10)
        .background(innerGlassTile(cornerRadius: 13, isLow: false))
    }

    private func miniStatTile(title: String, value: String) -> some View {
        VStack(alignment: .leading, spacing: 2) {
            Text(title)
                .font(.system(size: 9.5))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(.horizontal, 8)
        .padding(.vertical, 7)
        .background(innerGlassTile(cornerRadius: 11, isLow: false))
    }

    private func prefillCalibrationFields() {
        if let anchor = settings.workBuddyAnchor {
            let currentCum = monitor.snapshot(for: .workbuddy).workBuddyCumulativeDBCredits ?? anchor.baselineDBCumulativeCredits
            let rem = max(0, anchor.remainingCredits - max(0, currentCum - anchor.baselineDBCumulativeCredits))
            inputRemaining = String(format: "%.0f", rem)
            inputTotal = String(format: "%.0f", anchor.totalPlanCredits)
            if let exp = anchor.expiresAt {
                hasExpiryDate = true
                inputExpiryDate = exp
            } else {
                hasExpiryDate = false
            }
        } else {
            inputRemaining = "1371"
            inputTotal = "2566"
            hasExpiryDate = true
            inputExpiryDate = Calendar.current.date(byAdding: .day, value: 16, to: Date()) ?? Date()
        }
    }

    private func prefillDeepSeekFields() {
        // Never prefill or display an existing API key for privacy
        inputDeepSeekKey = ""
    }

    private func innerGlassTile(cornerRadius: CGFloat, isLow: Bool) -> some View {
        let shape = RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
        return shape
            .fill(
                isLow
                    ? Color.red.opacity(colorScheme == .dark ? 0.14 : 0.09)
                    : (colorScheme == .dark ? Color.white.opacity(0.065) : Color.white.opacity(0.50))
            )
            .overlay(
                shape.strokeBorder(
                    isLow
                        ? Color.red.opacity(0.55)
                        : (colorScheme == .dark ? Color.white.opacity(0.11) : Color.white.opacity(0.78)),
                    lineWidth: isLow ? 1.1 : 0.75
                )
            )
    }
}

/// Progress bar that sweeps smoothly from 0 -> target fraction whenever the detail view appears or revealToken increments
private struct QuotaProgressBarView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var displayedFraction: Double = 0

    let provider: ProviderID
    let fraction: Double
    let isLowQuota: Bool
    let revealToken: Int
    var animationDelay: Double = 0

    private var targetFraction: Double {
        max(0.02, min(1.0, fraction))
    }

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.08))
                Capsule()
                    .fill(ProviderThemePalette.linearBarGradient(for: provider, isLowQuota: isLowQuota))
                    .frame(width: displayedFraction <= 0.002 ? 0 : max(6, geo.size.width * CGFloat(displayedFraction)))
            }
        }
        .frame(height: 6.5)
        .task(id: "\(revealToken)-\(provider.rawValue)-\(animationDelay)") {
            var instant = Transaction()
            instant.disablesAnimations = true
            withTransaction(instant) {
                displayedFraction = 0
            }
            let delayNs = UInt64((0.03 + animationDelay) * 1_000_000_000)
            try? await Task.sleep(nanoseconds: delayNs)
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.58)) {
                displayedFraction = targetFraction
            }
        }
        .onChange(of: fraction) { _, _ in
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.38)) {
                displayedFraction = targetFraction
            }
        }
    }
}

/// 24-hour mini spend sparkline for DeepSeek balance diffs
private struct DeepSeekHourlySparkline: View {
    @Environment(\.colorScheme) private var colorScheme
    let buckets: [Double]

    var body: some View {
        let maxVal = max(buckets.max() ?? 0, 0.01)
        HStack(alignment: .bottom, spacing: 3) {
            ForEach(0..<buckets.count, id: \.self) { idx in
                let val = buckets[idx]
                let ratio = val > 0 ? max(0.18, val / maxVal) : 0
                Capsule()
                    .fill(
                        val > 0
                            ? AnyShapeStyle(
                                LinearGradient(
                                    colors: [
                                        Color(red: 0.20, green: 0.84, blue: 0.98),
                                        Color(red: 0.18, green: 0.38, blue: 0.94)
                                    ],
                                    startPoint: .top,
                                    endPoint: .bottom
                                )
                            )
                            : AnyShapeStyle(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.09))
                    )
                    .frame(maxWidth: .infinity)
                    .frame(height: val > 0 ? max(5, 22 * CGFloat(ratio)) : 3)
            }
        }
        .frame(height: 22, alignment: .bottom)
    }
}
