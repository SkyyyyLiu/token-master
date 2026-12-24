import Foundation

final class AntigravityQuotaProvider {
    private static let installCommand = "curl -fsSL https://antigravity.google/cli/install.sh | bash && agy login"

    func fetch(customCLIPath: String = "") async -> ToolQuotaSnapshot {
        let now = Date()

        guard let agyPath = Self.findAgyBinary(customPath: customCLIPath) else {
            return ToolQuotaSnapshot(
                provider: .antigravity,
                status: .needsSetup(
                    title: "需安装官方 agy CLI 获取实时额度",
                    hint: "Antigravity Pro 实时额度通过官方 CLI `agy usage --json` 读取。复制下方命令在终端运行一次即可。",
                    actionCommand: Self.installCommand
                ),
                planBadge: "Pro",
                primaryRemainingFraction: nil,
                primaryValueText: "未配置",
                primaryUnitText: nil,
                primaryTimeText: "需agy",
                primaryResetDate: nil,
                secondarySummaryText: "点此查看安装引导",
                buckets: [],
                workBuddyCumulativeDBCredits: nil,
                workBuddyTodayCredits: nil,
                workBuddyRecentSessions: [],
                updatedAt: now,
                sourceNote: "未检测到 agy CLI"
            )
        }

        let execResult = await Task.detached(priority: .utility) {
            Self.runAgyUsage(binary: agyPath)
        }.value

        switch execResult {
        case .success(let rawData):
            if let snapshot = Self.parseUsageJSON(rawData, now: now) {
                return snapshot
            }
            let preview = String(data: rawData.prefix(220), encoding: .utf8) ?? ""
            return ToolQuotaSnapshot(
                provider: .antigravity,
                status: .error("agy usage 返回格式暂未识别：\(preview)"),
                planBadge: "Pro",
                primaryRemainingFraction: nil,
                primaryValueText: "--",
                primaryUnitText: nil,
                primaryTimeText: "--",
                primaryResetDate: nil,
                secondarySummaryText: "请点此查看详情",
                buckets: [],
                workBuddyCumulativeDBCredits: nil,
                workBuddyTodayCredits: nil,
                workBuddyRecentSessions: [],
                updatedAt: now,
                sourceNote: "agy usage --json"
            )

        case .notLoggedIn(let msg):
            return ToolQuotaSnapshot(
                provider: .antigravity,
                status: .needsSetup(
                    title: "agy CLI 尚未登录",
                    hint: msg.isEmpty ? "请在终端运行 `agy login` 完成 Google Pro 账号登录，然后点击刷新。" : msg,
                    actionCommand: "\(agyPath) login"
                ),
                planBadge: "Pro",
                primaryRemainingFraction: nil,
                primaryValueText: "需登录",
                primaryUnitText: nil,
                primaryTimeText: "--",
                primaryResetDate: nil,
                secondarySummaryText: "运行 agy login",
                buckets: [],
                workBuddyCumulativeDBCredits: nil,
                workBuddyTodayCredits: nil,
                workBuddyRecentSessions: [],
                updatedAt: now,
                sourceNote: agyPath
            )

        case .failure(let err):
            return ToolQuotaSnapshot(
                provider: .antigravity,
                status: .error(err),
                planBadge: "Pro",
                primaryRemainingFraction: nil,
                primaryValueText: "--",
                primaryUnitText: nil,
                primaryTimeText: "--",
                primaryResetDate: nil,
                secondarySummaryText: "拉取失败，点击重试",
                buckets: [],
                workBuddyCumulativeDBCredits: nil,
                workBuddyTodayCredits: nil,
                workBuddyRecentSessions: [],
                updatedAt: now,
                sourceNote: agyPath
            )
        }
    }

    private enum ExecOutcome {
        case success(Data)
        case notLoggedIn(String)
        case failure(String)
    }

