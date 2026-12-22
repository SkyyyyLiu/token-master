import Foundation
import IOKit
import IOKit.ps

final class SystemBatteryWatcher {
    private var runLoopSource: CFRunLoopSource?
    private var lpmObserver: NSObjectProtocol?
    private let onChange: @Sendable () -> Void

    init(onChange: @escaping @Sendable () -> Void) {
        self.onChange = onChange

        let context = Unmanaged.passUnretained(self).toOpaque()
        if let source = IOPSNotificationCreateRunLoopSource({ ctx in
            guard let ctx = ctx else { return }
            let watcher = Unmanaged<SystemBatteryWatcher>.fromOpaque(ctx).takeUnretainedValue()
            watcher.onChange()
        }, context)?.takeRetainedValue() {
            self.runLoopSource = source
            CFRunLoopAddSource(CFRunLoopGetMain(), source, .commonModes)
        }

        lpmObserver = NotificationCenter.default.addObserver(
            forName: .NSProcessInfoPowerStateDidChange,
            object: nil,
            queue: .main
        ) { [weak self] _ in
            self?.onChange()
        }
    }

    deinit {
        if let source = runLoopSource {
            CFRunLoopRemoveSource(CFRunLoopGetMain(), source, .commonModes)
        }
        if let observer = lpmObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }
}

