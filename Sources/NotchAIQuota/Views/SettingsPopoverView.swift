import AppKit
import SwiftUI

struct SettingsPopoverView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var settings: AppSettings
    @ObservedObject var updates: AppUpdateManager
    let onCheckForUpdates: () -> Void

    let onSelectDockEdge: (DockEdge) -> Void
    let onBack: () -> Void

    // Only selected option labels in this settings page gain a deliberate blue accent.
    // Use a light blue on dark glass, a deeper blue on light glass; retain weight and existing background.
    private var selectedOptionColor: Color {
        colorScheme == .dark
            ? Color(red: 0.73, green: 0.88, blue: 1.0)
            : Color(red: 0.04, green: 0.30, blue: 0.73)
    }

    private let providerColumns = [
        GridItem(.flexible(), spacing: 6),
        GridItem(.flexible(), spacing: 6)
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 9) {
            settingSection(title: "显示的项目（首次安装自动检测本机已装工具）") {
                LazyVGrid(columns: providerColumns, alignment: .leading, spacing: 6) {
                    ForEach(ProviderID.allCases) { provider in
                        let isUnavailableBattery = (provider == .battery && !settings.hasInternalBattery)
                        Toggle(isUnavailableBattery ? "系统电量（无电池）" : provider.displayName, isOn: Binding(
                            get: { !isUnavailableBattery && settings.enabledProviders.contains(provider) },
                            set: { settings.setProvider(provider, enabled: $0) }
                        ))
                        .toggleStyle(.checkbox)
                        .font(.system(size: 11))
                        .disabled(isUnavailableBattery)
                        .opacity(isUnavailableBattery ? 0.45 : 1.0)
                        .pointingHandCursor(!isUnavailableBattery)
                    }
                }
            }

            settingSection(title: "停靠位置（也可直接按住胶囊拖拽）") {
                HStack(spacing: 4) {
                    ForEach(DockEdge.allCases) { edge in
                        let selected = settings.dockEdge == edge
                        Button {
                            settings.dockEdge = edge
                            onSelectDockEdge(edge)
                        } label: {
                            Text(edge.label)
                                .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? selectedOptionColor : .secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4.5)
                                .background(LiquidGlassCapsuleBackground(isProminent: selected))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }

            Toggle("侧边平时收缩为弧形磨砂耳翼（悬停滑出）", isOn: $settings.sideAutoHide)
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.system(size: 11))
                .pointingHandCursor()

            Toggle("全屏看视频 / PPT 演示时自动隐身", isOn: $settings.hideInFullScreen)
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.system(size: 11))
                .pointingHandCursor()

            HStack(spacing: 8) {
                settingSection(title: "顶部胶囊样式") {
                    Picker("", selection: $settings.collapsedStyle) {
                        ForEach(CollapsedDisplayStyle.allCases) { style in
                            Text(style.label).tag(style)
                        }
                    }
                    .pickerStyle(.menu)
                    .labelsHidden()
                    .controlSize(.small)
                }

                settingSection(title: "多屏显示") {
                    HStack(spacing: 4) {
                        ForEach(MultiScreenStrategy.allCases) { s in
                            let selected = settings.multiScreenStrategy == s
                            Button {
                                settings.multiScreenStrategy = s
                            } label: {
                                Text(s.label)
                                    .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                    .foregroundStyle(selected ? selectedOptionColor : .secondary)
                                    .frame(maxWidth: .infinity)
                                    .padding(.vertical, 4.5)
                                    .background(LiquidGlassCapsuleBackground(isProminent: selected))
                            }
                            .buttonStyle(.plain)
                            .pointingHandCursor()
                        }
                    }
                }
            }

            settingSection(title: "双窗口显示") {
                HStack(spacing: 4) {
                    ForEach(DualWindowDisplayMode.allCases) { mode in
                        let selected = settings.dualWindowDisplayMode == mode
                        Button {
                            settings.dualWindowDisplayMode = mode
                        } label: {
                            Text(mode.label)
                                .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? selectedOptionColor : .secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4.5)
                                .background(LiquidGlassCapsuleBackground(isProminent: selected))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }

            settingSection(title: "自动刷新频率") {
                HStack(spacing: 4) {
                    ForEach([(60, "1 分钟"), (120, "2 分钟"), (300, "5 分钟")], id: \.0) { seconds, label in
                        let selected = settings.refreshIntervalSeconds == seconds
                        Button {
                            settings.refreshIntervalSeconds = seconds
                        } label: {
                            Text(label)
                                .font(.system(size: 10.5, weight: selected ? .semibold : .medium))
                                .foregroundStyle(selected ? selectedOptionColor : .secondary)
                                .frame(maxWidth: .infinity)
                                .padding(.vertical, 4.5)
                                .background(LiquidGlassCapsuleBackground(isProminent: selected))
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                    }
                }
            }

            HStack(spacing: 8) {
                Toggle("开机自启", isOn: Binding(
                    get: { settings.launchAtLogin },
                    set: { settings.setLaunchAtLogin($0) }
                ))
                .toggleStyle(.switch)
                .controlSize(.small)
                .font(.system(size: 11.5))
                .pointingHandCursor()

                Spacer()

                Button(role: .destructive) {
                    NSApp.terminate(nil)
                } label: {
                    Text("退出")
                        .font(.system(size: 10.5, weight: .semibold))
                        .foregroundStyle(.red)
                        .padding(.horizontal, 10)
                        .padding(.vertical, 4)
                        .background(LiquidGlassCapsuleBackground(isProminent: false))
                }
                .buttonStyle(.plain)
                .pointingHandCursor()
            }
            .padding(.top, 2)

            Divider()
                .opacity(0.22)
                .padding(.top, 1)

            settingSection(title: AppUpdateManager.settingsTitle) {
                VStack(alignment: .leading, spacing: 5) {
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("当前版本 v" + AppUpdateManager.currentVersion)
                                .font(.system(size: 11, weight: .semibold))
                            Text(updates.statusText)
                                .font(.system(size: 9.5))
                                .foregroundStyle(.secondary)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Button(action: onCheckForUpdates) {
                            Text(updates.availableVersion == nil ? "检查更新" : "查看更新")
                                .font(.system(size: 10.5, weight: .semibold))
                                .foregroundStyle(Color.blue)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 5)
                                .background(Color.blue.opacity(0.12), in: Capsule())
                        }
                        .buttonStyle(.plain)
                        .pointingHandCursor()
                        .disabled(!updates.isConfigured)
                        .accessibilityIdentifier("tokenmaster-check-update")
                    }
                    Toggle("自动检查更新", isOn: Binding(
                        get: { updates.automaticallyChecks },
                        set: { updates.setAutomaticallyChecks($0) }
                    )).toggleStyle(.switch).controlSize(.small).font(.system(size: 11))
                    .disabled(!updates.isConfigured)
                    .help("仅自动检查；下载和安装须手动确认")
                    .accessibilityIdentifier("tokenmaster-auto-update")
                }
            }

            Divider().opacity(0.22)

            // Creator copyright & clickable social links (matching FCPX Slim style)
            HStack(spacing: 6) {
                VStack(alignment: .leading, spacing: 1) {
                    Text("© 2026 胡子盖")
                        .font(.system(size: 10, weight: .medium))
                        .foregroundStyle(.secondary)

                    Button {
                        if let url = URL(string: "mailto:horffsky@gmail.com") {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        Text("horffsky@gmail.com")
                            .font(.system(size: 9.5, weight: .regular))
                            .foregroundStyle(.secondary.opacity(0.85))
                            .underline(false)
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("给胡子盖发邮件：horffsky@gmail.com")
                }

                Spacer()

                HStack(spacing: 6) {
                    Button {
                        if let url = URL(string: "https://www.youtube.com/@%E8%83%A1%E5%AD%90%E7%9B%96") {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        YouTubeMiniGlyph()
                            .frame(width: 26, height: 22)
                            .background(LiquidGlassCapsuleBackground(isProminent: false))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("YouTube · 胡子盖")

                    Button {
                        if let url = URL(string: "https://space.bilibili.com/218610189") {
                            NSWorkspace.shared.open(url)
                        }
                    } label: {
                        BilibiliMiniGlyph()
                            .frame(width: 26, height: 22)
                            .background(LiquidGlassCapsuleBackground(isProminent: false))
                    }
                    .buttonStyle(.plain)
                    .pointingHandCursor()
                    .help("bilibili · 胡子盖")
                }
            }
        }
        .padding(10)
        .background(
            RoundedRectangle(cornerRadius: 14, style: .continuous)
                .fill(colorScheme == .dark ? Color.white.opacity(0.06) : Color.white.opacity(0.46))
        )
    }

    private func settingSection<Content: View>(title: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: 3.5) {
            Text(title)
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
            content()
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}

/// Crisp vector YouTube play badge icon
private struct YouTubeMiniGlyph: View {
    var body: some View {
        ZStack {
            RoundedRectangle(cornerRadius: 3.5, style: .continuous)
                .fill(Color(red: 1.00, green: 0.00, blue: 0.20))
                .frame(width: 15, height: 10.5)
            Path { path in
                path.move(to: CGPoint(x: 0, y: 0))
                path.addLine(to: CGPoint(x: 4.4, y: 2.6))
                path.addLine(to: CGPoint(x: 0, y: 5.2))
                path.closeSubpath()
            }
            .fill(Color.white)
            .frame(width: 4.4, height: 5.2)
            .offset(x: 0.5)
        }
    }
}

/// Crisp vector bilibili TV badge icon
private struct BilibiliMiniGlyph: View {
    private let biliPink = Color(red: 0.98, green: 0.45, blue: 0.60)

    var body: some View {
        ZStack {
            // Twin antennas
            Path { p in
                p.move(to: CGPoint(x: 4.5, y: 1.5))
                p.addLine(to: CGPoint(x: 6.8, y: 3.8))
                p.move(to: CGPoint(x: 11.5, y: 1.5))
                p.addLine(to: CGPoint(x: 9.2, y: 3.8))
            }
            .stroke(biliPink, style: StrokeStyle(lineWidth: 1.25, lineCap: .round))

            // TV frame
            RoundedRectangle(cornerRadius: 2.8, style: .continuous)
                .stroke(biliPink, lineWidth: 1.35)
                .frame(width: 13.5, height: 9.2)
                .offset(y: 1.6)

            // Cute eyes inside TV
            HStack(spacing: 4.2) {
                Capsule().fill(biliPink).frame(width: 1.6, height: 2.8)
                Capsule().fill(biliPink).frame(width: 1.6, height: 2.8)
            }
            .offset(y: 1.6)
        }
        .frame(width: 16, height: 13)
    }
}
