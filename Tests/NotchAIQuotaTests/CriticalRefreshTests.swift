import XCTest
@testable import NotchAIQuota

final class CriticalRefreshTests: XCTestCase {
    private func makeSnapshot(
        provider: ProviderID = .codex,
        primaryFraction: Double?,
        shortFraction: Double,
        weeklyFraction: Double
    ) -> ToolQuotaSnapshot {
        ToolQuotaSnapshot(
            provider: provider,
            status: .ok,
            planBadge: "Pro",
            primaryRemainingFraction: primaryFraction,
            primaryValueText: primaryFraction.map { "\(Int(($0 * 100).rounded()))%" } ?? "--",
            primaryUnitText: nil,
            primaryTimeText: "20m",
            primaryResetDate: Date().addingTimeInterval(1200),
            secondarySummaryText: "",
            buckets: [
                QuotaBucket(
                    id: "5h", label: "5小时窗口", remainingFraction: shortFraction,
                    resetDate: Date().addingTimeInterval(1200), windowMinutes: 300, subtitle: nil,
                    groupName: provider == .antigravity ? "Gemini" : nil
                ),
                QuotaBucket(
                    id: "weekly", label: "7天周窗口", remainingFraction: weeklyFraction,
                    resetDate: Date().addingTimeInterval(86400 * 3), windowMinutes: 10080, subtitle: nil,
                    groupName: provider == .antigravity ? "Gemini" : nil
                )
            ],
            workBuddyCumulativeDBCredits: nil,
            workBuddyTodayCredits: nil,
            workBuddyRecentSessions: [],
            updatedAt: Date(),
            sourceNote: "test"
        )
    }

    func testTriggersBetweenZeroAndFivePercent() {
        let snap = makeSnapshot(provider: .antigravity, primaryFraction: 0.03, shortFraction: 0.03, weeklyFraction: 0.60)
        XCTAssertTrue(QuotaMonitor.needsCriticalFastRefresh(snap))
    }

    func testTriggersWhenWeeklyBelowFivePercentWhileShortHealthy() {
        let snap = makeSnapshot(provider: .codex, primaryFraction: 0.40, shortFraction: 0.40, weeklyFraction: 0.02)
        XCTAssertTrue(QuotaMonitor.needsCriticalFastRefresh(snap))
    }

    func testDoesNotTriggerAtOrAboveFivePercent() {
        let snap = makeSnapshot(provider: .codex, primaryFraction: 0.05, shortFraction: 0.05, weeklyFraction: 0.50)
        XCTAssertFalse(QuotaMonitor.needsCriticalFastRefresh(snap))
    }

    func testStopsOnceConfirmedExhaustedAtZeroPercent() {
        let exhaustedPrimary = makeSnapshot(provider: .codex, primaryFraction: 0.0, shortFraction: 0.0, weeklyFraction: 0.03)
        XCTAssertFalse(QuotaMonitor.needsCriticalFastRefresh(exhaustedPrimary))

        let exhaustedWeekly = makeSnapshot(provider: .antigravity, primaryFraction: 0.0, shortFraction: 0.0, weeklyFraction: 0.0)
        XCTAssertFalse(QuotaMonitor.needsCriticalFastRefresh(exhaustedWeekly))
    }

    func testIgnoresNonTokenProvidersLikeBattery() {
        let battery = makeSnapshot(provider: .battery, primaryFraction: 0.03, shortFraction: 0.03, weeklyFraction: 0.03)
        XCTAssertFalse(QuotaMonitor.needsCriticalFastRefresh(battery))
    }
}