struct SystemBatteryProvider {
    /// Returns true on MacBooks with an internal battery; returns false on Mac mini / Mac Studio / iMac.
    static func hasInternalBattery() -> Bool {
        if let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] {
            for ps in list {
                if let desc = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
                   let type = desc[kIOPSTypeKey as String] as? String,
                   type == kIOPSInternalBatteryType {
                    return true
                }
            }
        }
        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        if service != 0 {
            IOObjectRelease(service)
            return true
        }
        return false
    }

    func fetch() -> ToolQuotaSnapshot {
        let now = Date()
        guard Self.hasInternalBattery() else {
            return ToolQuotaSnapshot(
                provider: .battery,
                status: .error("当前 Mac 无内置电池"),
                planBadge: nil,
                primaryRemainingFraction: nil,
                primaryValueText: "--",
                primaryUnitText: nil,
                primaryTimeText: "--",
                primaryResetDate: nil,
                secondarySummaryText: "仅笔记本支持",
                buckets: [],
                workBuddyCumulativeDBCredits: nil,
                workBuddyTodayCredits: nil,
                workBuddyRecentSessions: [],
                batteryDetail: nil,
                updatedAt: now,
                sourceNote: "IOKit"
            )
        }

        var currentCap = 0
        var maxCap = 100
        var isACPower = false
        var isCharging = false
        var isChargedFull = false
        var timeToEmptyMin: Int? = nil
        var timeToFullMin: Int? = nil

        if let info = IOPSCopyPowerSourcesInfo()?.takeRetainedValue(),
           let list = IOPSCopyPowerSourcesList(info)?.takeRetainedValue() as? [CFTypeRef] {
            for ps in list {
                guard let desc = IOPSGetPowerSourceDescription(info, ps)?.takeUnretainedValue() as? [String: Any],
                      (desc[kIOPSTypeKey as String] as? String) == kIOPSInternalBatteryType
                else { continue }

                currentCap = desc[kIOPSCurrentCapacityKey as String] as? Int ?? 0
                maxCap = max(1, desc[kIOPSMaxCapacityKey as String] as? Int ?? 100)
                if let powerState = desc[kIOPSPowerSourceStateKey as String] as? String {
                    isACPower = (powerState == kIOPSACPowerValue)
                }
                isCharging = (desc[kIOPSIsChargingKey as String] as? Bool) ?? false
                isChargedFull = (desc[kIOPSIsChargedKey as String] as? Bool) ?? false

                if let tte = desc[kIOPSTimeToEmptyKey as String] as? Int, tte > 0, tte < 10000 {
                    timeToEmptyMin = tte
                }
                if let ttf = desc[kIOPSTimeToFullChargeKey as String] as? Int, ttf > 0, ttf < 10000 {
                    timeToFullMin = ttf
                }
                break
            }
        }

        // Supplement with IOPSGetTimeRemainingEstimate() if discharging and IOPS dict omitted it
        if !isACPower && timeToEmptyMin == nil {
            let estSeconds = IOPSGetTimeRemainingEstimate()
            if estSeconds > 0 && estSeconds.isFinite {
                timeToEmptyMin = max(1, Int((estSeconds / 60.0).rounded()))
            }
        }

        // Read rich hardware telemetry from AppleSmartBattery (zero-permission read-only IORegistry)
        var watts: Double? = nil
        var adapterWatts: Int? = nil
        var healthPercent: Int? = nil
        var cycleCount: Int? = nil
        var temperatureCelsius: Double? = nil
        var voltageVolts: Double? = nil

        let service = IOServiceGetMatchingService(kIOMainPortDefault, IOServiceMatching("AppleSmartBattery"))
        if service != 0 {
            defer { IOObjectRelease(service) }
            var props: Unmanaged<CFMutableDictionary>?
            if IORegistryEntryCreateCFProperties(service, &props, kCFAllocatorDefault, 0) == KERN_SUCCESS,
               let dict = props?.takeRetainedValue() as? [String: Any] {
                if let ext = dict["ExternalConnected"] as? Bool {
                    isACPower = isACPower || ext
                }
                if let chg = dict["IsCharging"] as? Bool {
                    isCharging = chg
                }
                if let full = dict["FullyCharged"] as? Bool {
                    isChargedFull = isChargedFull || full
                }
                if let cc = dict["CycleCount"] as? Int, cc >= 0 {
                    cycleCount = cc
                }

                // Live power calculation (prefer Voltage * signed InstantAmperage, fallback to BatteryData.BatteryPower)
                let voltageMV = (dict["Voltage"] as? Int) ?? (dict["AppleRawBatteryVoltage"] as? Int)
                if let v = voltageMV, v > 0 {
                    voltageVolts = Double(v) / 1000.0
                }

                let rawAmpNumber = (dict["InstantAmperage"] as? NSNumber) ?? (dict["Amperage"] as? NSNumber)
                if let v = voltageMV, v > 0, let ampNum = rawAmpNumber {
                    // Handle signed 64-bit two's complement safely on both Apple Silicon & Intel
                    let signedMA = Int64(truncatingIfNeeded: ampNum.int64Value)
                    watts = (Double(v) * Double(signedMA)) / 1_000_000.0
                } else if let bd = dict["BatteryData"] as? [String: Any],
                          let bpNum = bd["BatteryPower"] as? NSNumber {
                    let mw = Int64(truncatingIfNeeded: bpNum.int64Value)
                    watts = Double(mw) / 1000.0
                }

                // Connected power adapter wattage
                if let adapter = dict["AdapterDetails"] as? [String: Any],
                   let w = adapter["Watts"] as? Int, w > 0 {
                    adapterWatts = w
                }

                // Battery health: AppleRawMaxCapacity (or NominalChargeCapacity / FullChargeCapacity) / DesignCapacity
                let bd = dict["BatteryData"] as? [String: Any]
                let designCap = (dict["DesignCapacity"] as? Int) ?? (bd?["DesignCapacity"] as? Int)
                let rawMaxCap = (dict["AppleRawMaxCapacity"] as? Int)
                    ?? (bd?["AppleRawMaxCapacity"] as? Int)
                    ?? (bd?["FullChargeCapacity"] as? Int)
                    ?? (bd?["NominalChargeCapacity"] as? Int)
                if let d = designCap, d > 0, let m = rawMaxCap, m > 0 {
                    let pct = Int(((Double(m) / Double(d)) * 100.0).rounded())
                    healthPercent = max(1, min(100, pct))
                }

                // Temperature (if exposed by hardware)
                if let rawTemp = (dict["Temperature"] as? Int) ?? (dict["VirtualTemperature"] as? Int), rawTemp > 0 {
                    let celsius = rawTemp > 2000
                        ? (Double(rawTemp) / 100.0 - 273.15)
                        : (Double(rawTemp) / 100.0)
                    if celsius > 0 && celsius < 90 {
                        temperatureCelsius = celsius
                    }
                }
            }
        }

        let percentage = max(0, min(100, Int(((Double(currentCap) / Double(maxCap)) * 100.0).rounded())))
        let fraction = Double(percentage) / 100.0
        let isLowPowerMode = ProcessInfo.processInfo.isLowPowerModeEnabled

        let powerState: BatteryPowerState
        if isCharging {
            powerState = .charging
        } else if isACPower {
            powerState = (isChargedFull || percentage >= 100) ? .chargedFull : .acPaused
        } else {
            powerState = .discharging
        }

        let isSlowChargingDraining = (powerState == .charging) && ((watts ?? 0) < -0.5)

        let estimatedMinutes: Int?
        switch powerState {
        case .discharging:
            estimatedMinutes = timeToEmptyMin
        case .charging:
            estimatedMinutes = isSlowChargingDraining ? nil : timeToFullMin
        case .chargedFull, .acPaused:
            estimatedMinutes = nil
        }

        let compactTimeText: String
        let summaryText: String
        let badge: String

        switch powerState {
        case .discharging:
            badge = isLowPowerMode ? "低电量模式" : "电池供电"
            if let mins = estimatedMinutes {
                compactTimeText = Self.formatShortDuration(minutes: mins)
                summaryText = "预计可用 \(Self.formatMediumDuration(minutes: mins))"
            } else {
                compactTimeText = "估算中"
                summaryText = "正在估算剩余待机时间"
            }

        case .charging:
            badge = isSlowChargingDraining ? "慢充" : (isLowPowerMode ? "充电 · 低电" : "充电中")
            if isSlowChargingDraining {
                compactTimeText = "慢充"
                summaryText = "电源功率低于当前负载"
            } else if let mins = estimatedMinutes {
                compactTimeText = "⚡\(Self.formatShortDuration(minutes: mins))"
                summaryText = "预计 \(Self.formatMediumDuration(minutes: mins)) 充满"
            } else {
                compactTimeText = "⚡估算中"
                summaryText = "正在估算充满时间"
            }

        case .chargedFull:
            badge = "已充满"
            compactTimeText = "已充满"
            summaryText = adapterWatts != nil ? "电源直供 · \(adapterWatts!)W 适配器" : "电源适配器供电"

        case .acPaused:
            badge = "电源直供"
            compactTimeText = "电源"
            summaryText = "已暂停充电（优化电池充电）"
        }

        let detail = SystemBatteryDetail(
            percentage: percentage,
            powerState: powerState,
            isLowPowerMode: isLowPowerMode,
            estimatedMinutes: estimatedMinutes,
            isSlowChargingDraining: isSlowChargingDraining,
            watts: watts,
            adapterWatts: adapterWatts,
            healthPercent: healthPercent,
            cycleCount: cycleCount,
            temperatureCelsius: temperatureCelsius,
            voltageVolts: voltageVolts
        )

        return ToolQuotaSnapshot(
            provider: .battery,
            status: .ok,
            planBadge: badge,
            primaryRemainingFraction: fraction,
            primaryValueText: "\(percentage)%",
            primaryUnitText: nil,
            primaryTimeText: compactTimeText,
            primaryResetDate: nil,
            secondarySummaryText: summaryText,
            buckets: [],
            workBuddyCumulativeDBCredits: nil,
            workBuddyTodayCredits: nil,
            workBuddyRecentSessions: [],
            batteryDetail: detail,
            updatedAt: now,
            sourceNote: "macOS IOKit 实时监测"
        )
    }

    static func formatShortDuration(minutes: Int) -> String {
        let clamped = max(1, minutes)
        let h = clamped / 60
        let m = clamped % 60
        if h > 0 {
            return "\(h)h\(String(format: "%02d", m))m"
        }
        return "\(m)m"
    }

    static func formatMediumDuration(minutes: Int) -> String {
        let clamped = max(1, minutes)
        let h = clamped / 60
        let m = clamped % 60
        if h > 0 {
            return m > 0 ? "\(h)小时 \(m)分钟" : "\(h)小时"
        }
        return "\(m)分钟"
    }
}
