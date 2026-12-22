import Foundation

final class DeepSeekQuotaProvider {
    static let keychainAccount = "deepseek_api_key"
    private static let endpoint = URL(string: "https://api.deepseek.com/user/balance")!

    static func resolveAPIKey() -> String? {
        if let saved = KeychainHelper.load(account: keychainAccount), !saved.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return saved.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        if let envKey = ProcessInfo.processInfo.environment["DEEPSEEK_API_KEY"], !envKey.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
            return envKey.trimmingCharacters(in: .whitespacesAndNewlines)
        }
        return nil
    }

    func fetch() async -> ToolQuotaSnapshot {
        let now = Date()

        guard let apiKey = Self.resolveAPIKey() else {
            return ToolQuotaSnapshot(
                provider: .deepseek,
                status: .needsSetup(
                    title: "配置 DeepSeek API Key",
                    hint: "粘贴你的 DeepSeek API Key（将安全保存在本机 macOS 系统钥匙串中），即可通过官方接口实时查询余额与赠送明细。",
                    actionCommand: nil
                ),
                planBadge: "API",
                primaryRemainingFraction: nil,
                primaryValueText: "填Key",
                primaryUnitText: nil,
                primaryTimeText: "API",
                primaryResetDate: nil,
                secondarySummaryText: "点此配置 API Key",
                buckets: [],
                workBuddyCumulativeDBCredits: nil,
                workBuddyTodayCredits: nil,
                workBuddyRecentSessions: [],
                deepSeekBalance: nil,
                updatedAt: now,
                sourceNote: "未配置 DeepSeek API Key"
            )
        }

        var request = URLRequest(url: Self.endpoint, timeoutInterval: 10)
        request.httpMethod = "GET"
        request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        do {
            let (data, response) = try await URLSession.shared.data(for: request)
            guard let http = response as? HTTPURLResponse else {
                return errorSnapshot("网络响应异常", now: now)
            }
            if http.statusCode == 401 || http.statusCode == 403 {
                return ToolQuotaSnapshot(
                    provider: .deepseek,
                    status: .needsSetup(
                        title: "DeepSeek API Key 无效或已过期",
                        hint: "官方接口返回 HTTP \(http.statusCode)，请在下方重新输入有效的 DeepSeek API Key。",
                        actionCommand: nil
                    ),
                    planBadge: "API",
                    primaryRemainingFraction: nil,
                    primaryValueText: "鉴权失败",
                    primaryUnitText: nil,
                    primaryTimeText: "重填",
                    primaryResetDate: nil,
                    secondarySummaryText: "请更新 API Key",
                    buckets: [],
                    workBuddyCumulativeDBCredits: nil,
                    workBuddyTodayCredits: nil,
                    workBuddyRecentSessions: [],
                    deepSeekBalance: nil,
                    updatedAt: now,
                    sourceNote: "HTTP \(http.statusCode)"
                )
            }
            guard (200..<300).contains(http.statusCode) else {
                return errorSnapshot("DeepSeek API 返回 HTTP \(http.statusCode)", now: now)
            }

            guard let json = try JSONSerialization.jsonObject(with: data) as? [String: Any] else {
                return errorSnapshot("余额 JSON 解析失败", now: now)
            }

            let isAvailable = (json["is_available"] as? Bool) ?? true
            let rawInfos = (json["balance_infos"] as? [[String: Any]]) ?? []

            var parsedInfos: [DeepSeekBalanceDetail] = []
            for item in rawInfos {
                let currency = (item["currency"] as? String) ?? "CNY"
                let total = Self.doubleVal(item["total_balance"]) ?? 0
                let granted = Self.doubleVal(item["granted_balance"]) ?? 0
                let toppedUp = Self.doubleVal(item["topped_up_balance"]) ?? 0
                parsedInfos.append(DeepSeekBalanceDetail(
                    isAvailable: isAvailable,
                    currency: currency,
                    totalBalance: total,
                    grantedBalance: granted,
                    toppedUpBalance: toppedUp
                ))
            }

            // Pick CNY first if present (or non-zero currency), else first available info
            let primaryInfo = parsedInfos.first(where: { $0.currency.uppercased() == "CNY" && $0.totalBalance > 0 })
                ?? parsedInfos.first(where: { $0.totalBalance > 0 })
                ?? parsedInfos.first
                ?? DeepSeekBalanceDetail(isAvailable: isAvailable, currency: "CNY", totalBalance: 0, grantedBalance: 0, toppedUpBalance: 0)

            // DeepSeek is prepaid balance (not a percentage quota):
            // Show a crisp full ocean-blue ring when healthy (>= 10), and urgent breathing red ring when low (< 10 or unavailable).
            let fraction: Double = (!primaryInfo.isAvailable || primaryInfo.totalBalance <= 0) ? 0.08 : 1.0

            let compactVal = Self.compactMoney(primaryInfo.totalBalance, symbol: primaryInfo.currencySymbol)

            var buckets: [QuotaBucket] = []
            for info in parsedInfos {
                buckets.append(QuotaBucket(
                    id: "ds-\(info.currency)",
                    label: "\(info.currency) 账户余额",
                    remainingFraction: info.totalBalance <= 0 ? 0.0 : 1.0,
                    resetDate: nil,
                    windowMinutes: nil,
                    subtitle: "总计 \(info.formatted(info.totalBalance)) · 充值 \(info.formatted(info.toppedUpBalance)) · 赠送 \(info.formatted(info.grantedBalance))"
                ))
            }

            let secondary: String
            if !primaryInfo.isAvailable {
                secondary = "余额不足，暂停调用"
            } else if primaryInfo.totalBalance < 10.0 {
                secondary = "余额低于 \(primaryInfo.currencySymbol)10，请及时充值"
            } else if primaryInfo.grantedBalance > 0 {
                secondary = "含赠金 \(primaryInfo.formatted(primaryInfo.grantedBalance))"
            } else {
                secondary = "充值余额 \(primaryInfo.formatted(primaryInfo.toppedUpBalance))"
            }

            let spendSummary = DeepSeekSpendTracker.shared.recordAndSummarize(
                currency: primaryInfo.currency,
                totalBalance: primaryInfo.totalBalance,
                now: now
            )

            return ToolQuotaSnapshot(
                provider: .deepseek,
                status: .ok,
                planBadge: "API · \(primaryInfo.currency)",
                primaryRemainingFraction: fraction,
                primaryValueText: compactVal,
                primaryUnitText: nil,
                primaryTimeText: primaryInfo.isAvailable ? (primaryInfo.totalBalance < 10.0 ? "低额" : "余额") : "欠费",
                primaryResetDate: nil,
                secondarySummaryText: secondary,
                buckets: buckets,
                workBuddyCumulativeDBCredits: nil,
                workBuddyTodayCredits: nil,
                workBuddyRecentSessions: [],
                deepSeekBalance: primaryInfo,
                deepSeekSpend: spendSummary,
                updatedAt: now,
                sourceNote: "官方 api.deepseek.com/user/balance 实时同步"
            )
        } catch {
            return errorSnapshot("请求失败：\(error.localizedDescription)", now: now)
        }
    }

    private func errorSnapshot(_ message: String, now: Date) -> ToolQuotaSnapshot {
        ToolQuotaSnapshot(
            provider: .deepseek,
            status: .error(message),
            planBadge: "API",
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
            deepSeekBalance: nil,
            updatedAt: now,
            sourceNote: "api.deepseek.com"
        )
    }

    private static func compactMoney(_ amount: Double, symbol: String) -> String {
        if amount >= 1000 {
            return "\(symbol)\(String(format: "%.0f", amount))"
        } else if amount >= 100 {
            return "\(symbol)\(String(format: "%.1f", amount))"
        } else {
            return "\(symbol)\(String(format: "%.2f", amount))"
        }
    }

    private static func doubleVal(_ any: Any?) -> Double? {
        if let d = any as? Double { return d }
        if let i = any as? Int { return Double(i) }
        if let s = any as? String { return Double(s) }
        return nil
    }
}
