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
    private var windowController: DockedWindowController!
    private var statusItem: NSStatusItem?
    private var hideMenuItem: NSMenuItem?

    func applicationDidFinishLaunching(_ notification: Notification) {
        monitor = QuotaMonitor(settings: .shared)
        windowController = DockedWindowController(monitor: monitor, settings: .shared)
        setupFallbackMenuBarItem()
    }

    private func setupFallbackMenuBarItem() {
        let item = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        if let btn = item.button {
            btn.image = Self.makeMenuBarHourglassIcon()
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
        NSApp.terminate(nil)
    }

    /// Bespoke 18x18pt vector template icon matching Token Master's blown-glass hourglass silhouette
    /// with balanced optical height (~17pt) matching macOS menu bar neighbors (Antigravity, WorkBuddy, etc.).
    private static func makeMenuBarHourglassIcon() -> NSImage {
        let size = NSSize(width: 18, height: 18)
        let img = NSImage(size: size, flipped: false) { _ in
            NSColor.black.set()

            // Smooth blown-glass figure-8 contour (y=1.6..16.4 + 1.55pt stroke => ~17pt optical height)
            let glass = NSBezierPath()
            glass.move(to: NSPoint(x: 9.0, y: 16.4))
            // Right upper shoulder -> narrow waist -> right lower belly -> bottom center
            glass.curve(to: NSPoint(x: 15.0, y: 13.6), controlPoint1: NSPoint(x: 13.2, y: 16.4), controlPoint2: NSPoint(x: 15.0, y: 15.6))
            glass.curve(to: NSPoint(x: 10.3, y: 9.0),  controlPoint1: NSPoint(x: 15.0, y: 11.2), controlPoint2: NSPoint(x: 11.1, y: 10.3))
            glass.curve(to: NSPoint(x: 15.0, y: 4.4),  controlPoint1: NSPoint(x: 11.1, y: 7.7),  controlPoint2: NSPoint(x: 15.0, y: 6.8))
            glass.curve(to: NSPoint(x: 9.0, y: 1.6),   controlPoint1: NSPoint(x: 15.0, y: 2.4),  controlPoint2: NSPoint(x: 13.2, y: 1.6))
            // Left lower belly -> narrow waist -> left upper shoulder -> top center
            glass.curve(to: NSPoint(x: 3.0, y: 4.4),   controlPoint1: NSPoint(x: 4.8, y: 1.6),   controlPoint2: NSPoint(x: 3.0, y: 2.4))
            glass.curve(to: NSPoint(x: 7.7, y: 9.0),   controlPoint1: NSPoint(x: 3.0, y: 6.8),   controlPoint2: NSPoint(x: 6.9, y: 7.7))
            glass.curve(to: NSPoint(x: 3.0, y: 13.6),  controlPoint1: NSPoint(x: 6.9, y: 10.3),  controlPoint2: NSPoint(x: 3.0, y: 11.2))
            glass.curve(to: NSPoint(x: 9.0, y: 16.4),  controlPoint1: NSPoint(x: 3.0, y: 15.6),  controlPoint2: NSPoint(x: 4.8, y: 16.4))
            glass.close()
            glass.lineWidth = 1.55
            glass.lineJoinStyle = .round
            glass.lineCapStyle = .round
            glass.stroke()

            // Upper chamber sand funnel fill
            let upperSand = NSBezierPath()
            upperSand.move(to: NSPoint(x: 5.5, y: 12.8))
            upperSand.curve(to: NSPoint(x: 12.5, y: 12.8), controlPoint1: NSPoint(x: 7.6, y: 12.2), controlPoint2: NSPoint(x: 10.4, y: 12.2))
            upperSand.curve(to: NSPoint(x: 9.0, y: 9.4),   controlPoint1: NSPoint(x: 11.8, y: 11.0), controlPoint2: NSPoint(x: 9.8, y: 10.2))
            upperSand.curve(to: NSPoint(x: 5.5, y: 12.8),  controlPoint1: NSPoint(x: 8.2, y: 10.2),  controlPoint2: NSPoint(x: 6.2, y: 11.0))
            upperSand.close()
            upperSand.fill()

            // Lower chamber sand mound fill
            let lowerSand = NSBezierPath()
            lowerSand.move(to: NSPoint(x: 4.9, y: 3.3))
            lowerSand.curve(to: NSPoint(x: 9.0, y: 6.2),   controlPoint1: NSPoint(x: 6.2, y: 4.7), controlPoint2: NSPoint(x: 7.8, y: 6.2))
            lowerSand.curve(to: NSPoint(x: 13.1, y: 3.3),  controlPoint1: NSPoint(x: 10.2, y: 6.2), controlPoint2: NSPoint(x: 11.8, y: 4.7))
            lowerSand.curve(to: NSPoint(x: 4.9, y: 3.3),   controlPoint1: NSPoint(x: 11.4, y: 2.5), controlPoint2: NSPoint(x: 6.6, y: 2.5))
            lowerSand.close()
            lowerSand.fill()

            // Crisp pouring sand dot in center waist
            let streamDot = NSBezierPath(ovalIn: NSRect(x: 8.35, y: 7.2, width: 1.3, height: 1.3))
            streamDot.fill()

            return true
        }
        img.isTemplate = true
        return img
    }
}
