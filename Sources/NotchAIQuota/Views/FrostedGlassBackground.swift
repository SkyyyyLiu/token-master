import AppKit
import SwiftUI

struct VisualEffectBlur: NSViewRepresentable {
    var material: NSVisualEffectView.Material = .popover
    var blendingMode: NSVisualEffectView.BlendingMode = .behindWindow
    var state: NSVisualEffectView.State = .active
    var emphasized: Bool = false
    var cornerRadius: CGFloat = 0

    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = material
        view.blendingMode = blendingMode
        view.state = state
        view.isEmphasized = emphasized
        view.wantsLayer = true
        view.layer?.cornerCurve = .continuous
        view.layer?.cornerRadius = cornerRadius
        view.layer?.masksToBounds = cornerRadius > 0
        return view
    }

    func updateNSView(_ nsView: NSVisualEffectView, context: Context) {
        nsView.material = material
        nsView.blendingMode = blendingMode
        nsView.state = state
        nsView.isEmphasized = emphasized
        nsView.wantsLayer = true
        nsView.layer?.cornerCurve = .continuous
        nsView.layer?.cornerRadius = cornerRadius
        nsView.layer?.masksToBounds = cornerRadius > 0
    }
}

struct FrostedSurfaceModifier: ViewModifier {
    @Environment(\.colorScheme) private var colorScheme
    var cornerRadius: CGFloat
    var material: NSVisualEffectView.Material = .popover
    var tintColor: Color? = nil
    var shadowRadius: CGFloat = 18
    var shadowY: CGFloat = 8

    func body(content: Content) -> some View {
        content
            .background(
                ZStack {
                    VisualEffectBlur(
                        material: material,
                        blendingMode: .behindWindow,
                        state: .active,
                        cornerRadius: cornerRadius
                    )
                    if let tint = tintColor {
                        tint
                    } else {
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.white.opacity(0.08), Color.white.opacity(0.02)]
                                : [Color.white.opacity(0.32), Color.white.opacity(0.14)],
                            startPoint: .top,
                            endPoint: .bottom
                        )
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: cornerRadius, style: .continuous))
            )
            .overlay(
                RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
                    .strokeBorder(
                        LinearGradient(
                            colors: colorScheme == .dark
                                ? [Color.white.opacity(0.32), Color.white.opacity(0.08), Color.white.opacity(0.14)]
                                : [Color.white.opacity(0.95), Color.white.opacity(0.35), Color.black.opacity(0.09)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.9
                    )
            )
            .shadow(
                color: shadowRadius > 0 ? Color.black.opacity(colorScheme == .dark ? 0.38 : 0.14) : .clear,
                radius: shadowRadius,
                x: 0,
                y: shadowY
            )
    }
}

extension View {
    func frostedGlass(
        cornerRadius: CGFloat = 20,
        material: NSVisualEffectView.Material = .popover,
        tint: Color? = nil,
        shadowRadius: CGFloat = 18,
        shadowY: CGFloat = 8
    ) -> some View {
        modifier(FrostedSurfaceModifier(
            cornerRadius: cornerRadius,
            material: material,
            tintColor: tint,
            shadowRadius: shadowRadius,
            shadowY: shadowY
        ))
    }

    /// Shows the pointing-hand cursor on hover, working reliably even inside non-activating floating NSPanels
    func pointingHandCursor(_ enabled: Bool = true) -> some View {
        overlay(
            Group {
                if enabled {
                    PointingHandCursorArea()
                }
            }
        )
    }
}

private struct PointingHandCursorArea: NSViewRepresentable {
    func makeNSView(context: Context) -> CursorTrackingNSView {
        CursorTrackingNSView()
    }

    func updateNSView(_ nsView: CursorTrackingNSView, context: Context) {}
}

private final class CursorTrackingNSView: NSView {
    private var trackingArea: NSTrackingArea?
    private var isPointerInside = false

    override func hitTest(_ point: NSPoint) -> NSView? {
        // Transparent to clicks/drags so SwiftUI buttons & DragMonitor receive all events untouched
        nil
    }

    override func updateTrackingAreas() {
        super.updateTrackingAreas()
        if let existing = trackingArea {
            removeTrackingArea(existing)
        }
        let area = NSTrackingArea(
            rect: .zero,
            options: [.mouseEnteredAndExited, .cursorUpdate, .activeAlways, .inVisibleRect],
            owner: self,
            userInfo: nil
        )
        addTrackingArea(area)
        trackingArea = area
    }

    override func mouseEntered(with event: NSEvent) {
        isPointerInside = true
        NSCursor.pointingHand.set()
    }

