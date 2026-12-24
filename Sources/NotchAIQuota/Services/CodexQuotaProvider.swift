import Foundation

final class CodexQuotaProvider {
    private let sessionsRoot: URL

    init() {
        let home = FileManager.default.homeDirectoryForCurrentUser
        self.sessionsRoot = home.appendingPathComponent(".codex/sessions", isDirectory: true)
    }

    func fetch(forceLiveRPC: Bool = false) async -> ToolQuotaSnapshot {
        let now = Date()

        // 1. Fast zero-cost local read from ~/.codex/sessions
        let localResult = await Task.detached(priority: .utility) { [sessionsRoot] in
            Self.readLatestSessionRateLimits(root: sessionsRoot)
        }.value

        // 2. If forced refresh and local data is older than 5 minutes (or missing), try official read-only codex app-server
        if forceLiveRPC || localResult == nil || (now.timeIntervalSince(localResult!.timestamp) > 300) {
            if let live = await Self.fetchViaReadOnlyAppServer() {
                return Self.buildSnapshot(from: live, sourceNote: "Codex 官方只读接口实时同步", now: now)
            }
        }

        if let local = localResult {
            return Self.buildSnapshot(from: local, sourceNote: "本地 ~/.codex 会话实时解析", now: now)
        }

        return ToolQuotaSnapshot(
            provider: .codex,
            status: .needsSetup(
                title: "未检测到 Codex 用量记录",
                hint: "请先在 Codex App 中发起一次对话，或确认 ~/.codex/sessions 目录存在。",
                actionCommand: nil
            ),
            planBadge: nil,
            primaryRemainingFraction: nil,
            primaryValueText: "--",
            primaryUnitText: nil,
            primaryTimeText: "--",
            primaryResetDate: nil,
            secondarySummaryText: "等待首次对话数据",
            buckets: [],
            workBuddyCumulativeDBCredits: nil,
            workBuddyTodayCredits: nil,
            workBuddyRecentSessions: [],
            updatedAt: now,
            sourceNote: "未找到本地 session 日志"
        )
    }

    private struct ParsedCodexLimits {
        let planType: String?
        let primaryUsedPercent: Double?
        let primaryWindowMinutes: Int?
        let primaryResetsAt: Date?
        let secondaryUsedPercent: Double?
        let secondaryWindowMinutes: Int?
        let secondaryResetsAt: Date?
        let timestamp: Date
    }

