import AppKit
import SwiftUI

private struct ProviderSlotFrameKey: PreferenceKey {
    static var defaultValue: [ProviderID: CGRect] = [:]
    static func reduce(value: inout [ProviderID: CGRect], nextValue: () -> [ProviderID: CGRect]) {
        value.merge(nextValue()) { _, new in new }
    }
}

/// Synchronous SwiftUI Layout for physical MacBook notch dual-wing alignment:
/// Measures left & right wings in a single layout pass, gives both equal outer slots = max(leftW, rightW),
/// right-aligns leftWing flush against the notch and left-aligns rightWing flush against the notch.
/// Guarantees zero clipping and exact window midX == notch centerX on every update.
private struct SymmetricNotchLayout: Layout {
    let notchGapWidth: CGFloat

    func sizeThatFits(proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) -> CGSize {
        guard subviews.count == 2 else { return .zero }
        let leftSize = subviews[0].sizeThatFits(.unspecified)
        let rightSize = subviews[1].sizeThatFits(.unspecified)
        let wingWidth = max(leftSize.width, rightSize.width)
        let height = max(leftSize.height, rightSize.height)
        return CGSize(width: wingWidth * 2 + notchGapWidth, height: height)
    }

    func placeSubviews(in bounds: CGRect, proposal: ProposedViewSize, subviews: Subviews, cache: inout ()) {
        guard subviews.count == 2 else { return }
        let leftSize = subviews[0].sizeThatFits(.unspecified)
        let rightSize = subviews[1].sizeThatFits(.unspecified)
        let notchLeftX = bounds.midX - notchGapWidth / 2.0
        let notchRightX = bounds.midX + notchGapWidth / 2.0

        subviews[0].place(
            at: CGPoint(x: notchLeftX - leftSize.width, y: bounds.midY - leftSize.height / 2.0),
            anchor: .topLeading,
            proposal: ProposedViewSize(leftSize)
        )
        subviews[1].place(
            at: CGPoint(x: notchRightX, y: bounds.midY - rightSize.height / 2.0),
            anchor: .topLeading,
            proposal: ProposedViewSize(rightSize)
        )
    }
}

struct CollapsedDockView: View {
    @Environment(\.colorScheme) private var colorScheme
    @ObservedObject var monitor: QuotaMonitor
    @ObservedObject var updates: AppUpdateManager
    @ObservedObject var settings: AppSettings

    let dockEdge: DockEdge
    let hasPhysicalNotch: Bool
    let notchGapWidth: CGFloat
    let topCapsuleHeight: CGFloat
    let isExpanded: Bool
    let isSidePeeked: Bool
    let activeTab: PopoverTab
    let isDragging: Bool

    let onSelectProvider: (ProviderID) -> Void
    let onToggleOverview: () -> Void
    let onHoverChanged: (Bool) -> Void
    let onDragChanged: (CGPoint) -> Void
    let onDragEnded: (CGPoint) -> Void

    @State private var slotFrames: [ProviderID: CGRect] = [:]
    @State private var reorderingProvider: ProviderID? = nil

    private var providers: [ProviderID] {
        monitor.visibleProviders
    }

