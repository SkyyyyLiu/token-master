import Foundation

struct DeepSeekSpendEvent: Codable, Identifiable, Equatable {
    let id: UUID
    let timestamp: Date
    let currency: String
    let amount: Double      // Positive magnitude
    let isTopUp: Bool       // true if balance increased (recharge/grant), false if spent
    let resultingBalance: Double

    init(
        id: UUID = UUID(),
        timestamp: Date,
        currency: String,
        amount: Double,
        isTopUp: Bool,
        resultingBalance: Double
    ) {
        self.id = id
        self.timestamp = timestamp
        self.currency = currency
        self.amount = amount
        self.isTopUp = isTopUp
        self.resultingBalance = resultingBalance
    }
}

struct DeepSeekSpendSummary: Equatable {
    let last24hSpend: Double
    let todaySpend: Double
    let hourlyBuckets24h: [Double] // 24 buckets from oldest (t-23h) to current hour (t)
    let recentEvents: [DeepSeekSpendEvent]
    let trackingSince: Date
}

/// Lightweight local balance-diff ledger for DeepSeek API (stores ONLY timestamp + currency + balance numbers, never API keys)
final class DeepSeekSpendTracker {
    static let shared = DeepSeekSpendTracker()

    private struct LedgerFile: Codable {
        var trackingSince: Date
        var lastBalances: [String: Double]
        var events: [DeepSeekSpendEvent]
    }

    private let fileURL: URL
    private let lock = NSLock()

    private init() {
        let dir = FileManager.default.homeDirectoryForCurrentUser
            .appendingPathComponent(".notch-ai-quota", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        self.fileURL = dir.appendingPathComponent("deepseek-spend-history.json")
    }

    func recordAndSummarize(currency: String, totalBalance: Double, now: Date = Date()) -> DeepSeekSpendSummary {
        lock.lock()
        defer { lock.unlock() }

        let key = currency.uppercased()
        var ledger = loadLedger(now: now)

        if let prev = ledger.lastBalances[key] {
            let diff = prev - totalBalance
            if abs(diff) >= 0.005 {
                let event = DeepSeekSpendEvent(
                    timestamp: now,
                    currency: key,
                    amount: abs(diff),
                    isTopUp: diff < 0,
                    resultingBalance: totalBalance
                )
                ledger.events.append(event)
                ledger.lastBalances[key] = totalBalance
            }
        } else {
            ledger.lastBalances[key] = totalBalance
        }

        // Retain rolling 7-day history to keep disk footprint tiny
        let sevenDaysAgo = now.addingTimeInterval(-7 * 86400)
        ledger.events.removeAll { $0.timestamp < sevenDaysAgo }
        saveLedger(ledger)

        return computeSummary(from: ledger, currency: key, now: now)
    }

    private func computeSummary(from ledger: LedgerFile, currency: String, now: Date) -> DeepSeekSpendSummary {
        let cutoff24h = now.addingTimeInterval(-24 * 3600)
        let startOfToday = Calendar.current.startOfDay(for: now)

        let relevant = ledger.events.filter { $0.currency.uppercased() == currency }

        var last24h: Double = 0
        var today: Double = 0
        var buckets = Array(repeating: 0.0, count: 24)

        for ev in relevant where !ev.isTopUp {
            if ev.timestamp >= cutoff24h {
                last24h += ev.amount
                let hoursAgo = Int(floor(now.timeIntervalSince(ev.timestamp) / 3600.0))
                let idx = max(0, min(23, 23 - hoursAgo))
                buckets[idx] += ev.amount
            }
            if ev.timestamp >= startOfToday {
                today += ev.amount
            }
        }

        let recent = Array(relevant.sorted(by: { $0.timestamp > $1.timestamp }).prefix(4))

        return DeepSeekSpendSummary(
            last24hSpend: last24h,
            todaySpend: today,
            hourlyBuckets24h: buckets,
            recentEvents: recent,
            trackingSince: ledger.trackingSince
        )
    }

    private func loadLedger(now: Date) -> LedgerFile {
        guard let data = try? Data(contentsOf: fileURL),
              let decoded = try? JSONDecoder().decode(LedgerFile.self, from: data)
        else {
            return LedgerFile(trackingSince: now, lastBalances: [:], events: [])
        }
        return decoded
    }

    private func saveLedger(_ ledger: LedgerFile) {
        if let data = try? JSONEncoder().encode(ledger) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