    static func findAgyBinary(customPath: String) -> String? {
        let fm = FileManager.default
        let home = fm.homeDirectoryForCurrentUser.path
        var candidates: [String] = []
        let trimmed = customPath.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty {
            candidates.append(trimmed)
        }
        candidates.append(contentsOf: [
            "\(home)/.local/bin/agy",
            "/opt/homebrew/bin/agy",
            "/usr/local/bin/agy",
            "\(home)/.antigravity/antigravity/bin/agy",
            "\(home)/.gemini/antigravity/bin/agy"
        ])
        return candidates.first { fm.isExecutableFile(atPath: $0) }
    }

    private static func runAgyUsage(binary: String) -> ExecOutcome {
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: binary)
        proc.arguments = ["usage", "--json"]
        var env = ProcessInfo.processInfo.environment
        let home = FileManager.default.homeDirectoryForCurrentUser.path
        let extraPath = "\(home)/.local/bin:/opt/homebrew/bin:/usr/local/bin"
        env["PATH"] = extraPath + ":" + (env["PATH"] ?? "/usr/bin:/bin")
        proc.environment = env

        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe

        do {
            try proc.run()
        } catch {
            return .failure("启动 agy 失败：\(error.localizedDescription)")
        }

        let deadline = Date().addingTimeInterval(25.0)
        while proc.isRunning && Date() < deadline {
            Thread.sleep(forTimeInterval: 0.05)
        }
        if proc.isRunning {
            proc.terminate()
            return .failure("agy usage --json 执行超时")
        }

        let outData = outPipe.fileHandleForReading.readDataToEndOfFile()
        let errData = errPipe.fileHandleForReading.readDataToEndOfFile()
        let errText = String(data: errData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let outText = String(data: outData, encoding: .utf8)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""

        let combinedLower = (errText + " " + outText).lowercased()
        if proc.terminationStatus != 0 {
            if combinedLower.contains("login") || combinedLower.contains("auth") || combinedLower.contains("sign in") || combinedLower.contains("unauthenticated") {
                return .notLoggedIn(errText.isEmpty ? outText : errText)
            }
            return .failure(errText.isEmpty ? "agy 退出码 \(proc.terminationStatus)" : errText)
        }

        guard !outData.isEmpty else {
            return .failure("agy usage --json 未返回数据")
        }
        return .success(outData)
    }

