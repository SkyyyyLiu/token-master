import AppKit
import Combine
import SwiftUI

/// Custom borderless floating panel that stays above menu bar / windows without stealing app focus,
/// while still allowing key focus when editing text fields (e.g. WorkBuddy credit calibration).
final class FloatingGlassPanel: NSPanel {
    override var canBecomeKey: Bool { true }
    override var canBecomeMain: Bool { false }
}

@MainActor
final class DockedWindowController: ObservableObject {
    @Published var isExpanded: Bool = false
    @Published var isSidePeeked: Bool = false
    @Published var activeTab: PopoverTab = .overview
    @Published var showSettings: Bool = false
    @Published var popoverRevealToken: Int = 0
    @Published var isDragging: Bool = false
    @Published var isManuallyHidden: Bool = false
    @Published var isAutoHiddenForFullScreen: Bool = false
    @Published var currentScreenHasNotch: Bool = false
    @Published var currentNotchWidth: CGFloat = 186
    @Published var currentNotchHeight: CGFloat = 32
    @Published var currentTopCapsuleHeight: CGFloat = 30

    private let monitor: QuotaMonitor
    private let settings: AppSettings
    let updates: AppUpdateManager

    private var capsulePanel: FloatingGlassPanel!
    private var popoverPanel: FloatingGlassPanel!
    private var capsuleHosting: NSHostingView<AnyView>!
    private var popoverHosting: NSHostingView<AnyView>!

    private var currentScreen: NSScreen?
    private var globalClickMonitor: Any?
    private var localKeyMonitor: Any?
    private var screenFollowTimer: Timer?
    private var hoverExpandWorkItem: DispatchWorkItem?
    private var sideCollapseWorkItem: DispatchWorkItem?
    private var visibilityTransitionID: Int = 0
    private var cancellables = Set<AnyCancellable>()

    init(monitor: QuotaMonitor, settings: AppSettings, updates: AppUpdateManager) {
        self.monitor = monitor
        self.settings = settings
        self.updates = updates
        self.currentScreen = Self.resolvePreferredScreen(strategy: settings.multiScreenStrategy)

        setupPanels()
        bindSettings()
        observeScreenChanges()
        installEventMonitors()
        positionCapsule(animated: false)
        capsulePanel.orderFrontRegardless()
    }

    deinit {
        if let m = globalClickMonitor { NSEvent.removeMonitor(m) }
        if let m = localKeyMonitor { NSEvent.removeMonitor(m) }
        screenFollowTimer?.invalidate()
    }

    // MARK: - Public Controls
    func showOverview() {
        showSettings = false
        activeTab = .overview
        if settings.dockEdge.isVertical {
            isSidePeeked = true
        }
        openPopover()
    }

    func toggleProviderDetail(_ provider: ProviderID) {
        if isExpanded && !showSettings && activeTab == .detail(provider) {
            closePopover()
        } else {
            showSettings = false
            activeTab = .detail(provider)
            if settings.dockEdge.isVertical {
                isSidePeeked = true
            }
            openPopover()
        }
    }

    func toggleOverview() {
        if isExpanded && !showSettings && activeTab == .overview {
            closePopover()
        } else {
            showSettings = false
            activeTab = .overview
            if settings.dockEdge.isVertical {
                isSidePeeked = true
            }
            openPopover()
        }
    }

