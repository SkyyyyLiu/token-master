import Foundation
import Darwin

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
                return Self.buildSnapshot(from: live, sourceNote: "Codex 官方只读接口实时同步", now: Date())
            }
        }

        if let local = localResult {
            return Self.buildSnapshot(from: local, sourceNote: "本地 ~/.codex 会话额度记录", now: Date())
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

    struct ParsedCodexLimits {
        let planType: String?
        let primaryUsedPercent: Double?
        let primaryWindowMinutes: Int?
        let primaryResetsAt: Date?
        let secondaryUsedPercent: Double?
        let secondaryWindowMinutes: Int?
        let secondaryResetsAt: Date?
        let timestamp: Date
        var primaryDisabled: Bool = false
        var secondaryDisabled: Bool = false
    }

    /// Actual shortest applicable window drives the ring. Only a confirmed exhausted
    /// longer window from the same account blocks a shorter one (never a lower positive balance).
    static func buildSnapshot(from data: ParsedCodexLimits, sourceNote: String, now: Date) -> ToolQuotaSnapshot {
        struct Reading {
            let bucket: QuotaBucket
            let minutes: Int
            let title: String
            let expired: Bool
            let disabled: Bool
        }
        let cached = now.timeIntervalSince(data.timestamp) > 300
        func makeReading(id: String, used: Double?, duration: Int?, defaultDuration: Int, reset: Date?, disabled: Bool) -> Reading? {
            guard let used, used.isFinite, used >= 0, used <= 100 else { return nil }
            let minutes = (duration ?? 0) > 0 ? duration! : defaultDuration
            let title: String
            switch minutes {
            case 10080: title = "周"
            case let m where m % 1440 == 0: title = "\(m / 1440) 天"
            case let m where m % 60 == 0: title = "\(m / 60) 小时"
            default: title = "\(minutes) 分钟"
            }
            let expired = reset.map { $0 <= now } ?? false
            let unavailable = expired || disabled
            let subtitle: String
            if disabled { subtitle = "该窗口未启用" }
            else if expired { subtitle = "重置时间已到，等待实时确认" }
            else if let reset { subtitle = "重置于 \(TimeFormatters.exactResetClock(reset))" }
            else { subtitle = "尚无重置时间" }
            return Reading(
                bucket: QuotaBucket(id: id, label: title + "窗口",
                                    remainingFraction: unavailable ? 0 : (100 - used) / 100,
                                    resetDate: unavailable ? nil : reset, windowMinutes: minutes,
                                    subtitle: subtitle, isDisabled: disabled, isUnavailable: unavailable),
                minutes: minutes, title: title, expired: expired, disabled: disabled
            )
        }

        let readings = [
            makeReading(id: "primary", used: data.primaryUsedPercent, duration: data.primaryWindowMinutes,
                        defaultDuration: 300, reset: data.primaryResetsAt, disabled: data.primaryDisabled),
            makeReading(id: "secondary", used: data.secondaryUsedPercent, duration: data.secondaryWindowMinutes,
                        defaultDuration: 10080, reset: data.secondaryResetsAt, disabled: data.secondaryDisabled)
        ].compactMap { $0 }.sorted { $0.minutes < $1.minutes }
        var buckets = readings.map { $0.bucket }
        var primaryRemaining: Double?
        var primaryReset: Date?
        var secondarySummary = "无有效额度窗口"

        // An expired known short window is not absent; do not silently fall back or infer 100%.
        if let shortest = readings.first(where: { !$0.disabled }) {
            let otherReadings = readings.filter { $0.bucket.id != shortest.bucket.id && !$0.disabled }
            let blockedBy = otherReadings.filter {
                $0.minutes > shortest.minutes && !$0.expired && $0.bucket.remainingFraction == 0
            }
            if !blockedBy.isEmpty {
                let exhausted = readings.filter { !$0.disabled && !$0.expired && $0.bucket.remainingFraction == 0 }
                primaryRemaining = 0
                // Effective recovery requires every exhausted window to refill, not merely the first one.
                primaryReset = exhausted.allSatisfy { $0.bucket.resetDate != nil }
                    ? exhausted.compactMap { $0.bucket.resetDate }.max() : nil
                let names = blockedBy.map { $0.title }.joined(separator: " / ")
                secondarySummary = names + "额度已耗尽 · 短窗受限"
                if let index = buckets.firstIndex(where: { $0.id == shortest.bucket.id }) {
                    buckets[index] = QuotaBucket(id: shortest.bucket.id, label: shortest.bucket.label,
                                                remainingFraction: 0, resetDate: nil, windowMinutes: shortest.minutes,
                                                subtitle: names + "额度耗尽，短窗暂不可用", isDisabled: true)
                }
            } else if shortest.expired {
                secondarySummary = shortest.title + "额度待实时确认"
            } else {
                primaryRemaining = shortest.bucket.remainingFraction
                primaryReset = shortest.bucket.resetDate
                if let next = otherReadings.first {
                    secondarySummary = next.expired ? next.title + "额度待确认"
                        : next.title + "剩余 " + percentageText(next.bucket.remainingFraction)
                } else {
                    secondarySummary = shortest.title + "额度"
                }
            }
        }

        if cached { secondarySummary += " · 旧记录" }
        let primaryPctText = primaryRemaining.map {
            (cached ? "≈" : "") + percentageText($0)
        } ?? "待确认"
        let timeText: String
        if let reset = primaryReset {
            timeText = TimeFormatters.shortCountdown(to: reset, now: now)
        } else if primaryRemaining == nil {
            timeText = "待刷新"
        } else if primaryRemaining == 1.0 && !cached {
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
            sourceNote: cached ? sourceNote + "（最后读数超过 5 分钟）" : sourceNote
        )
    }

    private static func percentageText(_ remaining: Double) -> String {
        if remaining > 0 && remaining < 0.01 { return "<1%" }
        return "\(Int((remaining * 100).rounded()))%"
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
            timestamp: ts,
            primaryDisabled: (primary?["disabled"] ?? primary?["isDisabled"]) as? Bool ?? false,
            secondaryDisabled: (secondary?["disabled"] ?? secondary?["isDisabled"]) as? Bool ?? false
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
            proc.standardInput = inPipe
            proc.standardOutput = outPipe
            proc.standardError = FileHandle.nullDevice

            do {
                try proc.run()
            } catch {
                return nil
            }

            defer {
                try? inPipe.fileHandleForWriting.close()
                if proc.isRunning { proc.terminate() }
            }
            let handle = outPipe.fileHandleForReading
            var buffer = Data()
            func send(_ message: String) throws {
                try inPipe.fileHandleForWriting.write(contentsOf: Data((message + "\n").utf8))
            }
            func receive(id: Int, seconds: TimeInterval) -> [String: Any]? {
                let deadline = Date().addingTimeInterval(seconds)
                while Date() < deadline {
                    while let newline = buffer.firstIndex(of: 10) {
                        let line = Data(buffer.prefix(upTo: newline))
                        buffer.removeSubrange(...newline)
                        if let obj = try? JSONSerialization.jsonObject(with: line) as? [String: Any],
                           intValue(obj["id"]) == id { return obj }
                    }
                    let remaining = max(1, Int32(deadline.timeIntervalSinceNow * 1000))
                    var fd = pollfd(fd: handle.fileDescriptor, events: Int16(POLLIN), revents: 0)
                    let ready = Darwin.poll(&fd, 1, remaining)
                    guard ready > 0 else { return nil }
                    // FileHandle.read(upToCount:) may wait for additional bytes on a pipe.
                    // POSIX read after poll returns available bytes without waiting for EOF.
                    var bytes = [UInt8](repeating: 0, count: 32768)
                    let count = bytes.withUnsafeMutableBytes {
                        Darwin.read(handle.fileDescriptor, $0.baseAddress, $0.count)
                    }
                    guard count > 0 else { return nil }
                    buffer.append(contentsOf: bytes.prefix(count))
                }
                return nil
            }
            do {
                try send(#"{"jsonrpc":"2.0","id":1,"method":"initialize","params":{"clientInfo":{"name":"notch-ai-quota","version":"1.0.0"}}}"#)
                guard let initialization = receive(id: 1, seconds: 5), initialization["error"] == nil else { return nil }
                try send(#"{"jsonrpc":"2.0","method":"initialized"}"#)
                try send(#"{"jsonrpc":"2.0","id":2,"method":"account/rateLimits/read","params":{}}"#)
                guard let response = receive(id: 2, seconds: 10),
                      let result = response["result"] as? [String: Any] else { return nil }
                let rlDict = (result["rateLimits"] as? [String: Any])
                    ?? (result["rate_limits"] as? [String: Any]) ?? result
                return parseRateLimitDict(rlDict, timestampStr: nil, fallbackDate: Date(),
                                          iso: ISO8601DateFormatter(), isoFallback: ISO8601DateFormatter())
            } catch {
                return nil
            }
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
