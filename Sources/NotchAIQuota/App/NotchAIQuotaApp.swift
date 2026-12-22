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
            let img = NSImage(systemSymbolName: "hourglass", accessibilityDescription: "Token Master")
            img?.isTemplate = true
            btn.image = img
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
}