    func openPopover() {
        sideCollapseWorkItem?.cancel()
        sideCollapseWorkItem = nil

        isExpanded = true
        popoverRevealToken &+= 1
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.isExpanded else { return }
            self.positionCapsule(animated: true)
            self.positionPopover(animated: false)
            self.popoverPanel.alphaValue = 0
            self.popoverPanel.orderFrontRegardless()
            self.popoverPanel.makeKey()
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.15
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                self.popoverPanel.animator().alphaValue = 1
            }
        }
    }

    func closePopover() {
        guard isExpanded else { return }
        isExpanded = false
        NSAnimationContext.runAnimationGroup({ ctx in
            ctx.duration = 0.14
            popoverPanel.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            Task { @MainActor in
                guard let self = self else { return }
                if !self.isExpanded {
                    self.popoverPanel.orderOut(nil)
                    self.showSettings = false
                    if self.settings.dockEdge.isVertical && self.settings.sideAutoHide {
                        self.scheduleSideCollapseCheck(delay: 0.18)
                    }
                }
            }
        })
    }

    func moveToDockEdge(_ edge: DockEdge) {
        settings.dockEdge = edge
        isSidePeeked = false
        if isExpanded {
            closePopover()
        }
        positionCapsule(animated: true)
    }

    func toggleManualHide() {
        isManuallyHidden.toggle()
        if isManuallyHidden && isExpanded {
            closePopover()
        }
        applyVisibilityState(animated: true)
    }

    private var shouldHideOverlay: Bool {
        isManuallyHidden || (settings.hideInFullScreen && isAutoHiddenForFullScreen)
    }

    private func applyVisibilityState(animated: Bool) {
        visibilityTransitionID &+= 1
        let transitionID = visibilityTransitionID

        if shouldHideOverlay {
            if isExpanded {
                closePopover()
            }
            if animated {
                NSAnimationContext.runAnimationGroup({ ctx in
                    ctx.duration = 0.16
                    capsulePanel.animator().alphaValue = 0
                }, completionHandler: { [weak self] in
                    Task { @MainActor in
                        guard let self = self, self.visibilityTransitionID == transitionID else { return }
                        if self.shouldHideOverlay {
                            self.capsulePanel.orderOut(nil)
                        } else {
                            self.capsulePanel.alphaValue = 1
                            self.capsulePanel.orderFrontRegardless()
                        }
                    }
                })
            } else {
                capsulePanel.alphaValue = 0
                capsulePanel.orderOut(nil)
            }
        } else {
            positionCapsule(animated: false)
            capsulePanel.orderFrontRegardless()
            if animated && capsulePanel.alphaValue < 0.99 {
                NSAnimationContext.runAnimationGroup({ ctx in
                    ctx.duration = 0.18
                    capsulePanel.animator().alphaValue = 1
                }, completionHandler: { [weak self] in
                    Task { @MainActor in
                        guard let self = self, self.visibilityTransitionID == transitionID else { return }
                        if !self.shouldHideOverlay {
                            self.capsulePanel.alphaValue = 1
                        }
                    }
                })
            } else {
                capsulePanel.alphaValue = 1
            }
        }
    }

    /// Zero-permission detection of true fullscreen Spaces / fullscreen video players
    /// (avoids false positives on maximized regular windows on secondary displays without a permanent menu bar).
    private func updateFullScreenAutoHide() {
        guard settings.hideInFullScreen else {
            if isAutoHiddenForFullScreen {
                isAutoHiddenForFullScreen = false
                applyVisibilityState(animated: true)
            }
            return
        }
        guard !isDragging else { return }

        let screen = targetScreen()
        let detected = Self.isFullScreenAppCovering(screen: screen)
        if detected != isAutoHiddenForFullScreen {
            isAutoHiddenForFullScreen = detected
            applyVisibilityState(animated: true)
        } else if !shouldHideOverlay && capsulePanel.isOnActiveSpace && (!capsulePanel.isVisible || capsulePanel.alphaValue < 0.99) {
            // Self-heal if WindowServer ever dropped alpha/visibility after sleep/wake on a desktop Space
            capsulePanel.alphaValue = 1
            capsulePanel.orderFrontRegardless()
        }
    }

    struct WindowSnapshot {
        let layer: Int
        let ownerPID: Int32
        let ownerName: String
        let alpha: Double
        let bounds: CGRect
    }

    /// Per-display ground-truth check for macOS native Fullscreen Spaces (`Current Space.type == 4`),
    /// covering YouTube/Bilibili HTML5 web fullscreen, QuickTime fullscreen, and green-button fullscreen
    /// on both notched MacBooks and external monitors, even when focus is on another display.
    private static func isDisplayInNativeFullscreenSpace(_ screen: NSScreen) -> Bool {
        guard let screenNumber = screen.deviceDescription[NSDeviceDescriptionKey("NSScreenNumber")] as? CGDirectDisplayID,
              let uuidRef = CGDisplayCreateUUIDFromDisplayID(screenNumber)
        else { return false }
        let targetUUID = (CFUUIDCreateString(nil, uuidRef.takeRetainedValue()) as String).uppercased()

        typealias CGSMainConnectionIDFn = @convention(c) () -> UInt32
        typealias CGSCopyManagedDisplaySpacesFn = @convention(c) (UInt32) -> Unmanaged<CFArray>?

        guard let handle = dlopen("/System/Library/Frameworks/CoreGraphics.framework/CoreGraphics", RTLD_LAZY),
              let connSym = dlsym(handle, "CGSMainConnectionID"),
              let spacesSym = dlsym(handle, "CGSCopyManagedDisplaySpaces")
        else { return false }

        let getMainConn = unsafeBitCast(connSym, to: CGSMainConnectionIDFn.self)
        let copySpaces = unsafeBitCast(spacesSym, to: CGSCopyManagedDisplaySpacesFn.self)
        let cid = getMainConn()
        guard let displays = copySpaces(cid)?.takeRetainedValue() as? [[String: Any]] else { return false }

        for display in displays {
            guard let id = (display["Display Identifier"] as? String)?.uppercased(),
                  id == targetUUID,
                  let currentSpace = display["Current Space"] as? [String: Any],
                  let spaceType = currentSpace["type"] as? Int
            else { continue }
            // macOS WindowServer Space types: 0 = regular desktop, 4 = native fullscreen Space
            return spaceType == 4
        }
        return false
    }

    private static func isFullScreenAppCovering(screen: NSScreen) -> Bool {
        // Fast, exact per-display check for macOS native Fullscreen Spaces (YouTube/Bilibili/QuickTime/Safari/Chrome)
        if isDisplayInNativeFullscreenSpace(screen) {
            return true
        }

        guard let list = CGWindowListCopyWindowInfo([.optionOnScreenOnly, .excludeDesktopElements], kCGNullWindowID) as? [[String: Any]] else {
            return false
        }

        let primaryHeight = NSScreen.screens.first?.frame.height ?? screen.frame.height
        let screenCGRect = CGRect(
            x: screen.frame.minX,
            y: primaryHeight - screen.frame.maxY,
            width: screen.frame.width,
            height: screen.frame.height
        )

        let snapshots: [WindowSnapshot] = list.compactMap { info in
            guard let layer = info[kCGWindowLayer as String] as? Int,
                  let pid = info[kCGWindowOwnerPID as String] as? Int32,
                  let boundsDict = info[kCGWindowBounds as String] as? [String: Any],
                  let rect = CGRect(dictionaryRepresentation: boundsDict as CFDictionary)
            else { return nil }
            let owner = (info[kCGWindowOwnerName as String] as? String) ?? ""
            let alpha = (info[kCGWindowAlpha as String] as? Double) ?? 1.0
            return WindowSnapshot(layer: layer, ownerPID: pid, ownerName: owner, alpha: alpha, bounds: rect)
        }

        return isFullScreenAppCovering(
            screenCGRect: screenCGRect,
            notchSafeTop: screen.safeAreaInsets.top,
            windows: snapshots,
            ownPID: ProcessInfo.processInfo.processIdentifier,
            frontPID: NSWorkspace.shared.frontmostApplication?.processIdentifier
        )
    }

    /// Hardened zero-permission detector for non-Space fullscreen overlays (Keynote/PowerPoint slideshows & borderless forced fullscreen).
    /// Native macOS fullscreen Spaces (YouTube/Bilibili/QuickTime/Safari/Chrome) are handled by `isDisplayInNativeFullscreenSpace(_:)` (`type == 4`).
    /// Requires opaque windows (`alpha >= 0.95`) belonging to either the frontmost app or a known presentation/video player,
    /// preventing background utilities (BetterDisplay, f.lux, TopNotch, live wallpapers) and auto-hidden menu bars from ever false-hiding the capsule.
    nonisolated static func isFullScreenAppCovering(
        screenCGRect: CGRect,
        notchSafeTop: CGFloat,
        windows: [WindowSnapshot],
        ownPID: Int32,
        frontPID: Int32? = nil
    ) -> Bool {
        let ignoredOwners: Set<String> = [
            "Window Server", "Dock", "Control Center", "Notification Center",
            "Wallpaper", "Spotlight", "Finder", "SystemUIServer", "screencaptureui"
        ]
        let knownMediaOrPresentationKeywords = [
            "keynote", "powerpoint", "iina", "vlc", "quicktime", "mpv", "movist", "elmedia"
        ]
        let maxNotchOffset = max(notchSafeTop, 40) + 4

        for w in windows {
            guard w.layer >= 0 && w.layer <= 1000 else { continue }
            guard w.ownerPID != ownPID else { continue }
            // Must be an opaque solid surface (filters out translucent dimming/f.lux/filter overlays)
            guard w.alpha >= 0.95 else { continue }
            guard !ignoredOwners.contains(w.ownerName) else { continue }

            let ownerLower = w.ownerName.lowercased()
            let isKnownMediaOrPPT = knownMediaOrPresentationKeywords.contains { ownerLower.contains($0) }
            let isFrontmost = (frontPID != nil && w.ownerPID == frontPID)
            guard isFrontmost || isKnownMediaOrPPT else { continue }

            let coversX = abs(w.bounds.minX - screenCGRect.minX) <= 4 && abs(w.bounds.width - screenCGRect.width) <= 4
            guard coversX else { continue }

            // Borderless / forced fullscreen covering the entire display including the menu bar strip
            let coversFullFrameY = abs(w.bounds.minY - screenCGRect.minY) <= 4 && abs(w.bounds.height - screenCGRect.height) <= 4
            if coversFullFrameY {
                return true
            }

            // Elevated presentation / slideshow layer (e.g. Keynote, PowerPoint) beneath the physical notch
            let coversBelowNotchY = w.bounds.minY >= screenCGRect.minY - 4
                && w.bounds.minY <= screenCGRect.minY + maxNotchOffset
                && abs(w.bounds.maxY - screenCGRect.maxY) <= 4
            if w.layer > 0 && coversBelowNotchY {
                return true
            }
        }
        return false
    }

    // MARK: - Setup Panels
    private func setupPanels() {
        let styleMask: NSWindow.StyleMask = [.borderless, .nonactivatingPanel]

        capsulePanel = FloatingGlassPanel(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 34),
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )
        configurePanelAppearance(capsulePanel, level: NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.statusWindow)) + 1))
        // Keep the top notch / edge capsule in sleek dark glass day & night so it blends seamlessly with the black physical notch
        capsulePanel.appearance = NSAppearance(named: .darkAqua)

        popoverPanel = FloatingGlassPanel(
            contentRect: NSRect(x: 0, y: 0, width: 460, height: 280),
            styleMask: styleMask,
            backing: .buffered,
            defer: false
        )
        configurePanelAppearance(popoverPanel, level: NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.popUpMenuWindow)) + 2))

        capsuleHosting = NSHostingView(rootView: AnyView(
            CapsulePanelHostView(controller: self, monitor: monitor, settings: settings)
        ))
        capsuleHosting.wantsLayer = true
        capsuleHosting.layer?.backgroundColor = NSColor.clear.cgColor
        capsulePanel.contentView = capsuleHosting

        popoverHosting = NSHostingView(rootView: AnyView(
            PopoverPanelHostView(controller: self, monitor: monitor, settings: settings)
        ))
        popoverHosting.wantsLayer = true
        popoverHosting.layer?.backgroundColor = NSColor.clear.cgColor
        popoverPanel.contentView = popoverHosting
    }

    private func configurePanelAppearance(_ panel: NSPanel, level: NSWindow.Level) {
        panel.level = level
        panel.isOpaque = false
        panel.backgroundColor = .clear
        panel.hasShadow = false
        panel.isMovable = false
        panel.hidesOnDeactivate = false
        panel.collectionBehavior = desiredCollectionBehavior()
    }

    private func desiredCollectionBehavior() -> NSWindow.CollectionBehavior {
        var behavior: NSWindow.CollectionBehavior = [.canJoinAllSpaces, .stationary, .ignoresCycle]
        // Only opt into native fullscreen Spaces (e.g. YouTube/Safari/Chrome fullscreen) when hideInFullScreen is OFF.
        // Without .fullScreenAuxiliary, macOS WindowServer natively keeps the capsule out of every fullscreen Space.
        if !settings.hideInFullScreen {
            behavior.insert(.fullScreenAuxiliary)
        }
        return behavior
    }

    private func applyPanelCollectionBehavior() {
        let behavior = desiredCollectionBehavior()
        capsulePanel.collectionBehavior = behavior
        popoverPanel.collectionBehavior = behavior
    }

    private func refreshCapsuleContent() {
        updateNotchMetrics(for: targetScreen())
    }

    private func refreshPopoverContent() {
        // Persistent SwiftUI root view updates automatically via @ObservedObject
    }

    // MARK: - Internal Callbacks for Persistent Host Views
    func handleHostTabChanged() {
        popoverRevealToken &+= 1
        DispatchQueue.main.async { [weak self] in
            guard let self = self, self.isExpanded else { return }
            self.positionPopover(animated: false)
        }
    }

    func handleHostHover(_ hovering: Bool) {
        handleCapsuleHover(hovering)
    }

    func handleHostDragChanged(_ pt: CGPoint) {
        handleDragChanged(pt)
    }

    func handleHostDragEnded(_ pt: CGPoint) {
        handleDragEnded(pt)
    }

    // MARK: - Hover & Side Auto-Hide Three-Stage Interaction
    private func handleCapsuleHover(_ hovering: Bool) {
        hoverExpandWorkItem?.cancel()
        hoverExpandWorkItem = nil

        guard !isDragging else { return }

        // Stage 0 <-> Stage 1 on left/right edge: Curved ear tab <-> Compact big-ring pill
        if settings.dockEdge.isVertical && settings.sideAutoHide {
            if hovering {
                sideCollapseWorkItem?.cancel()
                sideCollapseWorkItem = nil
                if !isSidePeeked {
                    isSidePeeked = true
                    DispatchQueue.main.async { [weak self] in
                        self?.positionCapsule(animated: true)
                    }
                }
            } else {
                scheduleSideCollapseCheck(delay: 0.36)
            }
            return
        }

        // Top notch hover-only mode
        if !settings.dockEdge.isVertical && settings.collapsedStyle == .hoverOnly {
            if hovering && !isExpanded {
                let work = DispatchWorkItem { [weak self] in
                    self?.showOverview()
                }
                hoverExpandWorkItem = work
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.18, execute: work)
            }
        }
    }

    private func scheduleSideCollapseCheck(delay: TimeInterval) {
        sideCollapseWorkItem?.cancel()
        let work = DispatchWorkItem { [weak self] in
            Task { @MainActor in
                guard let self = self,
                      self.settings.dockEdge.isVertical,
                      self.settings.sideAutoHide,
                      !self.isExpanded,
                      !self.isDragging,
                      self.isSidePeeked
                else { return }

                let mouse = NSEvent.mouseLocation
                let forgivingRect = self.capsulePanel.frame.insetBy(dx: -10, dy: -10)
                if !forgivingRect.contains(mouse) {
                    self.isSidePeeked = false
                    DispatchQueue.main.async { [weak self] in
                        self?.positionCapsule(animated: true)
                    }
                }
            }
        }
        sideCollapseWorkItem = work
        DispatchQueue.main.asyncAfter(deadline: .now() + delay, execute: work)
    }

    // MARK: - Drag-to-Dock Magnetic Logic
    private func handleDragChanged(_ mousePoint: CGPoint) {
        sideCollapseWorkItem?.cancel()
        sideCollapseWorkItem = nil

        if !isDragging {
            isDragging = true
            isSidePeeked = true
            NSCursor.closedHand.set()
            if isExpanded {
                closePopover()
            }
            refreshCapsuleContent()
        }

        let size = capsulePanel.frame.size
        let newOrigin = NSPoint(
            x: mousePoint.x - size.width / 2,
            y: mousePoint.y - size.height / 2
        )
        capsulePanel.setFrameOrigin(newOrigin)
    }

    private func handleDragEnded(_ mousePoint: CGPoint) {
        isDragging = false
        NSCursor.arrow.set()

        let dropScreen = NSScreen.screens.first(where: { $0.frame.contains(mousePoint) }) ?? targetScreen()
        currentScreen = dropScreen

        let frame = dropScreen.frame
        let distLeft = abs(mousePoint.x - frame.minX)
        let distRight = abs(frame.maxX - mousePoint.x)
        let distTop = abs(frame.maxY - mousePoint.y)

        let sideSnapThreshold: CGFloat = 150

        let chosenEdge: DockEdge
        if distLeft < sideSnapThreshold && distLeft <= distRight && distTop > 70 {
            chosenEdge = .leftEdge
        } else if distRight < sideSnapThreshold && distRight < distLeft && distTop > 70 {
            chosenEdge = .rightEdge
        } else {
            chosenEdge = .topNotch
        }

        if chosenEdge.isVertical {
            let fromTop = frame.maxY - mousePoint.y
            let ratio = Double(fromTop / max(1, frame.height))
            settings.sideVerticalRatio = min(0.84, max(0.14, ratio))
            // Keep peeked briefly right after dropping on side so user sees where it landed, then auto-tuck
            isSidePeeked = true
        } else {
            isSidePeeked = false
        }

        settings.dockEdge = chosenEdge
        DispatchQueue.main.async { [weak self] in
            self?.positionCapsule(animated: true)
        }

        if chosenEdge.isVertical && settings.sideAutoHide {
            scheduleSideCollapseCheck(delay: 1.2)
        }
    }

    // MARK: - Positioning & Notch Geometry
    private func targetScreen() -> NSScreen {
        if let current = currentScreen, NSScreen.screens.contains(current) {
            return current
        }
        let resolved = Self.resolvePreferredScreen(strategy: settings.multiScreenStrategy)
        currentScreen = resolved
        return resolved
    }

    private static func resolvePreferredScreen(strategy: MultiScreenStrategy) -> NSScreen {
        switch strategy {
        case .followMouse:
            let mouse = NSEvent.mouseLocation
            if let underMouse = NSScreen.screens.first(where: { $0.frame.contains(mouse) }) {
                return underMouse
            }
            return NSScreen.main ?? NSScreen.screens.first!

        case .mainScreenOnly:
            return NSScreen.main ?? NSScreen.screens.first!
        }
    }

    private func updateNotchMetrics(for screen: NSScreen) {
        let safeTop = screen.safeAreaInsets.top
        let menuBarReserved = screen.frame.maxY - screen.visibleFrame.maxY
        let hasNotch = safeTop > 0
        currentScreenHasNotch = hasNotch

        // Measure exact physical notch width across all MacBook models & macOS HiDPI scaling settings
        if hasNotch,
           let leftArea = screen.auxiliaryTopLeftArea,
           let rightArea = screen.auxiliaryTopRightArea {
            let gap = rightArea.minX - leftArea.maxX
            currentNotchWidth = gap > 60 ? gap + 6 : 190
        } else {
            currentNotchWidth = 190
        }

        // Measure exact vertical menu-bar / notch band height so the capsule never overhangs onto app windows below
        let bandHeight: CGFloat
        if hasNotch {
            bandHeight = menuBarReserved >= 18 ? min(safeTop, menuBarReserved) : safeTop
        } else {
            bandHeight = menuBarReserved >= 18 ? menuBarReserved : 30
        }
        currentNotchHeight = bandHeight
        currentTopCapsuleHeight = min(34, max(22, floor(bandHeight) - 2))
    }

    private func positionCapsule(animated: Bool) {
        let screen = targetScreen()
        updateNotchMetrics(for: screen)
        refreshCapsuleContent()

        capsuleHosting.layoutSubtreeIfNeeded()
        let fitting = capsuleHosting.fittingSize
        let size = NSSize(width: max(18, fitting.width), height: max(12, fitting.height))

        let frame = screen.frame
        let visible = screen.visibleFrame
        let scale = max(1.0, screen.backingScaleFactor)
        let snap: (CGFloat) -> CGFloat = { ($0 * scale).rounded() / scale }
        let isSideEarMode = settings.dockEdge.isVertical && settings.sideAutoHide && !isSidePeeked && !isExpanded && !isDragging

        let origin: NSPoint

        switch settings.dockEdge {
        case .topNotch:
            let topPad: CGFloat = settings.collapsedStyle == .hoverOnly ? 0 : 1
            let bottomShadowPad: CGFloat = settings.collapsedStyle == .hoverOnly ? 0 : 4
            let visualHeight = max(8, size.height - topPad - bottomShadowPad)
            let bandHeight = currentNotchHeight

            if currentScreenHasNotch,
               let leftArea = screen.auxiliaryTopLeftArea,
               let rightArea = screen.auxiliaryTopRightArea {
                // Symmetric dual-wing layout guarantees window midX == physical notch centerX
                let notchCenterX = (leftArea.maxX + rightArea.minX) / 2.0
                let x = snap(notchCenterX - size.width / 2.0)
                // Pixel-align vertically inside [frame.maxY - bandHeight, frame.maxY] with zero overhang below the notch
                let visualBottomY = frame.maxY - bandHeight + (bandHeight - visualHeight) / 2.0
                let y = snap(visualBottomY - bottomShadowPad)
                origin = NSPoint(x: x, y: y)
            } else {
                let x = snap(frame.midX - size.width / 2.0)
                let menuBarReserved = frame.maxY - visible.maxY
                let visualBottomY: CGFloat
                if menuBarReserved >= 18 {
                    visualBottomY = frame.maxY - bandHeight + (bandHeight - visualHeight) / 2.0
                } else {
                    visualBottomY = visible.maxY - visualHeight - 2
                }
                let y = snap(visualBottomY - bottomShadowPad)
                origin = NSPoint(x: x, y: y)
            }

        case .leftEdge:
            // Ear tab sits flush against the physical screen edge; peeked pill sits 3pt off edge
            let x = isSideEarMode ? visible.minX : (visible.minX + 3)
            let centerY = frame.maxY - frame.height * CGFloat(settings.sideVerticalRatio)
            let clampedY = min(visible.maxY - size.height - 12, max(visible.minY + 12, centerY - size.height / 2.0))
            origin = NSPoint(x: x, y: clampedY)

        case .rightEdge:
            let x = isSideEarMode ? (visible.maxX - size.width) : (visible.maxX - size.width - 3)
            let centerY = frame.maxY - frame.height * CGFloat(settings.sideVerticalRatio)
            let clampedY = min(visible.maxY - size.height - 12, max(visible.minY + 12, centerY - size.height / 2.0))
            origin = NSPoint(x: x, y: clampedY)
        }

        let targetRect = NSRect(origin: origin, size: size)
        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.24
                ctx.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                capsulePanel.animator().setFrame(targetRect, display: true)
            }
        } else {
            capsulePanel.setFrame(targetRect, display: true)
        }
    }

    private func positionPopover(animated: Bool) {
        popoverHosting.layoutSubtreeIfNeeded()
        let fitting = popoverHosting.fittingSize
        let size = NSSize(width: max(296, fitting.width), height: max(140, fitting.height))

        let screen = targetScreen()
        let visible = screen.visibleFrame
        let cap = capsulePanel.frame
        let gap: CGFloat = 6

        var origin: NSPoint
        switch settings.dockEdge {
        case .topNotch:
            let centerX: CGFloat
            if currentScreenHasNotch,
               let leftArea = screen.auxiliaryTopLeftArea,
               let rightArea = screen.auxiliaryTopRightArea {
                centerX = (leftArea.maxX + rightArea.minX) / 2.0
            } else {
                centerX = cap.midX
            }
            let x = min(visible.maxX - size.width - 10, max(visible.minX + 10, centerX - size.width / 2.0))
            let y = cap.minY - size.height - gap
            origin = NSPoint(x: x, y: max(visible.minY + 10, y))

        case .leftEdge:
            let x = cap.maxX + gap
            let y = min(visible.maxY - size.height - 10, max(visible.minY + 10, cap.midY - size.height / 2.0))
            origin = NSPoint(x: min(visible.maxX - size.width - 10, x), y: y)

        case .rightEdge:
            let x = cap.minX - size.width - gap
            let y = min(visible.maxY - size.height - 10, max(visible.minY + 10, cap.midY - size.height / 2.0))
            origin = NSPoint(x: max(visible.minX + 10, x), y: y)
        }

        let targetRect = NSRect(origin: origin, size: size)
        if animated {
            NSAnimationContext.runAnimationGroup { ctx in
                ctx.duration = 0.18
                ctx.timingFunction = CAMediaTimingFunction(name: .easeOut)
                popoverPanel.animator().setFrame(targetRect, display: true)
            }
        } else {
            popoverPanel.setFrame(targetRect, display: true)
        }
    }

    // MARK: - Observers
    private func bindSettings() {
        Publishers.CombineLatest3(
            settings.$collapsedStyle,
            settings.$dockEdge,
            settings.$sideAutoHide
        )
        .dropFirst()
        .receive(on: RunLoop.main)
        .sink { [weak self] _, _, _ in
            guard let self = self else { return }
            // Keep whichever screen the user manually dragged onto
            self.positionCapsule(animated: true)
            if self.isExpanded {
                self.positionPopover(animated: true)
            }
        }
        .store(in: &cancellables)

        settings.$multiScreenStrategy
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] strategy in
                guard let self = self else { return }
                self.currentScreen = Self.resolvePreferredScreen(strategy: strategy)
                self.positionCapsule(animated: true)
                if self.isExpanded {
                    self.positionPopover(animated: true)
                }
            }
            .store(in: &cancellables)

        settings.$enabledProviders
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] enabled in
                guard let self = self else { return }
                if case .detail(let p) = self.activeTab, !enabled.contains(p) {
                    self.activeTab = .overview
                }
                self.positionCapsule(animated: true)
                if self.isExpanded {
                    self.refreshPopoverContent()
                    self.positionPopover(animated: true)
                }
            }
            .store(in: &cancellables)

        settings.$providerOrder
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self else { return }
                DispatchQueue.main.async {
                    self.positionCapsule(animated: false)
                }
            }
            .store(in: &cancellables)

        updates.$availableVersion
            .removeDuplicates()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                DispatchQueue.main.async {
                    guard let self, self.isExpanded else { return }
                    self.positionPopover(animated: false)
                }
            }
            .store(in: &cancellables)

        monitor.$snapshots
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self, !self.isDragging else { return }
                // Wait one runloop tick so SwiftUI commits updated text widths before measuring fittingSize
                DispatchQueue.main.async {
                    guard !self.isDragging else { return }
                    self.positionCapsule(animated: false)
                    if self.isExpanded {
                        self.positionPopover(animated: false)
                    }
                }
            }
            .store(in: &cancellables)

        // When a quota reset/refill happens while tucked on a side edge, briefly peek out to show the refill animation
        monitor.$latestRefillEvent
            .compactMap { $0 }
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                guard let self = self,
                      self.settings.dockEdge.isVertical,
                      self.settings.sideAutoHide,
                      !self.isDragging
                else { return }
                if !self.isSidePeeked {
                    self.isSidePeeked = true
                    DispatchQueue.main.async {
                        self.positionCapsule(animated: true)
                    }
                }
                self.scheduleSideCollapseCheck(delay: 3.2)
            }
            .store(in: &cancellables)

        settings.$hideInFullScreen
            .dropFirst()
            .receive(on: RunLoop.main)
            .sink { [weak self] _ in
                self?.applyPanelCollectionBehavior()
                self?.updateFullScreenAutoHide()
            }
            .store(in: &cancellables)

        // Lightweight mouse-screen follower + fullscreen auto-hide check
        screenFollowTimer = Timer.scheduledTimer(withTimeInterval: 0.7, repeats: true) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, !self.isDragging else { return }

                if self.settings.multiScreenStrategy == .followMouse && !self.isExpanded {
                    let mouse = NSEvent.mouseLocation
                    if let hoveredScreen = NSScreen.screens.first(where: { $0.frame.contains(mouse) }),
                       hoveredScreen != self.currentScreen {
                        self.currentScreen = hoveredScreen
                        self.isSidePeeked = false
                        self.positionCapsule(animated: true)
                    }
                }
                self.updateFullScreenAutoHide()
            }
        }
    }

    private func observeScreenChanges() {
        NotificationCenter.default.addObserver(
            forName: NSApplication.didChangeScreenParametersNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                guard let self = self else { return }
                self.currentScreen = Self.resolvePreferredScreen(strategy: self.settings.multiScreenStrategy)
                self.positionCapsule(animated: false)
                if self.isExpanded {
                    self.positionPopover(animated: false)
                }
                self.updateFullScreenAutoHide()
            }
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.activeSpaceDidChangeNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.updateFullScreenAutoHide()
            }
        }

        NSWorkspace.shared.notificationCenter.addObserver(
            forName: NSWorkspace.didActivateApplicationNotification,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            Task { @MainActor in
                self?.updateFullScreenAutoHide()
            }
        }

        // Recover visibility cleanly after Mac sleep / lid-open / display wake
        for wakeName in [NSWorkspace.didWakeNotification, NSWorkspace.screensDidWakeNotification] {
            NSWorkspace.shared.notificationCenter.addObserver(
                forName: wakeName,
                object: nil,
                queue: .main
            ) { [weak self] _ in
                DispatchQueue.main.asyncAfter(deadline: .now() + 0.6) {
                    Task { @MainActor in
                        guard let self = self else { return }
                        self.currentScreen = Self.resolvePreferredScreen(strategy: self.settings.multiScreenStrategy)
                        self.isAutoHiddenForFullScreen = false
                        self.applyVisibilityState(animated: false)
                        self.updateFullScreenAutoHide()
                        Task { await self.monitor.refreshAll(forceLive: false) }
                    }
                }
            }
        }
    }

    private func installEventMonitors() {
        globalClickMonitor = NSEvent.addGlobalMonitorForEvents(matching: [.leftMouseDown, .rightMouseDown]) { [weak self] _ in
            Task { @MainActor in
                guard let self = self, self.isExpanded else { return }
                let loc = NSEvent.mouseLocation
                if !self.popoverPanel.frame.contains(loc) && !self.capsulePanel.frame.contains(loc) {
                    self.closePopover()
                }
            }
        }

        localKeyMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            if event.keyCode == 53, self?.isExpanded == true {
                self?.closePopover()
                return nil
            }
            return event
        }
    }
}

