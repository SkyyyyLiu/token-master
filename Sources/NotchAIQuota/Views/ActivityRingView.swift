import SwiftUI

enum ProviderThemePalette {
    /// Apple-style silk analogous gradient colors (zero-seam 45° spatial gradient)
    static func silkColors(for provider: ProviderID, isLowQuota: Bool, batteryDetail: SystemBatteryDetail? = nil, colorScheme: ColorScheme = .dark) -> [Color] {
        if isLowQuota {
            return [
                Color(red: 1.00, green: 0.44, blue: 0.38), // Coral bright red
                Color(red: 1.00, green: 0.23, blue: 0.19), // Apple system red
                Color(red: 0.85, green: 0.14, blue: 0.12)  // Deep crimson
            ]
        }
        switch provider {
        case .antigravity:
            return [
                Color(red: 0.26, green: 0.52, blue: 0.96), // Google Blue
                Color(red: 0.20, green: 0.66, blue: 0.33), // Google Green
                Color(red: 0.98, green: 0.74, blue: 0.02), // Google Yellow
                Color(red: 0.92, green: 0.26, blue: 0.21)  // Google Red
            ]
        case .codex:
            // Matches Codex's native periwinkle-indigo cloud icon seamlessly
            return [
                Color(red: 0.67, green: 0.50, blue: 1.00), // Soft iris violet
                Color(red: 0.40, green: 0.41, blue: 1.00), // Electric indigo
                Color(red: 0.22, green: 0.44, blue: 1.00)  // Cobalt blue
            ]
        case .deepseek:
            // Luminous ocean crystal gradient
            return [
                Color(red: 0.20, green: 0.84, blue: 0.98), // Sky cyan
                Color(red: 0.08, green: 0.62, blue: 0.96), // Ocean blue
                Color(red: 0.18, green: 0.38, blue: 0.94)  // Deep royal sapphire
            ]
        case .claude:
            // Anthropic warm sunlit terracotta silk gradient
            return [
                Color(red: 0.97, green: 0.69, blue: 0.50), // Warm apricot
                Color(red: 0.87, green: 0.48, blue: 0.34), // Claude terracotta
                Color(red: 0.76, green: 0.34, blue: 0.21)  // Deep sienna
            ]
        case .workbuddy:
            // Matches WorkBuddy's native emerald-mint robot cat icon
            return [
                Color(red: 0.28, green: 0.96, blue: 0.78), // Bright mint
                Color(red: 0.00, green: 0.82, blue: 0.56), // Vivid emerald
                Color(red: 0.00, green: 0.62, blue: 0.42)  // Deep jade
            ]
        case .battery:
            if let detail = batteryDetail, detail.isWarningAmber {
                if colorScheme == .light {
                    // Rich high-contrast amber on Light Mode glass
                    return [
                        Color(red: 0.96, green: 0.65, blue: 0.00),
                        Color(red: 0.85, green: 0.47, blue: 0.02),
                        Color(red: 0.71, green: 0.33, blue: 0.04)
                    ]
                }
                return [
                    Color(red: 1.00, green: 0.87, blue: 0.23), // Sunlit yellow
                    Color(red: 1.00, green: 0.68, blue: 0.08), // Apple amber
                    Color(red: 0.95, green: 0.52, blue: 0.02)  // Warm tangerine
                ]
            }
            if colorScheme == .light {
                // High-contrast rich orchard lime on Light Mode frosted glass (crisp & zero glare)
                return [
                    Color(red: 0.52, green: 0.80, blue: 0.00),
                    Color(red: 0.33, green: 0.62, blue: 0.00),
                    Color(red: 0.18, green: 0.43, blue: 0.00)
                ]
            }
            // Dark Mode: Apple Watch Electric Lime (Chartreuse) — distinctly separated from WorkBuddy's mint-emerald
            return [
                Color(red: 0.89, green: 1.00, blue: 0.24), // Bright chartreuse lime
                Color(red: 0.61, green: 0.91, blue: 0.10), // Apple Watch electric lime
                Color(red: 0.35, green: 0.72, blue: 0.00)  // Deep vibrant lime
            ]
        }
    }

