import AppKit
import SwiftUI

@main
struct NotchAIQuotaEntry {
    static func main() {
        let app = NSApplication.shared
        let delegate = AppDelegate()
        app.delegate = delegate
        app.setActivationPolicy(.accessory)
        app.run()
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    private var monitor: QuotaMonitor!
    private let updates = AppUpdateManager()
    private var windowController: DockedWindowController!
    private var statusItem: NSStatusItem?
    private var hideMenuItem: NSMenuItem?

    // Pre-rendered ultra-low-power 12s calm menu bar hourglass animation
    private var menuBarFrames: [(image: NSImage, delay: TimeInterval)] = []
    private var menuBarFrameIndex: Int = 0
    private var menuBarAnimTimer: Timer?
    private var isDisplaySleeping: Bool = false

    func applicationDidFinishLaunching(_ notification: Notification) {
        #if TOKEN_MASTER_UPDATE_LAB
        if AppUpdateManager.isLab {
            // An explicit laboratory-only appearance switch changes this app, never the system theme.
            if CommandLine.arguments.contains("--update-lab-light") {
                NSApp.appearance = NSAppearance(named: .aqua)
            } else if CommandLine.arguments.contains("--update-lab-dark") {
                NSApp.appearance = NSAppearance(named: .darkAqua)
            }
            // Independent bundle ID; no real AI quota requests, no login-item registration.
            let defaults = UserDefaults.standard
            if defaults.string(forKey: "dockEdge") == nil { defaults.set("right", forKey: "dockEdge") }
        }
        #endif
        monitor = QuotaMonitor(settings: .shared, isLab: AppUpdateManager.isLab)
        windowController = DockedWindowController(monitor: monitor, settings: .shared, updates: updates)
        setupFallbackMenuBarItem()
        observeSleepWakeForMenuBarAnimation()
        startMenuBarHourglassAnimation()
        updates.start()
        #if TOKEN_MASTER_UPDATE_LAB
        if AppUpdateManager.isLab && CommandLine.arguments.contains("--update-lab-settings") {
            windowController.showOverview()
            windowController.showSettings = true
            windowController.handleHostTabChanged()
        }
        #endif
    }

    private func setupFallbackMenuBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        menuBarFrames = Self.buildMenuBarHourglassFrames()
        if let btn = item.button {
            btn.image = menuBarFrames.first?.image ?? Self.renderMenuBarHourglassFrame(fill: 0.85, angleRadians: 0, showStreamLine: true)
            btn.imagePosition = .imageOnly
            btn.toolTip = "Token Master — 点击展开或切换停靠位置"
        }

        let menu = NSMenu()
        let toggleItem = NSMenuItem(title: "展开 / 收起额度面板", action: #selector(togglePanel), keyEquivalent: "")
        toggleItem.target = self
        menu.addItem(toggleItem)

        let refreshItem = NSMenuItem(title: "立即刷新全部额度", action: #selector(refreshNow), keyEquivalent: "r")
        refreshItem.target = self
        menu.addItem(refreshItem)

        let updatesItem = NSMenuItem(title: "检查软件更新…", action: #selector(checkSoftwareUpdates), keyEquivalent: "")
        updatesItem.target = self
        menu.addItem(updatesItem)

        let hideItem = NSMenuItem(title: "临时隐身（会议 / 演示）", action: #selector(toggleManualHide), keyEquivalent: "h")
        hideItem.target = self
        menu.addItem(hideItem)
        self.hideMenuItem = hideItem

        menu.addItem(.separator())

        let dockTop = NSMenuItem(title: "停靠到顶部刘海 / 居中", action: #selector(dockToTop), keyEquivalent: "")
        dockTop.target = self
        menu.addItem(dockTop)

        let dockLeft = NSMenuItem(title: "停靠到屏幕左侧", action: #selector(dockToLeft), keyEquivalent: "")
        dockLeft.target = self
        menu.addItem(dockLeft)

        let dockRight = NSMenuItem(title: "停靠到屏幕右侧", action: #selector(dockToRight), keyEquivalent: "")
        dockRight.target = self
        menu.addItem(dockRight)

        menu.addItem(.separator())

        let quitItem = NSMenuItem(title: "退出 Token Master", action: #selector(quitApp), keyEquivalent: "q")
        quitItem.target = self
        menu.addItem(quitItem)

        item.menu = menu
        self.statusItem = item
    }

    @objc private func togglePanel() {
        windowController.toggleOverview()
    }

    @objc private func checkSoftwareUpdates() {
        windowController.closePopover()
        updates.checkForUpdates()
    }

    @objc private func refreshNow() {
        Task { await monitor.refreshAll(forceLive: true) }
    }

    @objc private func toggleManualHide() {
        windowController.toggleManualHide()
        hideMenuItem?.title = windowController.isManuallyHidden ? "恢复悬浮显示" : "临时隐身（会议 / 演示）"
    }

    @objc private func dockToTop() {
        windowController.moveToDockEdge(.topNotch)
    }

    @objc private func dockToLeft() {
        windowController.moveToDockEdge(.leftEdge)
    }

    @objc private func dockToRight() {
        windowController.moveToDockEdge(.rightEdge)
    }

    @objc private func quitApp() {
        menuBarAnimTimer?.invalidate()
        NSApp.terminate(nil)
    }

    // MARK: - Animated 12s Calm Menu Bar Hourglass (Pre-rendered Template Frames, < 0.1% CPU)
    private func observeSleepWakeForMenuBarAnimation() {
        let nc = NSWorkspace.shared.notificationCenter
        for sleepName in [NSWorkspace.willSleepNotification, NSWorkspace.screensDidSleepNotification] {
            nc.addObserver(forName: sleepName, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    self?.isDisplaySleeping = true
                    self?.menuBarAnimTimer?.invalidate()
                    self?.menuBarAnimTimer = nil
                }
            }
        }
        for wakeName in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            nc.addObserver(forName: wakeName, object: nil, queue: .main) { [weak self] _ in
                Task { @MainActor in
                    guard let self = self else { return }
                    self.isDisplaySleeping = false
                    self.startMenuBarHourglassAnimation()
                }
            }
        }
    }

    private func startMenuBarHourglassAnimation() {
        guard !isDisplaySleeping, !menuBarFrames.isEmpty else { return }
        menuBarAnimTimer?.invalidate()
        scheduleNextMenuBarFrame()
    }

    private func scheduleNextMenuBarFrame() {
        guard !isDisplaySleeping, !menuBarFrames.isEmpty else { return }
        let frame = menuBarFrames[menuBarFrameIndex]
        statusItem?.button?.image = frame.image
        menuBarFrameIndex = (menuBarFrameIndex + 1) % menuBarFrames.count

        menuBarAnimTimer = Timer.scheduledTimer(withTimeInterval: frame.delay, repeats: false) { [weak self] _ in
            Task { @MainActor in
                self?.scheduleNextMenuBarFrame()
            }
        }
    }

    /// Pre-renders ~62 lightweight 18x18pt template frames for a calm 12-second drain + 180° flip cycle.
    /// Flow phase runs at ~5.5fps (imperceptible CPU); flip phase runs at ~16fps for silky rotation.
    private static func buildMenuBarHourglassFrames() -> [(image: NSImage, delay: TimeInterval)] {
        var frames: [(NSImage, TimeInterval)] = []

        // 1) Calm slow-flow drain (~10.0s across 48 frames)
        let drainSteps = 48
        let drainDelay: TimeInterval = 10.0 / Double(drainSteps)
        for i in 0..<drainSteps {
            let progress = Double(i) / Double(drainSteps - 1)
            let fill = max(0.0, 1.0 - progress)
            let showLine = fill > 0.03
            let img = renderMenuBarHourglassFrame(fill: fill, angleRadians: 0, showStreamLine: showLine)
            frames.append((img, drainDelay))
        }

        // 2) Brief calm linger when drained (1.1s)
        let drainedImg = renderMenuBarHourglassFrame(fill: 0.0, angleRadians: 0, showStreamLine: false)
        frames.append((drainedImg, 1.10))

        // 3) Smooth ease-in-out 180° flip (~0.90s across 14 frames)
        let flipSteps = 14
        let flipDelay: TimeInterval = 0.90 / Double(flipSteps)
        for i in 1..<flipSteps {
            let t = Double(i) / Double(flipSteps)
            let eased = t < 0.5 ? (4 * t * t * t) : (1 - pow(-2 * t + 2, 3) / 2)
            let img = renderMenuBarHourglassFrame(fill: 0.0, angleRadians: eased * .pi, showStreamLine: false)
            frames.append((img, flipDelay))
        }

        return frames
    }

    /// Crisp 18x18pt vector template blown-glass hourglass frame with a clean solid line stream (no noisy micro-dots).
    private static func renderMenuBarHourglassFrame(fill: Double, angleRadians: Double, showStreamLine: Bool) -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { _ in
            guard let cg = NSGraphicsContext.current?.cgContext else { return false }
            cg.saveGState()
            // Rotate around exact icon center (9, 9) during the 180° flip
            cg.translateBy(x: 9.0, y: 9.0)
            cg.rotate(by: CGFloat(-angleRadians))
            cg.translateBy(x: -9.0, y: -9.0)

            NSColor.black.set()

            func makeGlassPath(inset: CGFloat) -> NSBezierPath {
                let yB = 1.6 + inset
                let yT = 16.4 - inset
                let xL = 3.0 + inset
                let xR = 15.0 - inset
                let wL = 7.7 + inset * 0.45
                let wR = 10.3 - inset * 0.45

                let p = NSBezierPath()
                p.move(to: NSPoint(x: 9.0, y: yT))
                p.curve(to: NSPoint(x: xR, y: 13.6 - inset * 0.25),
                        controlPoint1: NSPoint(x: 13.2 - inset * 0.6, y: yT),
                        controlPoint2: NSPoint(x: xR, y: yT - 0.8))
                p.curve(to: NSPoint(x: wR, y: 9.0),
                        controlPoint1: NSPoint(x: xR, y: 11.2),
                        controlPoint2: NSPoint(x: 11.1 - inset * 0.3, y: 10.3))
                p.curve(to: NSPoint(x: xR, y: 4.4 + inset * 0.25),
                        controlPoint1: NSPoint(x: 11.1 - inset * 0.3, y: 7.7),
                        controlPoint2: NSPoint(x: xR, y: 6.8))
                p.curve(to: NSPoint(x: 9.0, y: yB),
                        controlPoint1: NSPoint(x: xR, y: yB + 0.8),
                        controlPoint2: NSPoint(x: 13.2 - inset * 0.6, y: yB))
                p.curve(to: NSPoint(x: xL, y: 4.4 + inset * 0.25),
                        controlPoint1: NSPoint(x: 4.8 + inset * 0.6, y: yB),
                        controlPoint2: NSPoint(x: xL, y: yB + 0.8))
                p.curve(to: NSPoint(x: wL, y: 9.0),
                        controlPoint1: NSPoint(x: xL, y: 6.8),
                        controlPoint2: NSPoint(x: 6.9 + inset * 0.3, y: 7.7))
                p.curve(to: NSPoint(x: xL, y: 13.6 - inset * 0.25),
                        controlPoint1: NSPoint(x: 6.9 + inset * 0.3, y: 10.3),
                        controlPoint2: NSPoint(x: xL, y: 11.2))
                p.curve(to: NSPoint(x: 9.0, y: yT),
                        controlPoint1: NSPoint(x: xL, y: yT - 0.8),
                        controlPoint2: NSPoint(x: 4.8 + inset * 0.6, y: yT))
                p.close()
                return p
            }

            // 1) Clip inside inner glass cavity for sand fill + clean pouring line
            cg.saveGState()
            makeGlassPath(inset: 1.05).addClip()

            let f = max(0.0, min(1.0, fill))
            let botFill = 1.0 - f

            // Upper chamber sand (AppKit y=18 is top, y=0 is bottom -> upper chamber spans y=9.2..15.2)
            if f > 0.02 {
                let topY = CGFloat(9.4 + pow(f, 0.72) * 5.0)
                let dip = CGFloat(0.60 * sin(f * .pi))
                let upper = NSBezierPath()
                upper.move(to: NSPoint(x: 2.5, y: topY))
                upper.curve(to: NSPoint(x: 15.5, y: topY),
                            controlPoint1: NSPoint(x: 7.0, y: topY - dip * 1.6),
                            controlPoint2: NSPoint(x: 11.0, y: topY - dip * 1.6))
                upper.line(to: NSPoint(x: 15.5, y: 9.0))
                upper.line(to: NSPoint(x: 2.5, y: 9.0))
                upper.close()
                upper.fill()
            }

            // Lower chamber sand mound (spans y=2.6..7.8)
            var impactY: CGFloat = 2.6
            if botFill > 0.02 {
                let baseY = CGFloat(2.8 + pow(botFill, 0.78) * 3.1)
                let peakY = min(CGFloat(7.7), baseY + CGFloat(0.75 + 1.45 * pow(botFill, 0.6)))
                impactY = peakY
                let lower = NSBezierPath()
                lower.move(to: NSPoint(x: 2.5, y: baseY))
                lower.curve(to: NSPoint(x: 9.0, y: peakY),
                            controlPoint1: NSPoint(x: 5.8, y: baseY),
                            controlPoint2: NSPoint(x: 7.6, y: peakY))
                lower.curve(to: NSPoint(x: 15.5, y: baseY),
                            controlPoint1: NSPoint(x: 10.4, y: peakY),
                            controlPoint2: NSPoint(x: 12.2, y: baseY))
                lower.line(to: NSPoint(x: 15.5, y: 1.4))
                lower.line(to: NSPoint(x: 2.5, y: 1.4))
                lower.close()
                lower.fill()
            }

            // Clean solid vertical sand stream line (crisp and legible at 18pt!)
            if showStreamLine {
                let line = NSBezierPath()
                line.move(to: NSPoint(x: 9.0, y: 9.3))
                line.line(to: NSPoint(x: 9.0, y: max(2.4, impactY - 0.3)))
                line.lineWidth = 1.05
                line.lineCapStyle = .round
                line.stroke()
            }

            cg.restoreGState()

            // 2) Crisp 1.55pt blown-glass silhouette stroke
            let outline = makeGlassPath(inset: 0)
            outline.lineWidth = 1.55
            outline.lineJoinStyle = .round
            outline.lineCapStyle = .round
            outline.stroke()

            cg.restoreGState()
            return true
        }
        img.isTemplate = true
        return img
    }
}