private struct CapsulePanelHostView: View {
    @ObservedObject var controller: DockedWindowController
    @ObservedObject var monitor: QuotaMonitor
    @ObservedObject var settings: AppSettings

    var body: some View {
        CollapsedDockView(
            monitor: monitor,
            updates: controller.updates,
            settings: settings,
            dockEdge: settings.dockEdge,
            hasPhysicalNotch: controller.currentScreenHasNotch,
            notchGapWidth: controller.currentNotchWidth,
            topCapsuleHeight: controller.currentTopCapsuleHeight,
            isExpanded: controller.isExpanded,
            isSidePeeked: controller.isSidePeeked,
            activeTab: controller.activeTab,
            isDragging: controller.isDragging,
            onSelectProvider: { controller.toggleProviderDetail($0) },
            onToggleOverview: { controller.toggleOverview() },
            onHoverChanged: { controller.handleHostHover($0) },
            onDragChanged: { controller.handleHostDragChanged($0) },
            onDragEnded: { controller.handleHostDragEnded($0) }
        )
        .environment(\.colorScheme, .dark)
    }
}

private struct PopoverPanelHostView: View {
    @ObservedObject var controller: DockedWindowController
    @ObservedObject var monitor: QuotaMonitor
    @ObservedObject var settings: AppSettings

    var body: some View {
        ExpandedPopoverView(
            monitor: monitor,
            updates: controller.updates,
            settings: settings,
            activeTab: Binding(
                get: { controller.activeTab },
                set: { newVal in
                    controller.activeTab = newVal
                    controller.handleHostTabChanged()
                }
            ),
            showSettings: Binding(
                get: { controller.showSettings },
                set: { newVal in
                    controller.showSettings = newVal
                    controller.handleHostTabChanged()
                }
            ),
            revealToken: controller.popoverRevealToken,
            onClose: { controller.closePopover() },
            onSelectDockEdge: { controller.moveToDockEdge($0) }
        )
    }
}
