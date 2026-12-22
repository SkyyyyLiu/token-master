import Foundation
import SQLite3

final class WorkBuddyQuotaProvider {
    private let dbPath: String

    init() {
        self.dbPath = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".workbuddy/workbuddy.db").path
    }

    struct DBStats {
        let cumulativeCredits: Double
        let todayCredits: Double
        let recentSessions: [WorkBuddySessionItem]
    }

    func fetch(anchor: WorkBuddyAnchor?) async -> ToolQuotaSnapshot {
        let now = Date()

        let stats = await Task.detached(priority: .utility) { [dbPath] in
            Self.readDatabaseStats(dbPath: dbPath, now: now)
        }.value

        guard let stats = stats else {
            return ToolQuotaSnapshot(
                provider: .workbuddy,
                status: .error("未找到 ~/.workbuddy/workbuddy.db"),
                planBadge: "积分制",
                primaryRemainingFraction: nil,
                primaryValueText: "--",
                primaryUnitText: "积分",
                primaryTimeText: "--",
                primaryResetDate: nil,
                secondarySummaryText: "请先启动 WorkBuddy",
                buckets: [],
                workBuddyCumulativeDBCredits: nil,
                workBuddyTodayCredits: nil,
                workBuddyRecentSessions: [],
                updatedAt: now,
                sourceNote: "本地数据库不可用"
            )
        }

        if let anchor = anchor {
            let delta = max(0, stats.cumulativeCredits - anchor.baselineDBCumulativeCredits)
            let remaining = max(0, anchor.remainingCredits - delta)
            let denom = max(1, anchor.totalPlanCredits)
            let fraction = max(0, min(1, remaining / denom))

            let timeText: String
            let secondary: String
            if let exp = anchor.expiresAt {
                let days = max(0, Int(ceil(exp.timeIntervalSince(now) / 86400.0)))
                timeText = days > 0 ? "\(days)d" : "已到期"
                secondary = "有效期至 \(TimeFormatters.shortDate(exp))"
            } else {
                timeText = "积分"
                secondary = "今日已耗 \(TimeFormatters.formatCredits(stats.todayCredits))"
            }

            return ToolQuotaSnapshot(
                provider: .workbuddy,
                status: .ok,
                planBadge: "积分制",
                primaryRemainingFraction: fraction,
                primaryValueText: TimeFormatters.compactCredits(remaining),
                primaryUnitText: "积分",
                primaryTimeText: timeText,
                primaryResetDate: anchor.expiresAt,
                secondarySummaryText: secondary,
                buckets: [
                    QuotaBucket(
                        id: "wb-credits",
                        label: "套餐剩余积分",
                        remainingFraction: fraction,
                        resetDate: anchor.expiresAt,
                        windowMinutes: nil,
                        subtitle: "校准后已扣减 \(String(format: "%.1f", delta)) 积分"
                    )
                ],
                workBuddyRemainingCredits: remaining,
                workBuddyCumulativeDBCredits: stats.cumulativeCredits,
                workBuddyTodayCredits: stats.todayCredits,
                workBuddyRecentSessions: stats.recentSessions,
                updatedAt: now,
                sourceNote: "本地 workbuddy.db 实时扣减"
            )
        } else {
            // Not yet calibrated — still show real local today usage & prompt quick calibration
            return ToolQuotaSnapshot(
                provider: .workbuddy,
                status: .needsCalibration(
                    hint: "请点开 WorkBuddy「设置 → 套餐与积分」查看当前剩余积分，在下方填一次锚点即可全自动实时扣减。"
                ),
                planBadge: "积分制",
                primaryRemainingFraction: nil,
                primaryValueText: "待校准",
                primaryUnitText: nil,
                primaryTimeText: "点此填",
                primaryResetDate: nil,
                secondarySummaryText: "今日已耗 \(TimeFormatters.formatCredits(stats.todayCredits)) 积分",
                buckets: [],
                workBuddyCumulativeDBCredits: stats.cumulativeCredits,
                workBuddyTodayCredits: stats.todayCredits,
                workBuddyRecentSessions: stats.recentSessions,
                updatedAt: now,
                sourceNote: "本地 workbuddy.db 已就绪（待填锚点）"
            )
        }
    }

    func currentCumulativeCredits() -> Double {
        Self.readDatabaseStats(dbPath: dbPath, now: Date())?.cumulativeCredits ?? 0
    }

    private static func readDatabaseStats(dbPath: String, now: Date) -> DBStats? {
        guard FileManager.default.fileExists(atPath: dbPath) else { return nil }

        var db: OpaquePointer?
        // Open strictly read-only so we never lock or write WorkBuddy's WAL database
        let uri = "file:\(dbPath)?mode=ro"
        let flags = SQLITE_OPEN_READONLY | SQLITE_OPEN_URI | SQLITE_OPEN_NOMUTEX
        guard sqlite3_open_v2(uri, &db, flags, nil) == SQLITE_OK, let db = db else {
            if let db = db { sqlite3_close(db) }
            return nil
        }
        defer { sqlite3_close(db) }

        sqlite3_busy_timeout(db, 1000)

        // Check whether sessions table has a title column for nicer recent session display
        var titleMap: [String: String] = [:]
        var titleStmt: OpaquePointer?
        if sqlite3_prepare_v2(db, "SELECT id, title FROM sessions", -1, &titleStmt, nil) == SQLITE_OK, let stmt = titleStmt {
            while sqlite3_step(stmt) == SQLITE_ROW {
                if let cId = sqlite3_column_text(stmt, 0), let cTitle = sqlite3_column_text(stmt, 1) {
                    titleMap[String(cString: cId)] = String(cString: cTitle)
                }
            }
            sqlite3_finalize(stmt)
        } else if let stmt = titleStmt {
            sqlite3_finalize(stmt)
        }

        let sql = "SELECT session_id, updated_at, credit_json FROM session_usage ORDER BY updated_at DESC"
        var stmt: OpaquePointer?
        guard sqlite3_prepare_v2(db, sql, -1, &stmt, nil) == SQLITE_OK, let stmt = stmt else {
            return nil
        }
        defer { sqlite3_finalize(stmt) }

        let startOfToday = Calendar.current.startOfDay(for: now)
        var cumulative: Double = 0
        var todayTotal: Double = 0
        var recent: [WorkBuddySessionItem] = []

        while sqlite3_step(stmt) == SQLITE_ROW {
            let sid = sqlite3_column_text(stmt, 0).map { String(cString: $0) } ?? UUID().uuidString
            let updatedMs = sqlite3_column_int64(stmt, 1)
            let updatedDate = Date(timeIntervalSince1970: Double(updatedMs) / 1000.0)
            let creditStr = sqlite3_column_text(stmt, 2).map { String(cString: $0) } ?? "{}"

            var sessionSum: Double = 0
            var turnCount = 0
            if let data = creditStr.data(using: .utf8),
               let dict = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                turnCount = dict.count
                for (_, val) in dict {
                    if let d = val as? Double {
                        sessionSum += d
                    } else if let i = val as? Int {
                        sessionSum += Double(i)
                    } else if let s = val as? String, let d = Double(s) {
                        sessionSum += d
                    }
                }
            }

            cumulative += sessionSum
            if updatedDate >= startOfToday {
                todayTotal += sessionSum
            }

            if recent.count < 6 && sessionSum > 0 {
                let rawTitle = titleMap[sid]?.trimmingCharacters(in: .whitespacesAndNewlines)
                let displayTitle = (rawTitle?.isEmpty == false ? rawTitle! : "会话 \(sid.prefix(8))")
                recent.append(WorkBuddySessionItem(
                    id: sid,
                    title: displayTitle,
                    credits: sessionSum,
                    turnCount: turnCount,
                    updatedAt: updatedDate
                ))
            }
        }

        return DBStats(
            cumulativeCredits: cumulative,
            todayCredits: todayTotal,
            recentSessions: recent
        )
    }
}