    /// Parses official `agy usage --json` (v1.6.x `command.data.groups[].buckets[]`) plus fallback shapes
    private static func parseUsageJSON(_ data: Data, now: Date) -> ToolQuotaSnapshot? {
        guard let root = try? JSONSerialization.jsonObject(with: data) as? [String: Any] else { return nil }

        var buckets: [QuotaBucket] = []
        var planBadge = "Pro"

        // Primary official v1.6.x structure: root["command"]["data"]["groups"][i]["buckets"][j]
        if let command = root["command"] as? [String: Any],
           let cmdData = command["data"] as? [String: Any],
           let groups = cmdData["groups"] as? [[String: Any]] {
            for (gIdx, group) in groups.enumerated() {
                let rawGroupName = (group["name"] as? String) ?? "模型组 \(gIdx + 1)"
                let shortGroup = Self.shortenGroupName(rawGroupName)
                if let groupBuckets = group["buckets"] as? [[String: Any]] {
                    var groupParsed: [QuotaBucket] = []
                    // Sort so 5h window appears before weekly within each group
                    let sortedRaw = groupBuckets.sorted { a, b in
                        let wa = (a["window"] as? String) ?? ""
                        let wb = (b["window"] as? String) ?? ""
                        if wa == "5h" && wb != "5h" { return true }
                        if wb == "5h" && wa != "5h" { return false }
                        return false
                    }
                    for (bIdx, bItem) in sortedRaw.enumerated() {
                        if let parsed = parseGroupBucket(bItem, groupShortName: shortGroup, index: gIdx * 10 + bIdx, now: now) {
                            groupParsed.append(parsed)
                        }
                    }

                    // If this model group's weekly cap is exhausted, EVERY window in the group is effectively 0.
                    // The CLI keeps a stale "98%" on the disabled 5h bucket — never trust it.
                    let weeklyExhausted = groupParsed.contains { $0.windowMinutes == 10080 && $0.remainingFraction <= 0.005 }
                    for b in groupParsed {
                        if weeklyExhausted && b.windowMinutes != 10080 {
                            buckets.append(QuotaBucket(
                                id: b.id,
                                label: b.label,
                                remainingFraction: 0,
                                resetDate: groupParsed.first(where: { $0.windowMinutes == 10080 })?.resetDate,
                                windowMinutes: b.windowMinutes,
                                subtitle: "周额度耗尽，该组 5 小时额度同步归零",
                                isDisabled: true
                            ))
                        } else {
                            buckets.append(b)
                        }
                    }
                }
            }
        }

        // Fallback shapes for older/other CLI versions
        if buckets.isEmpty {
            let arrayKeys = ["buckets", "quotas", "models", "modelGroups", "model_groups", "pools", "groups", "limits"]
            for key in arrayKeys {
                if let arr = root[key] as? [[String: Any]] {
                    for (idx, item) in arr.enumerated() {
                        if let b = parseGroupBucket(item, groupShortName: nil, index: idx, now: now) {
                            buckets.append(b)
                        }
                    }
                }
            }
        }

        if let plan = (root["plan"] ?? root["planName"] ?? root["tier"]) as? String, !plan.isEmpty {
            planBadge = plan.replacingOccurrences(of: "Google AI ", with: "")
        }

        guard !buckets.isEmpty else { return nil }

        // Choose the most informative primary ring bucket.
        // IMPORTANT: ignore buckets flagged `disabled` (e.g. Gemini 5h limit shows a stale 98% while the weekly cap is 0%).
        // The real binding constraint is the lowest *active* window across all model groups; ties prefer the 5h window.
        // Primary ring = the binding (lowest) window across all model groups. Exhausted groups now report 0 for
        // every window, so no stale reading can leak through. Ties prefer the window that has a reset date.
        let primary: QuotaBucket = buckets.min(by: { a, b in
            if abs(a.remainingFraction - b.remainingFraction) > 0.0005 {
                return a.remainingFraction < b.remainingFraction
            }
            if (a.resetDate != nil) != (b.resetDate != nil) { return a.resetDate != nil }
            return (a.windowMinutes ?? 99999) > (b.windowMinutes ?? 99999)
        }) ?? buckets[0]

        let secondaryText: String
        if primary.windowMinutes == 10080 {
            secondaryText = primary.remainingFraction <= 0.005
                ? "\(primary.label.components(separatedBy: " · ").first ?? "") 周额度已用尽"
                : "\(primary.label.components(separatedBy: " · ").first ?? "") 周剩余"
        } else if let matchingWeekly = buckets.first(where: { $0.windowMinutes == 10080 && !$0.isDisabled && $0.id.hasPrefix(primary.id.split(separator: "-").first.map(String.init) ?? "") }) {
            secondaryText = "周剩余 \(matchingWeekly.remainingPercent)%"
        } else if let reset = primary.resetDate {
            secondaryText = "重置于 \(TimeFormatters.exactResetClock(reset))"
        } else {
            secondaryText = "额度充足"
        }

        let timeText: String
        if let reset = primary.resetDate {
            timeText = TimeFormatters.shortCountdown(to: reset, now: now)
        } else if primary.remainingFraction >= 0.995 {
            timeText = "满额"
        } else {
            timeText = "--"
        }

        return ToolQuotaSnapshot(
            provider: .antigravity,
            status: .ok,
            planBadge: planBadge,
            primaryRemainingFraction: primary.remainingFraction,
            primaryValueText: "\(primary.remainingPercent)%",
            primaryUnitText: nil,
            primaryTimeText: timeText,
            primaryResetDate: primary.resetDate,
            secondarySummaryText: secondaryText,
            buckets: buckets,
            workBuddyCumulativeDBCredits: nil,
            workBuddyTodayCredits: nil,
            workBuddyRecentSessions: [],
            updatedAt: now,
            sourceNote: "官方 agy usage --json 实时同步"
        )
    }