    private static func buildSnapshot(from data: ParsedCodexLimits, sourceNote: String, now: Date) -> ToolQuotaSnapshot {
        var buckets: [QuotaBucket] = []

        var primaryRemaining: Double?
        var primaryReset: Date?

        if let used = data.primaryUsedPercent {
            let rem = max(0, min(1, (100.0 - used) / 100.0))
            // If reset date is already in the past, quota has reset to 100%
            let effectiveRem: Double
            let effectiveReset: Date?
            if let reset = data.primaryResetsAt, reset <= now {
                effectiveRem = 1.0
                effectiveReset = nil
            } else {
                effectiveRem = rem
                effectiveReset = data.primaryResetsAt
            }
            primaryRemaining = effectiveRem
            primaryReset = effectiveReset

            let windowLabel: String
            if let mins = data.primaryWindowMinutes {
                windowLabel = mins >= 60 ? "\(mins / 60) 小时窗口" : "\(mins) 分钟窗口"
            } else {
                windowLabel = "5 小时窗口"
            }
            buckets.append(QuotaBucket(
                id: "primary",
                label: windowLabel,
                remainingFraction: effectiveRem,
                resetDate: effectiveReset,
                windowMinutes: data.primaryWindowMinutes,
                subtitle: effectiveReset != nil ? "重置于 \(TimeFormatters.exactResetClock(effectiveReset))" : "窗口已重置"
            ))
        }

        var secondarySummary = "5h 窗口正常"
        var secondaryRemaining: Double?
        var secondaryResetEffective: Date?
        if let used = data.secondaryUsedPercent {
            let rem = max(0, min(1, (100.0 - used) / 100.0))
            let effectiveRem: Double
            let effectiveReset: Date?
            if let reset = data.secondaryResetsAt, reset <= now {
                effectiveRem = 1.0
                effectiveReset = nil
            } else {
                effectiveRem = rem
                effectiveReset = data.secondaryResetsAt
            }
            secondaryRemaining = effectiveRem
            secondaryResetEffective = effectiveReset
            let pct = Int((effectiveRem * 100).rounded())
            secondarySummary = "周剩余 \(pct)%"

            buckets.append(QuotaBucket(
                id: "secondary",
                label: "7 天周窗口",
                remainingFraction: effectiveRem,
                resetDate: effectiveReset,
                windowMinutes: data.secondaryWindowMinutes,
                subtitle: effectiveReset != nil ? "重置于 \(TimeFormatters.exactResetClock(effectiveReset))" : "周窗口已重置"
            ))
        }

        // The ring must reflect the binding constraint: if the weekly window is lower than the 5h window
        // (e.g. weekly cap exhausted), Codex blocks usage even though the 5h window still has room.
        if let sRem = secondaryRemaining, let pRem = primaryRemaining, sRem < pRem {
            primaryRemaining = sRem
            primaryReset = secondaryResetEffective
            secondarySummary = sRem <= 0.005 ? "周额度已用尽" : "周额度紧张 · 剩余 \(Int((sRem * 100).rounded()))%"
        } else if primaryRemaining == nil, let sRem = secondaryRemaining {
            primaryRemaining = sRem
            primaryReset = secondaryResetEffective
        }

        // Weekly cap gone => the 5h window is effectively 0 too (Codex blocks all usage)
        if let sRem = secondaryRemaining, sRem <= 0.005,
           let idx = buckets.firstIndex(where: { $0.id == "primary" }) {
            buckets[idx] = QuotaBucket(
                id: "primary",
                label: buckets[idx].label,
                remainingFraction: 0,
                resetDate: secondaryResetEffective,
                windowMinutes: buckets[idx].windowMinutes,
                subtitle: "周额度耗尽，5 小时额度同步归零",
                isDisabled: true
            )
        }

        let primaryPctText: String
        if let rem = primaryRemaining {
            primaryPctText = "\(Int((rem * 100).rounded()))%"
        } else {
            primaryPctText = "--"
        }

        let timeText: String
        if let reset = primaryReset {
            timeText = TimeFormatters.shortCountdown(to: reset, now: now)
        } else if primaryRemaining == 1.0 {
            timeText = "满额"
        } else {
            timeText = "--"
        }

        let badge = data.planType.map { $0.capitalized }

        return ToolQuotaSnapshot(
            provider: .codex,
            status: .ok,
            planBadge: badge,
            primaryRemainingFraction: primaryRemaining,
            primaryValueText: primaryPctText,
            primaryUnitText: nil,
            primaryTimeText: timeText,
            primaryResetDate: primaryReset,
            secondarySummaryText: secondarySummary,
            buckets: buckets,
            workBuddyCumulativeDBCredits: nil,
            workBuddyTodayCredits: nil,
            workBuddyRecentSessions: [],
            updatedAt: data.timestamp,
            sourceNote: sourceNote
        )
    }

    private static func readLatestSessionRateLimits(root: URL) -> ParsedCodexLimits? {
        let fm = FileManager.default
        guard fm.fileExists(atPath: root.path) else { return nil }

        guard let enumerator = fm.enumerator(
            at: root,
            includingPropertiesForKeys: [.contentModificationDateKey, .isRegularFileKey],
            options: [.skipsHiddenFiles]
        ) else {
            return nil
        }

        var jsonlFiles: [(url: URL, modDate: Date)] = []
        for case let fileURL as URL in enumerator {
            guard fileURL.pathExtension == "jsonl" else { continue }
            let vals = try? fileURL.resourceValues(forKeys: [.contentModificationDateKey, .isRegularFileKey])
            if vals?.isRegularFile == true {
                jsonlFiles.append((fileURL, vals?.contentModificationDate ?? .distantPast))
            }
        }

        jsonlFiles.sort { $0.modDate > $1.modDate }

        let isoFormatter = ISO8601DateFormatter()
        isoFormatter.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
        let isoFallback = ISO8601DateFormatter()

        for entry in jsonlFiles.prefix(15) {
            guard let content = try? String(contentsOf: entry.url, encoding: .utf8) else { continue }
            let lines = content.split(separator: "\n", omittingEmptySubsequences: true)
            for lineSub in lines.reversed() {
                guard lineSub.contains("rate_limits") else { continue }
                guard let data = String(lineSub).data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
                      let payload = obj["payload"] as? [String: Any],
                      let rl = payload["rate_limits"] as? [String: Any]
                else { continue }

                if let parsed = parseRateLimitDict(rl, timestampStr: obj["timestamp"] as? String, fallbackDate: entry.modDate, iso: isoFormatter, isoFallback: isoFallback) {
                    return parsed
                }
            }
        }
        return nil
    }