    /// 45° continuous spatial gradient — mathematically seam-free at every angle including 100% full rings
    static func ringLinearGradient(for provider: ProviderID, isLowQuota: Bool, batteryDetail: SystemBatteryDetail? = nil, colorScheme: ColorScheme = .dark) -> LinearGradient {
        LinearGradient(
            colors: silkColors(for: provider, isLowQuota: isLowQuota, batteryDetail: batteryDetail, colorScheme: colorScheme),
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    /// Antigravity keeps its continuous 4-color aurora ring around the circle
    static func antigravityAuroraGradient() -> AngularGradient {
        AngularGradient(
            gradient: Gradient(colors: [
                Color(red: 0.26, green: 0.52, blue: 0.96),
                Color(red: 0.20, green: 0.66, blue: 0.33),
                Color(red: 0.98, green: 0.74, blue: 0.02),
                Color(red: 0.92, green: 0.26, blue: 0.21),
                Color(red: 0.26, green: 0.52, blue: 0.96)
            ]),
            center: .center,
            startAngle: .degrees(0),
            endAngle: .degrees(360)
        )
    }

    /// Scheme A (Ice Platinum Silver) for concentric inner Weekly ring:
    /// neutral across all brand outer rings, automatically switches to deep slate on Light Mode glass.
    static func weeklyInnerRingGradient(isLowQuota: Bool, colorScheme: ColorScheme = .dark) -> LinearGradient {
        if isLowQuota {
            return LinearGradient(
                colors: [
                    Color(red: 1.00, green: 0.44, blue: 0.38),
                    Color(red: 1.00, green: 0.23, blue: 0.19)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        if colorScheme == .light {
            return LinearGradient(
                colors: [
                    Color(red: 0.28, green: 0.33, blue: 0.41),
                    Color(red: 0.12, green: 0.16, blue: 0.23)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
        return LinearGradient(
            colors: [
                Color(red: 0.95, green: 0.96, blue: 1.00),
                Color(red: 0.61, green: 0.71, blue: 0.86)
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
        )
    }

    static func linearBarGradient(for provider: ProviderID, isLowQuota: Bool) -> LinearGradient {
        LinearGradient(
            colors: silkColors(for: provider, isLowQuota: isLowQuota),
            startPoint: .leading,
            endPoint: .trailing
        )
    }

    static func accentColor(for provider: ProviderID, isLowQuota: Bool, batteryDetail: SystemBatteryDetail? = nil, colorScheme: ColorScheme = .dark) -> Color {
        if isLowQuota { return Color(red: 1.00, green: 0.23, blue: 0.19) }
        switch provider {
        case .antigravity: return Color(red: 0.26, green: 0.52, blue: 0.96)
        case .codex: return Color(red: 0.40, green: 0.41, blue: 1.00)
        case .deepseek: return Color(red: 0.08, green: 0.62, blue: 0.96)
        case .claude: return Color(red: 0.87, green: 0.48, blue: 0.34)
        case .workbuddy: return Color(red: 0.00, green: 0.78, blue: 0.54)
        case .battery:
            if let detail = batteryDetail, detail.isWarningAmber {
                return colorScheme == .light
                    ? Color(red: 0.78, green: 0.39, blue: 0.00)
                    : Color(red: 1.00, green: 0.68, blue: 0.08)
            }
            return colorScheme == .light
                ? Color(red: 0.20, green: 0.45, blue: 0.00)
                : Color(red: 0.61, green: 0.91, blue: 0.10)
        }
    }
}

/// Computes synchronized smooth breathing intensity (0.0 = dim trough, 1.0 = bright peak)
/// Period scales progressively from gentle 2.60s (just under threshold) down to a hard cap of 0.90s (at 0% remaining).
enum BreathingPulseMath {
    static let slowestPeriod: Double = 2.60
    static let fastestPeriod: Double = 0.90 // Hard cap matching previous fastest frequency (0.45s half-cycle)

    static func period(for urgency: Double) -> Double {
        let u = max(0.0, min(1.0, urgency))
        return slowestPeriod - (slowestPeriod - fastestPeriod) * pow(u, 0.85)
    }

    /// Returns 0.0 (dim) ... 1.0 (bright) synchronized across all views at a given timestamp
    static func intensity(at date: Date, urgency: Double) -> Double {
        let p = period(for: urgency)
        let t = date.timeIntervalSinceReferenceDate
        return 0.5 + 0.5 * cos((2.0 * .pi / p) * t)
    }
}

/// Progressive-frequency Apple-LED breathing glow (slow near threshold -> progressively faster near 0%, capped at 0.90s/cycle)
struct UrgentBreathingModifier: ViewModifier {
    let urgency: Double // 0 = off, > 0 = active (0.05...1.0)

    func body(content: Content) -> some View {
        if urgency > 0 {
            TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                let level = BreathingPulseMath.intensity(at: context.date, urgency: urgency)
                content.opacity(0.36 + 0.64 * level)
            }
        } else {
            content
        }
    }
}

extension View {
    func urgentBreathing(_ urgency: Double) -> some View {
        modifier(UrgentBreathingModifier(urgency: urgency))
    }
}

/// Seamless single Apple-style glowing ring with smooth 45° analogous silk gradient (zero seam at any angle)
struct ActivityRingView: View {
    @Environment(\.colorScheme) private var colorScheme
    @State private var displayedFraction: Double = 0
    @State private var isRefillAnimating: Bool = false
    @State private var celebrationScale: CGFloat = 1.0
    @State private var haloRippleScale: CGFloat = 0.95
    @State private var haloRippleOpacity: Double = 0.0

    let provider: ProviderID
    let fraction: Double? // nil means unconfigured / pending
    let isLowQuota: Bool
    /// 0.0 = healthy; 0.05...1.0 = progressive breathing speed (slow near 10%, fastest cap 0.9s at 0%)
    var lowQuotaUrgency: Double = 0
    let diameter: CGFloat
    let lineWidth: CGFloat
    var showLogoInside: Bool = false
    var animateFromZero: Bool = false
    var revealToken: Int = 0
    var animationDelay: Double = 0
    var refillEvent: QuotaRefillEvent? = nil
    var batteryDetail: SystemBatteryDetail? = nil

    private var effectiveUrgency: Double {
        if lowQuotaUrgency > 0 { return lowQuotaUrgency }
        return isLowQuota ? 0.5 : 0
    }

    private var targetFraction: Double {
        guard let f = fraction else { return 0 }
        return max(0.02, min(1.0, f))
    }

    var body: some View {
        ZStack {
            // Celebration halo ripple ring expanding outward on refill completion
            if haloRippleOpacity > 0.001 {
                Circle()
                    .stroke(
                        ProviderThemePalette.accentColor(for: provider, isLowQuota: false, batteryDetail: batteryDetail, colorScheme: colorScheme),
                        lineWidth: max(1.8, lineWidth * 0.45)
                    )
                    .scaleEffect(haloRippleScale)
                    .opacity(haloRippleOpacity)
            }

            // Subtle frosted track ring
            Circle()
                .stroke(
                    trackColor,
                    style: StrokeStyle(
                        lineWidth: lineWidth,
                        lineCap: .round,
                        dash: fraction == nil ? [3, 3] : []
                    )
                )
                .padding(lineWidth / 2.0)

            // Active seamless silk-gradient ring
            if fraction != nil {
                if isLowQuota && !isRefillAnimating {
                    TimelineView(.animation(minimumInterval: 1.0 / 30.0)) { context in
                        let level = BreathingPulseMath.intensity(at: context.date, urgency: effectiveUrgency)
                        activeRingBody
                            .opacity(0.35 + 0.65 * level)
                            .shadow(
                                color: ProviderThemePalette.accentColor(for: provider, isLowQuota: true)
                                    .opacity(0.18 + 0.68 * level),
                                radius: lineWidth * (0.38 + 0.72 * level),
                                x: 0,
                                y: 0
                            )
                    }
                } else {
                    activeRingBody
                        .shadow(
                            color: ProviderThemePalette.accentColor(for: provider, isLowQuota: isLowQuota, batteryDetail: batteryDetail, colorScheme: colorScheme)
                                .opacity(isRefillAnimating ? 0.85 : (colorScheme == .dark ? 0.32 : 0.18)),
                            radius: isRefillAnimating ? lineWidth * 1.15 : lineWidth * 0.45,
                            x: 0,
                            y: isRefillAnimating ? 0 : 1
                        )
                }
            }

            if provider == .battery {
                batteryCenterGlyph
            } else if showLogoInside {
                NativeAppLogoView(provider: provider, size: diameter * 0.54)
            }
        }
        .frame(width: diameter, height: diameter)
        .scaleEffect(celebrationScale)
        .task(id: refillEvent?.id) {
            guard let event = refillEvent else { return }
            await playRefillCelebration(from: event.fromFraction, to: event.toFraction)
        }
        .task(id: "\(revealToken)-\(provider.rawValue)-\(animateFromZero)") {
            guard !isRefillAnimating else { return }
            guard fraction != nil else {
                displayedFraction = 0
                return
            }
            if animateFromZero {
                var instant = Transaction()
                instant.disablesAnimations = true
                withTransaction(instant) {
                    displayedFraction = 0.001
                }
                let delayNs = UInt64((0.025 + animationDelay) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: delayNs)
                withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.62)) {
                    displayedFraction = targetFraction
                }
            } else {
                var instant = Transaction()
                instant.disablesAnimations = true
                withTransaction(instant) {
                    displayedFraction = targetFraction
                }
            }
        }
        .onChange(of: fraction) { _, newValue in
            guard !isRefillAnimating else { return }
            guard newValue != nil else {
                displayedFraction = 0
                return
            }
            withAnimation(.timingCurve(0.22, 1.0, 0.36, 1.0, duration: 0.42)) {
                displayedFraction = targetFraction
            }
        }
    }

    @ViewBuilder
    private var activeRingBody: some View {
        if provider == .antigravity && !isLowQuota {
            Circle()
                .trim(from: 0, to: displayedFraction)
                .stroke(
                    ProviderThemePalette.antigravityAuroraGradient(),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .padding(lineWidth / 2.0)
                .rotationEffect(.degrees(-90))
        } else {
            // Pure native rounded stroke filled with a 45° spatial silk gradient:
            // Zero seam at 12 o'clock even at 100%, razor-sharp anti-aliasing at every size.
            Circle()
                .trim(from: 0, to: displayedFraction)
                .rotation(.degrees(-90))
                .stroke(
                    ProviderThemePalette.ringLinearGradient(for: provider, isLowQuota: isLowQuota, batteryDetail: batteryDetail, colorScheme: colorScheme),
                    style: StrokeStyle(lineWidth: lineWidth, lineCap: .round)
                )
                .padding(lineWidth / 2.0)
        }
    }

    @ViewBuilder
    private var batteryCenterGlyph: some View {
        let accent = ProviderThemePalette.accentColor(for: .battery, isLowQuota: isLowQuota, batteryDetail: batteryDetail, colorScheme: colorScheme)
        if let detail = batteryDetail {
            switch detail.powerState {
            case .charging:
                Image(systemName: "bolt.fill")
                    .font(.system(size: diameter * (showLogoInside ? 0.42 : 0.44), weight: .bold))
                    .foregroundStyle(accent)
                    .shadow(color: accent.opacity(0.55), radius: 2.5)
            case .chargedFull, .acPaused:
                Image(systemName: "powerplug.fill")
                    .font(.system(size: diameter * (showLogoInside ? 0.36 : 0.37), weight: .semibold))
                    .foregroundStyle(accent)
            case .discharging:
                if showLogoInside {
                    Image(systemName: dischargingBatterySymbol(for: detail.percentage))
                        .font(.system(size: diameter * 0.38, weight: .semibold))
                        .foregroundStyle(accent)
                }
            }
        } else if showLogoInside {
            Image(systemName: "battery.100percent")
                .font(.system(size: diameter * 0.38, weight: .semibold))
                .foregroundStyle(accent)
        }
    }

    private func dischargingBatterySymbol(for percent: Int) -> String {
        switch percent {
        case 85...100: return "battery.100percent"
        case 60..<85: return "battery.75percent"
        case 35..<60: return "battery.50percent"
        case 11..<35: return "battery.25percent"
        default: return "battery.0percent"
        }
    }

    @MainActor
    private func playRefillCelebration(from startVal: Double, to endVal: Double) async {
        isRefillAnimating = true

        var instant = Transaction()
        instant.disablesAnimations = true
        withTransaction(instant) {
            displayedFraction = max(0.02, min(1.0, startVal))
            celebrationScale = 1.0
            haloRippleScale = 0.96
            haloRippleOpacity = 0
        }

        try? await Task.sleep(nanoseconds: 90_000_000)

        withAnimation(.timingCurve(0.18, 0.90, 0.25, 1.0, duration: 1.05)) {
            displayedFraction = max(0.02, min(1.0, endVal))
        }

        try? await Task.sleep(nanoseconds: 960_000_000)

        withAnimation(.spring(response: 0.24, dampingFraction: 0.55)) {
            celebrationScale = 1.15
        }
        var haloStart = Transaction()
        haloStart.disablesAnimations = true
        withTransaction(haloStart) {
            haloRippleScale = 1.0
            haloRippleOpacity = 0.78
        }
        withAnimation(.easeOut(duration: 0.68)) {
            haloRippleScale = 1.62
            haloRippleOpacity = 0.0
        }

        try? await Task.sleep(nanoseconds: 220_000_000)

        withAnimation(.spring(response: 0.30, dampingFraction: 0.75)) {
            celebrationScale = 1.0
        }

        try? await Task.sleep(nanoseconds: 520_000_000)
        isRefillAnimating = false
    }

    private var trackColor: Color {
        if isLowQuota {
            return Color.red.opacity(colorScheme == .dark ? 0.22 : 0.16)
        }
        return colorScheme == .dark
            ? Color.white.opacity(0.12)
            : Color.black.opacity(0.08)
    }
}

/// Apple Watch-style concentric dual-ring for top bar compact slots (>2 channels or Concentric mode):
/// - Outer ring: 5-hour short window in provider's brand silk/aurora palette
/// - Inner ring: 7-day weekly window in Scheme A Ice Platinum Silver (or urgent red when low)
/// - When `focusWeekly` is true (periodic 8s peek or hover), outer dims to 0.30 and inner highlights.
struct ConcentricActivityRingView: View {
    @Environment(\.colorScheme) private var colorScheme

    let provider: ProviderID
    let shortFraction: Double
    let weeklyFraction: Double
    let isShortLow: Bool
    let isWeeklyLow: Bool
    let shortUrgency: Double
    let weeklyUrgency: Double
    let focusWeekly: Bool
    let diameter: CGFloat

    private var outerLineWidth: CGFloat { max(2.4, diameter * 0.13) }
    private var innerLineWidth: CGFloat { max(2.0, diameter * 0.108) }
    private var ringGap: CGFloat { max(1.1, diameter * 0.062) }
    private var innerDiameter: CGFloat {
        max(8, diameter - outerLineWidth - innerLineWidth - ringGap * 2)
    }

    var body: some View {
        let track = colorScheme == .dark ? Color.white.opacity(0.14) : Color.black.opacity(0.11)
        let clampedShort = max(0.02, min(1.0, shortFraction))
        let clampedWeekly = max(0.02, min(1.0, weeklyFraction))

        ZStack {
            // Outer 5h Ring
            ZStack {
                Circle()
                    .stroke(isShortLow ? Color.red.opacity(0.22) : track, lineWidth: outerLineWidth)

                if provider == .antigravity && !isShortLow {
                    Circle()
                        .trim(from: 0, to: clampedShort)
                        .stroke(
                            ProviderThemePalette.antigravityAuroraGradient(),
                            style: StrokeStyle(lineWidth: outerLineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                } else {
                    Circle()
                        .trim(from: 0, to: clampedShort)
                        .stroke(
                            ProviderThemePalette.ringLinearGradient(for: provider, isLowQuota: isShortLow, colorScheme: colorScheme),
                            style: StrokeStyle(lineWidth: outerLineWidth, lineCap: .round)
                        )
                        .rotationEffect(.degrees(-90))
                }
            }
            .frame(width: diameter, height: diameter)
            .opacity(focusWeekly ? 0.30 : 1.0)
            .urgentBreathing(focusWeekly ? 0 : shortUrgency)

            // Inner Weekly Ring (Scheme A: Ice Platinum Silver)
            ZStack {
                Circle()
                    .stroke(isWeeklyLow ? Color.red.opacity(0.24) : track, lineWidth: innerLineWidth)

                Circle()
                    .trim(from: 0, to: clampedWeekly)
                    .stroke(
                        ProviderThemePalette.weeklyInnerRingGradient(isLowQuota: isWeeklyLow, colorScheme: colorScheme),
                        style: StrokeStyle(lineWidth: innerLineWidth, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
            }
            .frame(width: innerDiameter, height: innerDiameter)
            .opacity(focusWeekly ? 1.0 : 0.86)
            .shadow(
                color: focusWeekly
                    ? (colorScheme == .dark ? Color.white.opacity(0.55) : Color.blue.opacity(0.35))
                    : .clear,
                radius: focusWeekly ? 2.5 : 0
            )
            .urgentBreathing(weeklyUrgency)
        }
        .frame(width: diameter, height: diameter)
        .animation(.easeInOut(duration: 0.25), value: focusWeekly)
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: shortFraction)
        .animation(.spring(response: 0.45, dampingFraction: 0.82), value: weeklyFraction)
    }
}