    private static func shortenGroupName(_ name: String) -> String {
        let low = name.lowercased()
        if low.contains("gemini") { return "Gemini" }
        if low.contains("claude") || low.contains("gpt") { return "Claude/GPT" }
        return name
    }

    private static func parseGroupBucket(_ item: [String: Any], groupShortName: String?, index: Int, now: Date) -> QuotaBucket? {
        guard let fracRaw = doubleVal(
            item["remaining_fraction"] ?? item["remainingFraction"] ?? item["remainingRatio"] ?? item["remaining_percent"] ?? item["remainingPercent"]
        ) else {
            return nil
        }

        let frac = max(0.0, min(1.0, fracRaw > 1.0 ? fracRaw / 100.0 : fracRaw))
        let windowStr = (item["window"] as? String)?.lowercased() ?? ""
        let windowMinutes: Int?
        let windowTitle: String
        if windowStr == "5h" || (item["id"] as? String)?.contains("5h") == true {
            windowMinutes = 300
            windowTitle = "5小时窗口"
        } else if windowStr == "weekly" || (item["id"] as? String)?.contains("weekly") == true {
            windowMinutes = 10080
            windowTitle = "7天周窗口"
        } else {
            windowMinutes = nil
            windowTitle = (item["name"] as? String) ?? "额度窗口"
        }

        let label: String
        if let g = groupShortName {
            label = "\(g) · \(windowTitle)"
        } else {
            label = windowTitle
        }

        let resetDate = parseDate(
            item["reset_time"] ?? item["resetTime"] ?? item["reset_at"] ?? item["resetAt"] ?? item["resets_at"],
            relativeSeconds: doubleVal(item["reset_in_seconds"] ?? item["resetInSeconds"]),
            now: now
        )

        let isDisabled = (item["disabled"] as? Bool) ?? false
        let subtitle: String
        if isDisabled {
            subtitle = "已停用 · 周额度耗尽，5 小时限额暂不适用"
        } else if let reset = resetDate {
            subtitle = "重置于 \(TimeFormatters.exactResetClock(reset))"
        } else if frac >= 0.995 {
            subtitle = "满额可用，尚未开始计时"
        } else {
            subtitle = (item["description"] as? String) ?? "正常使用中"
        }

        let bid = (item["id"] as? String) ?? "\(groupShortName ?? "agy")-\(index)"
        return QuotaBucket(
            id: bid,
            label: label,
            remainingFraction: frac,
            resetDate: resetDate,
            windowMinutes: windowMinutes,
            subtitle: subtitle,
            isDisabled: isDisabled
        )
    }

    private static func doubleVal(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let s = any as? String { return Double(s.replacingOccurrences(of: "%", with: "")) }
        return nil
    }

    private static func parseDate(_ any: Any?, relativeSeconds: Double?, now: Date) -> Date? {
        if let rel = relativeSeconds, rel > 0 {
            return now.addingTimeInterval(rel)
        }
        if let ts = doubleVal(any), ts > 1_000_000_000 {
            return ts > 10_000_000_000 ? Date(timeIntervalSince1970: ts / 1000.0) : Date(timeIntervalSince1970: ts)
        }
        if let str = any as? String, !str.isEmpty {
            let iso = ISO8601DateFormatter()
            iso.formatOptions = [.withInternetDateTime, .withFractionalSeconds]
            if let d = iso.date(from: str) { return d }
            return ISO8601DateFormatter().date(from: str)
        }
        return nil
    }
}