    override func cursorUpdate(with event: NSEvent) {
        if isPointerInside {
            NSCursor.pointingHand.set()
        }
    }

    override func mouseExited(with event: NSEvent) {
        isPointerInside = false
        NSCursor.arrow.set()
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        super.viewWillMove(toWindow: newWindow)
        if newWindow == nil && isPointerInside {
            isPointerInside = false
            NSCursor.arrow.set()
        }
    }
}

/// Apple Liquid Glass translucent pill / button fill with specular top-edge refraction highlight
struct LiquidGlassCapsuleBackground: View {
    @Environment(\.colorScheme) private var colorScheme
    var isProminent: Bool = false

    var body: some View {
        Capsule()
            .fill(
                LinearGradient(
                    colors: fillColors,
                    startPoint: .top,
                    endPoint: .bottom
                )
            )
            .overlay(
                Capsule()
                    .strokeBorder(
                        LinearGradient(
                            colors: borderColors,
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        ),
                        lineWidth: 0.85
                    )
            )
            .shadow(
                color: Color.black.opacity(isProminent ? (colorScheme == .dark ? 0.28 : 0.10) : 0),
                radius: isProminent ? 4 : 0,
                x: 0,
                y: isProminent ? 1.5 : 0
            )
    }

    private var fillColors: [Color] {
        if colorScheme == .dark {
            return isProminent
                ? [Color.white.opacity(0.24), Color.white.opacity(0.12)]
                : [Color.white.opacity(0.11), Color.white.opacity(0.05)]
        } else {
            return isProminent
                ? [Color.white.opacity(0.88), Color.white.opacity(0.56)]
                : [Color.white.opacity(0.50), Color.white.opacity(0.26)]
        }
    }

    private var borderColors: [Color] {
        if colorScheme == .dark {
            return isProminent
                ? [Color.white.opacity(0.45), Color.white.opacity(0.10), Color.white.opacity(0.22)]
                : [Color.white.opacity(0.24), Color.white.opacity(0.06)]
        } else {
            return isProminent
                ? [Color.white.opacity(0.98), Color.white.opacity(0.42), Color.black.opacity(0.08)]
                : [Color.white.opacity(0.85), Color.black.opacity(0.06)]
        }
    }
}

/// Native brand logo loader with crafted vector brand fallbacks for Claude & DeepSeek when desktop app isn't installed
struct NativeAppLogoView: View {
    @Environment(\.colorScheme) private var colorScheme
    let provider: ProviderID
    let size: CGFloat

    var body: some View {
        Group {
            if let nsImg = NativeLogoLoader.shared.image(for: provider, isDark: colorScheme == .dark) {
                Image(nsImage: nsImg)
                    .resizable()
                    .interpolation(.high)
                    .antialiased(true)
                    .aspectRatio(contentMode: .fit)
                    .frame(width: size, height: size)
            } else {
                brandVectorLogo
            }
        }
    }

    @ViewBuilder
    private var brandVectorLogo: some View {
        switch provider {
        case .claude:
            // Anthropic Claude warm terracotta starburst emblem
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.87, green: 0.49, blue: 0.35), Color(red: 0.78, green: 0.38, blue: 0.25)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "sun.max.fill")
                    .font(.system(size: size * 0.56, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)

        case .deepseek:
            // DeepSeek ocean-blue crest emblem
            ZStack {
                RoundedRectangle(cornerRadius: size * 0.26, style: .continuous)
                    .fill(
                        LinearGradient(
                            colors: [Color(red: 0.14, green: 0.62, blue: 0.98), Color(red: 0.22, green: 0.38, blue: 0.96)],
                            startPoint: .topLeading,
                            endPoint: .bottomTrailing
                        )
                    )
                Image(systemName: "water.waves")
                    .font(.system(size: size * 0.50, weight: .bold))
                    .foregroundStyle(.white)
            }
            .frame(width: size, height: size)

        case .antigravity:
            Image(systemName: "sparkles")
                .font(.system(size: size * 0.65, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: size, height: size)

        case .codex:
            Image(systemName: "chevron.left.forwardslash.chevron.right")
                .font(.system(size: size * 0.62, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: size, height: size)

        case .workbuddy:
            Image(systemName: "cube.fill")
                .font(.system(size: size * 0.62, weight: .semibold))
                .foregroundStyle(.primary)
                .frame(width: size, height: size)

        case .battery:
            Image(systemName: "battery.100percent")
                .font(.system(size: size * 0.56, weight: .semibold))
                .foregroundStyle(colorScheme == .dark ? Color(red: 0.61, green: 0.91, blue: 0.10) : Color(red: 0.20, green: 0.45, blue: 0.00))
                .frame(width: size, height: size)
        }
    }
}
