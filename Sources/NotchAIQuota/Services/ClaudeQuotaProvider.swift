import Foundation

final class ClaudeQuotaProvider {
    /// Standard local bridge file populated by Claude Code's official `statusLine` JSON hook
    private static let bridgeFileURL: URL = {
        FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".notch-ai-quota/claude-rate-limits.json")
    }()

    /// One-line setup helper for future Claude Code users (uses Claude Code's official statusLine stdin JSON)
    static let setupBridgeCommand = """
mkdir -p ~/.notch-ai-quota && cat <<'EOF' > ~/.notch-ai-quota/claude-statusline.sh
#!/bin/bash
cat > ~/.notch-ai-quota/claude-rate-limits.json
EOF
chmod +x ~/.notch-ai-quota/claude-statusline.sh
"""

    func fetch() async -> ToolQuotaSnapshot {
        let now = Date()

        let parsed = await Task.detached(priority: .utility) {
            Self.readBridgeRateLimits()
        }.value

        if let data = parsed {
            var buckets: [QuotaBucket] = []

            var primaryRemaining: Double?
            var primaryReset: Date?

            if let used5h = data.fiveHourUsedPercent {
                let rawRem = max(0, min(1, (100.0 - used5h) / 100.0))
                let effectiveRem = (data.fiveHourResetsAt != nil && data.fiveHourResetsAt! <= now) ? 1.0 : rawRem
                let effectiveReset = (data.fiveHourResetsAt != nil && data.fiveHourResetsAt! <= now) ? nil : data.fiveHourResetsAt
                primaryRemaining = effectiveRem
                primaryReset = effectiveReset

                buckets.append(QuotaBucket(
                    id: "claude-5h",
                    label: "5 小时窗口",
                    remainingFraction: effectiveRem,
                    resetDate: effectiveReset,
                    windowMinutes: 300,
                    subtitle: effectiveReset != nil ? "重置于 \(TimeFormatters.exactResetClock(effectiveReset))" : "窗口已重置"
                ))
            }

            var secondarySummary = "Claude 额度正常"
            if let used7d = data.sevenDayUsedPercent {
                let rawRem = max(0, min(1, (100.0 - used7d) / 100.0))
                let effectiveRem = (data.sevenDayResetsAt != nil && data.sevenDayResetsAt! <= now) ? 1.0 : rawRem
                let effectiveReset = (data.sevenDayResetsAt != nil && data.sevenDayResetsAt! <= now) ? nil : data.sevenDayResetsAt
                secondarySummary = "周剩余 \(Int((effectiveRem * 100).rounded()))%"

                buckets.append(QuotaBucket(
                    id: "claude-7d",
                    label: "7 天周窗口",
                    remainingFraction: effectiveRem,
                    resetDate: effectiveReset,
                    windowMinutes: 10080,
                    subtitle: effectiveReset != nil ? "重置于 \(TimeFormatters.exactResetClock(effectiveReset))" : "周窗口已重置"
                ))
            }

            let pctText = primaryRemaining.map { "\(Int(($0 * 100).rounded()))%" } ?? "--"
            let timeText: String
            if let reset = primaryReset {
                timeText = TimeFormatters.shortCountdown(to: reset, now: now)
            } else if primaryRemaining == 1.0 {
                timeText = "满额"
            } else {
                timeText = "--"
            }

            return ToolQuotaSnapshot(
                provider: .claude,
                status: .ok,
                planBadge: data.planName ?? "Pro / Max",
                primaryRemainingFraction: primaryRemaining,
                primaryValueText: pctText,
                primaryUnitText: nil,
                primaryTimeText: timeText,
                primaryResetDate: primaryReset,
                secondarySummaryText: secondarySummary,
                buckets: buckets,
                workBuddyCumulativeDBCredits: nil,
                workBuddyTodayCredits: nil,
                workBuddyRecentSessions: [],
                deepSeekBalance: nil,
                updatedAt: data.updatedAt,
                sourceNote: "Claude Code 官方 statusLine 实时同步"
            )
        }

        return ToolQuotaSnapshot(
            provider: .claude,
            status: .needsSetup(
                title: "等待接入 Claude Code 官方 statusLine",
                hint: "订阅 Claude Pro/Max 后，运行下方命令生成桥接脚本，并在 ~/.claude/settings.json 的 statusLine 中指向 ~/.notch-ai-quota/claude-statusline.sh，即可全自动同步 5h/周额度与重置倒计时。",
                actionCommand: Self.setupBridgeCommand
            ),
            planBadge: "Pro / Max",
            primaryRemainingFraction: nil,
            primaryValueText: "未接入",
            primaryUnitText: nil,
            primaryTimeText: "--",
            primaryResetDate: nil,
            secondarySummaryText: "点此查看接入指引",
            buckets: [],
            workBuddyCumulativeDBCredits: nil,
            workBuddyTodayCredits: nil,
            workBuddyRecentSessions: [],
            deepSeekBalance: nil,
            updatedAt: now,
            sourceNote: "未检测到 ~/.notch-ai-quota/claude-rate-limits.json"
        )
    }

    private struct ParsedClaudeLimits {
        let planName: String?
        let fiveHourUsedPercent: Double?
        let fiveHourResetsAt: Date?
        let sevenDayUsedPercent: Double?
        let sevenDayResetsAt: Date?
        let updatedAt: Date
    }

    private static func readBridgeRateLimits() -> ParsedClaudeLimits? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: bridgeFileURL.path),
              let data = try? Data(contentsOf: bridgeFileURL),
              let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any]
        else {
            return nil
        }

        let rl = (root["rate_limits"] as? [String: Any])
            ?? (root["rateLimits"] as? [String: Any])
            ?? root

        let five = (rl["five_hour"] as? [String: Any]) ?? (rl["fiveHour"] as? [String: Any])
        let seven = (rl["seven_day"] as? [String: Any]) ?? (rl["sevenDay"] as? [String: Any])

        let u5 = doubleVal(five?["used_percentage"] ?? five?["usedPercentage"])
        let r5 = dateVal(five?["resets_at"] ?? five?["resetsAt"])
        let u7 = doubleVal(seven?["used_percentage"] ?? seven?["usedPercentage"])
        let r7 = dateVal(seven?["resets_at"] ?? seven?["resetsAt"])

        guard u5 != nil || u7 != nil else { return nil }

        let modDate = (try? bridgeFileURL.resourceValues(forKeys: [.contentModificationDateKey]).contentModificationDate) ?? Date()
        let plan = (root["plan"] as? String) ?? (root["subscription_type"] as? String)

        return ParsedClaudeLimits(
            planName: plan,
            fiveHourUsedPercent: u5,
            fiveHourResetsAt: r5,
            sevenDayUsedPercent: u7,
            sevenDayResetsAt: r7,
            updatedAt: modDate
        )
    }

    private static func doubleVal(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let s = any as? String { return Double(s) }
        return nil
    }

    private static func dateVal(_ any: Any?) -> Date? {
        if let ts = doubleVal(any), ts > 1_000_000_000 {
            return ts > 10_000_000_000 ? Date(timeIntervalSince1970: ts / 1000.0) : Date(timeIntervalSince1970: ts)
        }
        if let str = any as? String {
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = iso.date(from: str) { return d }
            return ISO8601DateFormatter().date(from: str)
        }
        return nil
    }
}