    var body: some View {
        Group {
            if dockEdge.isVertical {
                if settings.sideAutoHide && !isSidePeeked && !isExpanded && !isDragging && reorderingProvider == nil {
                    sideCurvedEarTab
                } else {
                    verticalSidePillLayout
                }
            } else if settings.collapsedStyle == .hoverOnly && !isExpanded && !isDragging && reorderingProvider == nil {
                topHoverTriggerStrip
            } else if hasPhysicalNotch {
                dualWingNotchLayout
            } else {
                horizontalPillLayout
            }
        }
        .coordinateSpace(name: "collapsedDockSpace")
        .onPreferenceChange(ProviderSlotFrameKey.self) { frames in
            slotFrames = frames
        }
        .animation(.spring(response: 0.26, dampingFraction: 0.80), value: providers)
        .onHover { hovering in
            onHoverChanged(hovering)
        }
        .background(
            DragCaptureOverlay(
                slotFrames: slotFrames,
                onDragChanged: onDragChanged,
                onDragEnded: onDragEnded,
                onReorderStarted: { provider in
                    NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
                    NSCursor.closedHand.set()
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.78)) {
                        reorderingProvider = provider
                    }
                },
                onReorderMoved: { provider, localSwiftUIPoint in
                    handleReorderMove(provider: provider, point: localSwiftUIPoint)
                },
                onReorderEnded: {
                    NSHapticFeedbackManager.defaultPerformer.perform(.generic, performanceTime: .now)
                    NSCursor.arrow.set()
                    withAnimation(.spring(response: 0.22, dampingFraction: 0.82)) {
                        reorderingProvider = nil
                    }
                }
            )
        )
    }

    private func handleReorderMove(provider: ProviderID, point: CGPoint) {
        let ordered = providers
        guard ordered.count > 1, let currentIdx = ordered.firstIndex(of: provider) else { return }

        // Find the visible slot whose center is closest to the cursor
        var closestIdx = currentIdx
        var bestDist = CGFloat.greatestFiniteMagnitude
        for (idx, p) in ordered.enumerated() {
            guard let rect = slotFrames[p] else { continue }
            let center = CGPoint(x: rect.midX, y: rect.midY)
            let dist = dockEdge.isVertical
                ? abs(point.y - center.y)
                : hypot(point.x - center.x, (point.y - center.y) * 0.4)
            if dist < bestDist {
                bestDist = dist
                closestIdx = idx
            }
        }

        if closestIdx != currentIdx {
            NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .now)
            withAnimation(.spring(response: 0.24, dampingFraction: 0.80)) {
                settings.moveVisibleProvider(provider, toVisibleIndex: closestIdx)
            }
        }
    }

    @ViewBuilder
    private var updateBadge: some View {
        if let version = updates.availableVersion {
            Button(action: onToggleOverview) {
                Image(systemName: "arrow.up")
                    .font(.system(size: 5.5, weight: .heavy))
                    .foregroundStyle(.white)
                    .frame(width: 9, height: 9)
                    .background(Circle().fill(Color(red: 0.12, green: 0.52, blue: 0.98)))
                    .overlay(Circle().strokeBorder(.white.opacity(0.8), lineWidth: 0.5))
                    .padding(2)
                    .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            .help("Token Master v\(version) 可更新")
            .accessibilityLabel("有软件更新 v\(version)")
            .padding(.trailing, 1)
        }
    }

    // MARK: - 1. Side Docked Idle State: Sleek Curved Frosted Ear Tab
    private var sideCurvedEarTab: some View {
        let isLeft = (dockEdge == .leftEdge)
        let shape = UnevenRoundedRectangle(
            topLeadingRadius: isLeft ? 0 : 13,
            bottomLeadingRadius: isLeft ? 0 : 13,
            bottomTrailingRadius: isLeft ? 13 : 0,
            topTrailingRadius: isLeft ? 13 : 0,
            style: .continuous
        )

        return ZStack {
            VisualEffectBlur(material: .popover, blendingMode: .behindWindow, state: .active)
            (colorScheme == .dark ? Color.white.opacity(0.08) : Color.white.opacity(0.36))

            HStack(spacing: 3) {
                if !isLeft {
                    Capsule()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.30 : 0.20))
                        .frame(width: 2, height: 18)
                }

                VStack(spacing: 5) {
                    ForEach(providers) { p in
                        let snap = monitor.snapshot(for: p)
                        let urgency = monitor.lowQuotaUrgency(snap)
                        let low = urgency > 0
                        Circle()
                            .fill(ProviderThemePalette.accentColor(for: p, isLowQuota: low, batteryDetail: snap.batteryDetail))
                            .frame(width: 5, height: 5)
                            .shadow(
                                color: ProviderThemePalette.accentColor(for: p, isLowQuota: low, batteryDetail: snap.batteryDetail).opacity(low ? 0.95 : 0.45),
                                radius: low ? 3.5 : 1.5
                            )
                            .urgentBreathing(urgency)
                    }
                }

                if isLeft {
                    Capsule()
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.30 : 0.20))
                        .frame(width: 2, height: 18)
                }
            }
            .padding(.horizontal, 2)
        }
        .frame(width: 15, height: max(54, CGFloat(providers.count) * 14 + 24))
        .clipShape(shape)
        .overlay(
            shape.strokeBorder(
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color.white.opacity(0.28), Color.white.opacity(0.08)]
                        : [Color.white.opacity(0.92), Color.black.opacity(0.10)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.9
            )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.38 : 0.16),
            radius: 8,
            x: isLeft ? 2 : -2,
            y: 3
        )
        .contentShape(Rectangle())
        .onTapGesture { onToggleOverview() }
        .pointingHandCursor()
        .overlay(alignment: .topTrailing) { updateBadge }
        .padding(.vertical, 4)
        .padding(isLeft ? .trailing : .leading, 4)
    }

    // MARK: - 2. Side Docked Hover Peek: Compact Pill with Large Rings & Large Logos
    private var verticalSidePillLayout: some View {
        let isLeft = (dockEdge == .leftEdge)
        let cornerShape = UnevenRoundedRectangle(
            topLeadingRadius: isLeft ? 10 : 18,
            bottomLeadingRadius: isLeft ? 10 : 18,
            bottomTrailingRadius: isLeft ? 18 : 10,
            topTrailingRadius: isLeft ? 18 : 10,
            style: .continuous
        )

        return VStack(spacing: 6) {
            ForEach(providers) { provider in
                verticalRingItem(for: provider)
            }
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
        .frame(width: 58)
        .background(
            ZStack {
                VisualEffectBlur(material: .popover, blendingMode: .behindWindow, state: .active)
                (colorScheme == .dark ? Color.white.opacity(0.05) : Color.white.opacity(0.30))
            }
            .clipShape(cornerShape)
        )
        .overlay(
            cornerShape.strokeBorder(
                LinearGradient(
                    colors: colorScheme == .dark
                        ? [Color.white.opacity(0.24), Color.white.opacity(0.08)]
                        : [Color.white.opacity(0.88), Color.black.opacity(0.08)],
                    startPoint: .topLeading,
                    endPoint: .bottomTrailing
                ),
                lineWidth: 0.9
            )
        )
        .shadow(
            color: Color.black.opacity(colorScheme == .dark ? 0.42 : 0.16),
            radius: 14,
            x: isLeft ? 4 : -4,
            y: 6
        )
        .contentShape(Rectangle())
        .onTapGesture { onToggleOverview() }
        .overlay(alignment: .topTrailing) { updateBadge }
        .padding(.vertical, 4)
        .padding(.horizontal, 3)
    }

    private func verticalRingItem(for provider: ProviderID) -> some View {
        let snap = monitor.snapshot(for: provider)
        let urgency = monitor.lowQuotaUrgency(snap)
        let low = urgency > 0
        let selected = isExpanded && activeTab == .detail(provider)
        let isReordering = (reorderingProvider == provider)
        let refill = monitor.activeRefillEvents[provider]

        return Button {
            onSelectProvider(provider)
        } label: {
            VStack(spacing: 2) {
                ActivityRingView(
                    provider: provider,
                    fraction: snap.primaryRemainingFraction,
                    isLowQuota: low,
                    lowQuotaUrgency: urgency,
                    diameter: 38,
                    lineWidth: 4.3,
                    showLogoInside: true,
                    refillEvent: refill,
                    batteryDetail: snap.batteryDetail
                )

                Text(refill != nil ? refill!.message : snap.primaryValueText)
                    .font(.system(size: refill != nil ? 9.5 : 10.5, weight: .bold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(refill != nil ? ProviderThemePalette.accentColor(for: provider, isLowQuota: false, batteryDetail: snap.batteryDetail) : (low ? Color.red : .primary))
                    .urgentBreathing(urgency)
                    .lineLimit(1)

                if settings.collapsedStyle == .twoLine, snap.provider != .deepseek, snap.primaryTimeText != "--" {
                    Text(snap.primaryTimeText)
                        .font(.system(size: 8.5, weight: .medium, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(low ? Color.red.opacity(0.9) : .secondary)
                        .urgentBreathing(urgency)
                        .lineLimit(1)
                }
            }
            .frame(maxWidth: .infinity)
            .padding(.vertical, 3)
            .background(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .fill(
                        isReordering
                            ? Color.accentColor.opacity(colorScheme == .dark ? 0.22 : 0.14)
                            : (selected ? Color.primary.opacity(colorScheme == .dark ? 0.16 : 0.09) : Color.clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 11, style: .continuous)
                    .strokeBorder(isReordering ? Color.white.opacity(0.65) : Color.clear, lineWidth: 1)
            )
            .scaleEffect(isReordering ? 1.10 : 1.0)
            .shadow(color: isReordering ? Color.black.opacity(0.25) : .clear, radius: 6, y: 3)
            .contentShape(Rectangle())
            .background(
                GeometryReader { geo in
                    Color.clear.preference(
                        key: ProviderSlotFrameKey.self,
                        value: [provider: geo.frame(in: .named("collapsedDockSpace"))]
                    )
                }
            )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help("\(provider.displayName) · 点击看详情 · 长按可拖动排序 · 直接拖动可换边")
    }

    // MARK: - 3. MacBook Physical Notch Dual-Wing Layout (Synchronous Layout -> zero clipping, exact notch centering)
    private var dualWingNotchLayout: some View {
        let splitCount = providers.count >= 4 ? 2 : 1
        let leftProviders = Array(providers.prefix(splitCount))
        let rightProviders = Array(providers.dropFirst(splitCount))
        let capsuleH = topCapsuleHeight
        let cornerR = min(13, capsuleH * 0.42)
        let dividerH = max(12, capsuleH * 0.48)

        return SymmetricNotchLayout(notchGapWidth: max(110, notchGapWidth)) {
            // Subview 0: Left Wing (flush against left side of physical notch)
            HStack(spacing: 5) {
                ForEach(Array(leftProviders.enumerated()), id: \.element.id) { idx, p in
                    if idx > 0 {
                        Divider()
                            .frame(height: dividerH)
                            .opacity(0.26)
                    }
                    ringButton(for: p, compact: false)
                }
            }
            .fixedSize()
            .padding(.horizontal, 6)
            .frame(height: capsuleH)
            .frostedGlass(cornerRadius: cornerR, material: .popover, shadowRadius: 3, shadowY: 1)
            .contentShape(Rectangle())
            .onTapGesture { onToggleOverview() }
            .pointingHandCursor()

            .overlay(alignment: .topTrailing) { if rightProviders.isEmpty { updateBadge } }

            // Subview 1: Right Wing (flush against right side of physical notch)
            Group {
                if !rightProviders.isEmpty {
                    HStack(spacing: 5) {
                        ForEach(Array(rightProviders.enumerated()), id: \.element.id) { idx, p in
                            if idx > 0 {
                                Divider()
                                    .frame(height: dividerH)
                                    .opacity(0.26)
                            }
                            ringButton(for: p, compact: false)
                        }
                    }
                    .fixedSize()
                    .padding(.horizontal, 6)
                    .frame(height: capsuleH)
                    .frostedGlass(cornerRadius: cornerR, material: .popover, shadowRadius: 3, shadowY: 1)
                    .contentShape(Rectangle())
                    .onTapGesture { onToggleOverview() }
                    .overlay(alignment: .topTrailing) { updateBadge }
                } else {
                    Color.clear.frame(width: 1, height: capsuleH)
                }
            }
        }
        .padding(.horizontal, 6)
        .padding(.top, 1)
        .padding(.bottom, 4)
    }

    // MARK: - 4. External Monitor Centered Horizontal Frosted Pill
    private var horizontalPillLayout: some View {
        let capsuleH = topCapsuleHeight
        let cornerR = min(15, capsuleH * 0.46)
        let dividerH = max(12, capsuleH * 0.48)

        return HStack(spacing: 6) {
            ForEach(Array(providers.enumerated()), id: \.element.id) { idx, p in
                if idx > 0 {
                    Rectangle()
                        .fill(Color.primary.opacity(0.14))
                        .frame(width: 0.75, height: dividerH)
                }
                ringButton(for: p, compact: false)
            }
        }
        .padding(.horizontal, 8)
        .frame(height: capsuleH)
        .frostedGlass(cornerRadius: cornerR, material: .popover, shadowRadius: 3, shadowY: 1)
        .contentShape(Rectangle())
        .onTapGesture { onToggleOverview() }
        .overlay(alignment: .topTrailing) { updateBadge }
        .padding(.horizontal, 6)
        .padding(.top, 1)
        .padding(.bottom, 4)
    }

    // MARK: - 5. Top Pure Hidden Hover Trigger Strip
    private var topHoverTriggerStrip: some View {
        Capsule()
            .fill(
                monitor.hasAnyLowQuota
                    ? Color.red.opacity(0.85)
                    : Color.primary.opacity(colorScheme == .dark ? 0.35 : 0.22)
            )
            .urgentBreathing(monitor.maxLowQuotaUrgency)
            .frame(width: 72, height: 4)
            .overlay(alignment: .trailing) {
                if updates.availableVersion != nil {
                    Circle().fill(Color.blue).frame(width: 5, height: 5)
                }
            }
            .padding(.vertical, 4)
            .padding(.horizontal, 20)
            .contentShape(Rectangle())
            .onTapGesture { onToggleOverview() }
            .pointingHandCursor()
    }

    // MARK: - Horizontal Ring Item
    private func ringButton(for provider: ProviderID, compact: Bool) -> some View {
        let snap = monitor.snapshot(for: provider)
        let urgency = monitor.lowQuotaUrgency(snap)
        let low = urgency > 0
        let selected = isExpanded && activeTab == .detail(provider)
        let isReordering = (reorderingProvider == provider)
        let refill = monitor.activeRefillEvents[provider]

        let ringDiameter = min(23, max(16, topCapsuleHeight - 8))
        let ringLineWidth = max(2.8, ringDiameter * 0.16)
        let valueFontSize: CGFloat = topCapsuleHeight <= 25 ? 8.8 : (topCapsuleHeight <= 30 ? 9.6 : 10.0)
        let timeFontSize: CGFloat = topCapsuleHeight <= 25 ? 7.0 : (topCapsuleHeight <= 30 ? 7.6 : 8.0)

        return Button {
            onSelectProvider(provider)
        } label: {
            HStack(spacing: 4) {
                ActivityRingView(
                    provider: provider,
                    fraction: snap.primaryRemainingFraction,
                    isLowQuota: low,
                    lowQuotaUrgency: urgency,
                    diameter: ringDiameter,
                    lineWidth: ringLineWidth,
                    showLogoInside: false,
                    refillEvent: refill,
                    batteryDetail: snap.batteryDetail
                )

                if settings.collapsedStyle == .twoLine && !compact && provider != .deepseek {
                    VStack(alignment: .leading, spacing: -1) {
                        Text(snap.primaryValueText)
                            .font(.system(size: valueFontSize, weight: .bold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(low ? Color.red : .primary)
                            .urgentBreathing(urgency)
                            .lineLimit(1)

                        Text(refill?.message ?? snap.primaryTimeText)
                            .font(.system(size: timeFontSize, weight: .medium, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(refill != nil ? ProviderThemePalette.accentColor(for: provider, isLowQuota: false, batteryDetail: snap.batteryDetail) : (low ? Color.red.opacity(0.9) : .secondary))
                            .urgentBreathing(urgency)
                            .lineLimit(1)
                    }
                } else {
                    Text(low && snap.primaryResetDate != nil ? snap.primaryTimeText : snap.primaryValueText)
                        .font(.system(size: valueFontSize + 0.4, weight: .bold, design: .rounded))
                        .monospacedDigit()
                        .foregroundStyle(low ? Color.red : .primary)
                        .urgentBreathing(urgency)
                        .lineLimit(1)
                }
            }
            .padding(.horizontal, 2)
            .padding(.vertical, 2)
            .background(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .fill(
                        isReordering
                            ? Color.accentColor.opacity(colorScheme == .dark ? 0.26 : 0.16)
                            : (selected ? Color.primary.opacity(colorScheme == .dark ? 0.14 : 0.08) : Color.clear)
                    )
            )
            .overlay(
                RoundedRectangle(cornerRadius: 7, style: .continuous)
                    .strokeBorder(isReordering ? Color.white.opacity(0.75) : Color.clear, lineWidth: 0.9)
            )
            .scaleEffect(isReordering ? 1.12 : 1.0)
            .contentShape(Rectangle())
            .background(
                GeometryReader { geo in
                    Color.clear.preference(
                        key: ProviderSlotFrameKey.self,
                        value: [provider: geo.frame(in: .named("collapsedDockSpace"))]
                    )
                }
            )
        }
        .buttonStyle(.plain)
        .pointingHandCursor()
        .help("\(provider.displayName) · 点击看详情 · 长按圆环可拖动调顺序 · 直接拖动可换边")
    }
}

/// Unified AppKit pointer gesture arbiter:
/// - Quick tap -> passes through to SwiftUI Button (opens detail popover)
/// - Immediate drag (> 6pt before 0.42s) -> drags whole capsule to dock on top / left / right edge
/// - Long-press on a ring (>= 0.42s) then drag -> reorders providers in place with haptic feedback
struct DragCaptureOverlay: NSViewRepresentable {
    let slotFrames: [ProviderID: CGRect]
    let onDragChanged: (CGPoint) -> Void
    let onDragEnded: (CGPoint) -> Void
    let onReorderStarted: (ProviderID) -> Void
    let onReorderMoved: (ProviderID, CGPoint) -> Void
    let onReorderEnded: () -> Void

    func makeNSView(context: Context) -> DragMonitorNSView {
        let v = DragMonitorNSView()
        updateNSView(v, context: context)
        return v
    }

    func updateNSView(_ nsView: DragMonitorNSView, context: Context) {
        nsView.slotFrames = slotFrames
        nsView.onDragChanged = onDragChanged
        nsView.onDragEnded = onDragEnded
        nsView.onReorderStarted = onReorderStarted
        nsView.onReorderMoved = onReorderMoved
        nsView.onReorderEnded = onReorderEnded
    }
}

final class DragMonitorNSView: NSView {
    var slotFrames: [ProviderID: CGRect] = [:]
    var onDragChanged: ((CGPoint) -> Void)?
    var onDragEnded: ((CGPoint) -> Void)?
    var onReorderStarted: ((ProviderID) -> Void)?
    var onReorderMoved: ((ProviderID, CGPoint) -> Void)?
    var onReorderEnded: (() -> Void)?

    private var downMonitor: Any?
    private var dragMonitor: Any?
    private var upMonitor: Any?

    private var dragOriginScreen: CGPoint?
    private var isWindowDragging = false
    private var activeReorderProvider: ProviderID?
    private var longPressWorkItem: DispatchWorkItem?

    private func swiftUIPoint(from windowLocation: NSPoint) -> CGPoint {
        let local = convert(windowLocation, from: nil)
        // NSView default coordinates are bottom-left origin; SwiftUI coordinateSpace is top-left origin
        return CGPoint(x: local.x, y: bounds.height - local.y)
    }

    private func hitProvider(at windowLocation: NSPoint) -> ProviderID? {
        let pt = swiftUIPoint(from: windowLocation)
        for (provider, rect) in slotFrames {
            if rect.insetBy(dx: -3, dy: -3).contains(pt) {
                return provider
            }
        }
        return nil
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        teardownMonitors()
        guard window != nil else { return }

        downMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDown) { [weak self] event in
            guard let self = self, let win = self.window, event.window === win else { return event }
            let locInView = self.convert(event.locationInWindow, from: nil)
            self.cancelLongPress()
            if self.bounds.contains(locInView) {
                self.dragOriginScreen = NSEvent.mouseLocation
                self.isWindowDragging = false
                self.activeReorderProvider = nil

                if let hit = self.hitProvider(at: event.locationInWindow) {
                    let work = DispatchWorkItem { [weak self] in
                        guard let self = self, self.dragOriginScreen != nil, !self.isWindowDragging else { return }
                        self.activeReorderProvider = hit
                        self.onReorderStarted?(hit)
                    }
                    self.longPressWorkItem = work
                    DispatchQueue.main.asyncAfter(deadline: .now() + 0.42, execute: work)
                }
            } else {
                self.dragOriginScreen = nil
            }
            return event
        }

        dragMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseDragged) { [weak self] event in
            guard let self = self, let origin = self.dragOriginScreen else { return event }

            // Reorder drag mode
            if let reordering = self.activeReorderProvider {
                let pt = self.swiftUIPoint(from: event.locationInWindow)
                self.onReorderMoved?(reordering, pt)
                return nil
            }

            // Immediate drag (> 6pt before long press fires) -> drag whole capsule to change dock edge
            let current = NSEvent.mouseLocation
            let dist = hypot(current.x - origin.x, current.y - origin.y)
            if !self.isWindowDragging && dist > 6 {
                self.cancelLongPress()
                self.isWindowDragging = true
            }
            if self.isWindowDragging {
                self.onDragChanged?(current)
                return nil
            }
            return event
        }

        upMonitor = NSEvent.addLocalMonitorForEvents(matching: .leftMouseUp) { [weak self] event in
            guard let self = self else { return event }
            self.cancelLongPress()

            let wasReordering = (self.activeReorderProvider != nil)
            let wasWindowDragging = self.isWindowDragging

            self.dragOriginScreen = nil
            self.isWindowDragging = false
            self.activeReorderProvider = nil

            if wasReordering {
                self.onReorderEnded?()
                return nil
            }
            if wasWindowDragging {
                self.onDragEnded?(NSEvent.mouseLocation)
                return nil
            }
            return event
        }
    }

    private func cancelLongPress() {
        longPressWorkItem?.cancel()
        longPressWorkItem = nil
    }

    private func teardownMonitors() {
        cancelLongPress()
        if let m = downMonitor { NSEvent.removeMonitor(m); downMonitor = nil }
        if let m = dragMonitor { NSEvent.removeMonitor(m); dragMonitor = nil }
        if let m = upMonitor { NSEvent.removeMonitor(m); upMonitor = nil }
    }

    deinit {
        teardownMonitors()
    }
}