    private static func parseRateLimitDict(
        _ rl: [String: Any],
        timestampStr: String?,
        fallbackDate: Date,
        iso: ISO8601DateFormatter,
        isoFallback: ISO8601DateFormatter
    ) -> ParsedCodexLimits? {
        let primary = rl["primary"] as? [String: Any]
        let secondary = rl["secondary"] as? [String: Any]
        if primary == nil && secondary == nil { return nil }

        let pUsed = numberValue(primary?["used_percent"] ?? primary?["usedPercent"])
        let pWin = intValue(primary?["window_minutes"] ?? primary?["windowDurationMins"])
        let pReset = dateValue(primary?["resets_at"] ?? primary?["resetsAt"])

        let sUsed = numberValue(secondary?["used_percent"] ?? secondary?["usedPercent"])
        let sWin = intValue(secondary?["window_minutes"] ?? secondary?["windowDurationMins"])
        let sReset = dateValue(secondary?["resets_at"] ?? secondary?["resetsAt"])

        guard pUsed != nil || sUsed != nil else { return nil }

        let ts: Date
        if let tsStr = timestampStr, let d = iso.date(from: tsStr) ?? isoFallback.date(from: tsStr) {
            ts = d
        } else {
            ts = fallbackDate
        }

        return ParsedCodexLimits(
            planType: (rl["plan_type"] ?? rl["planType"]) as? String,
            primaryUsedPercent: pUsed,
            primaryWindowMinutes: pWin,
            primaryResetsAt: pReset,
            secondaryUsedPercent: sUsed,
            secondaryWindowMinutes: sWin,
            secondaryResetsAt: sReset,
            timestamp: ts
        )
    }

    /// Official read-only JSON-RPC call to built-in or installed Codex CLI (`account/rateLimits/read`)
    private static func fetchViaReadOnlyAppServer() async -> ParsedCodexLimits? {
        let candidates = [
            "/Applications/ChatGPT.app/Contents/Resources/codex-cli/CodexCLI.app/Contents/MacOS/codex",
            "/opt/homebrew/bin/codex",
            "/usr/local/bin/codex",
            FileManager.default.homeDirectoryForCurrentUser.appendingPathComponent(".local/bin/codex").path
        ]
        guard let binary = candidates.first(where: { FileManager.default.isExecutableFile(atPath: $0) }) else {
            return nil
        }

        return await Task.detached(priority: .utility) { () -> ParsedCodexLimits? in
            let proc = Process()
            proc.executableURL = URL(fileURLWithPath: binary)
            proc.arguments = ["-s", "read-only", "-a", "never", "app-server"]

            let inPipe = Pipe()
            let outPipe = Pipe()
            let errPipe = Pipe()
            proc.standardInput = inPipe
            proc.standardOutput = outPipe
            proc.standardError = errPipe

            do {
                try proc.run()
            } catch {
                return nil
            }

            let initReq = #"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"clientInfo":{"name":"notch-ai-quota","version":"1.0.0"}}}"# + "\n"
            let rlReq = #"{"jsonrpc":"2.0","id":2,"method":"account/rateLimits/read","params":{}}"# + "\n"

            if let d1 = initReq.data(using: .utf8) { inPipe.fileHandleForWriting.write(d1) }
            if let d2 = rlReq.data(using: .utf8) { inPipe.fileHandleForWriting.write(d2) }
            try? inPipe.fileHandleForWriting.close()

            let deadline = Date().addingTimeInterval(4.5)
            var collected = Data()
            let handle = outPipe.fileHandleForReading

            while Date() < deadline {
                let chunk = handle.availableData
                if chunk.isEmpty {
                    if !proc.isRunning { break }
                    try? await Task.sleep(nanoseconds: 50_000_000)
                    continue
                }
                collected.append(chunk)
                if let text = String(data: collected, encoding: .utf8),
                   text.contains(#""id":2"#) || text.contains(#""id": 2"#) {
                    break
                }
            }

            if proc.isRunning {
                proc.terminate()
            }

            guard let output = String(data: collected, encoding: .utf8) else { return nil }
            let iso = ISO8601DateFormatter()
            let isoFallback = ISO8601DateFormatter()

            for line in output.split(separator: "\n") {
                guard let lineData = String(line).data(using: .utf8),
                      let obj = try? JSONSerialization.jsonObject(with: lineData) as? [String: Any],
                      let idVal = intValue(obj["id"]), idVal == 2,
                      let result = obj["result"] as? [String: Any]
                else { continue }

                let rlDict = (result["rateLimits"] as? [String: Any])
                    ?? (result["rate_limits"] as? [String: Any])
                    ?? result

                if let parsed = parseRateLimitDict(rlDict, timestampStr: nil, fallbackDate: Date(), iso: iso, isoFallback: isoFallback) {
                    return parsed
                }
            }
            return nil
        }.value
    }

    private static func numberValue(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let s = any as? String { return Double(s) }
        return nil
    }

    private static func intValue(_ any: Any?) -> Int? {
        if let i = any as? Int { return i }
        if let d = any as? Double { return Int(d) }
        if let s = any as? String { return Int(s) }
        return nil
    }

    private static func dateValue(_ any: Any?) -> Date? {
        if let ts = numberValue(any), ts > 1_000_000_000 {
            // Handle both seconds and milliseconds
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
