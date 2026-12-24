import XCTest
@testable import NotchAIQuota

final class CodexWindowSelectionTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_798_120_000)
    var shortReset: Date { now.addingTimeInterval(14_400) }
    var weekReset: Date { now.addingTimeInterval(6 * 86400) }

    func snapshot(_ shortUsed: Double?, _ longUsed: Double?, shortMinutes: Int? = 300,
                  longMinutes: Int? = 10080, shortReset: Date? = nil, longReset: Date? = nil,
                  shortDisabled: Bool = false, longDisabled: Bool = false,
                  age: TimeInterval = 0, noShortReset: Bool = false) -> ToolQuotaSnapshot {
        let data = CodexQuotaProvider.ParsedCodexLimits(
            planType: "plus", primaryUsedPercent: shortUsed, primaryWindowMinutes: shortMinutes,
            primaryResetsAt: noShortReset ? nil : (shortReset ?? self.shortReset),
            secondaryUsedPercent: longUsed, secondaryWindowMinutes: longMinutes,
            secondaryResetsAt: longReset ?? weekReset, timestamp: now.addingTimeInterval(-age),
            primaryDisabled: shortDisabled, secondaryDisabled: longDisabled)
        return CodexQuotaProvider.buildSnapshot(from: data, sourceNote: "fixture", now: now)
    }

    func testShortWindowWinsDespiteLowerWeeklyBalance() {
        let s = snapshot(5, 31)
        XCTAssertEqual(s.primaryValueText, "95%")
        XCTAssertEqual(s.primaryResetDate, shortReset)
        XCTAssertEqual(s.secondarySummaryText, "周剩余 69%")
    }
    func testExhaustedFiveHourDoesNotZeroWeek() {
        let s = snapshot(100, 31)
        XCTAssertEqual(s.primaryValueText, "0%")
        XCTAssertEqual(s.primaryResetDate, shortReset)
        XCTAssertEqual(s.buckets[1].remainingPercent, 69)
        XCTAssertFalse(s.buckets[1].isDisabled)
    }
    func testTrueWeeklyExhaustionBlocksShort() {
        let s = snapshot(5, 100)
        XCTAssertEqual(s.primaryValueText, "0%")
        XCTAssertEqual(s.primaryResetDate, weekReset)
        XCTAssertTrue(s.buckets[0].isDisabled)
        XCTAssertFalse(s.buckets[0].isUnavailable)
        XCTAssertNil(s.buckets[0].resetDate)
    }
    func testBarelyPositiveWeekDoesNotBlock() {
        let s = snapshot(5, 99.8)
        XCTAssertEqual(s.primaryValueText, "95%")
        XCTAssertEqual(s.primaryResetDate, shortReset)
        XCTAssertFalse(s.buckets[0].isDisabled)
    }
    func testMissingShortFallsBackToWeek() {
        let s = snapshot(nil, 31)
        XCTAssertEqual(s.primaryValueText, "69%")
        XCTAssertEqual(s.primaryResetDate, weekReset)
    }
    func testDisabledShortFallsBackAndDoesNotPretendExhausted() {
        let s = snapshot(2, 31, shortDisabled: true)
        XCTAssertEqual(s.primaryValueText, "69%")
        XCTAssertEqual(s.primaryResetDate, weekReset)
        XCTAssertTrue(s.buckets[0].isUnavailable)
    }
    func testDisabledWeeklyDoesNotBlock() {
        let s = snapshot(5, 100, longDisabled: true)
        XCTAssertEqual(s.primaryValueText, "95%")
        XCTAssertEqual(s.primaryResetDate, shortReset)
        XCTAssertTrue(s.buckets[1].isUnavailable)
    }
    func testWindowOrderUsesActualLengthNotFieldOrder() {
        let s = snapshot(31, 5, shortMinutes: 10080, longMinutes: 300)
        XCTAssertEqual(s.primaryValueText, "95%")
        XCTAssertEqual(s.primaryResetDate, weekReset)
    }
    func testMonthOnlyFallbackLabel() {
        let s = snapshot(nil, 25, longMinutes: 43200)
        XCTAssertEqual(s.primaryValueText, "75%")
        XCTAssertEqual(s.buckets.first?.label, "30 天窗口")
        XCTAssertEqual(s.primaryResetDate, weekReset)
    }
    func testExpiredShortDoesNotBecomeFullOrSelectWeek() {
        let s = snapshot(99, 31, shortReset: now.addingTimeInterval(-1), age: 400)
        XCTAssertNil(s.primaryRemainingFraction)
        XCTAssertEqual(s.primaryValueText, "待确认")
        XCTAssertEqual(s.primaryTimeText, "待刷新")
        XCTAssertTrue(s.buckets[0].isUnavailable)
    }
    func testExpiredWeeklyCannotProveBlock() {
        let s = snapshot(5, 100, longReset: now.addingTimeInterval(-1))
        XCTAssertEqual(s.primaryValueText, "95%")
        XCTAssertEqual(s.primaryResetDate, shortReset)
        XCTAssertTrue(s.buckets[1].isUnavailable)
    }
    func testOldButUnexpiredReadingMarkedEstimated() {
        let s = snapshot(5, 31, age: 400)
        XCTAssertEqual(s.primaryValueText, "≈95%")
        XCTAssertTrue(s.secondarySummaryText.contains("旧记录"))
    }
    func testBothExhaustedRecoveryIsLatestOfBothWindows() {
        let later = weekReset.addingTimeInterval(60)
        let s = snapshot(100, 100, shortReset: later)
        XCTAssertEqual(s.primaryValueText, "0%")
        XCTAssertEqual(s.primaryResetDate, later)
    }
    func testLiveWindowWithoutResetCanShowFull() {
        let s = snapshot(0, 31, noShortReset: true)
        XCTAssertEqual(s.primaryValueText, "100%")
        XCTAssertEqual(s.primaryTimeText, "满额")
        XCTAssertNil(s.primaryResetDate)
    }
    /// Opt-in live smoke test: only reads this Mac's signed-in account rate limits.
    func testLiveRPCSmoke() async throws {
        guard ProcessInfo.processInfo.environment["TOKEN_MASTER_LIVE_SMOKE"] == "1" else {
            throw XCTSkip("Opt-in read-only account rate-limit RPC")
        }
        let result = await CodexQuotaProvider().fetch(forceLiveRPC: true)
        XCTAssertTrue(result.sourceNote.hasPrefix("Codex 官方只读接口实时同步"), "Expected official RPC, not cached fallback")
        XCTAssertFalse(result.buckets.isEmpty)
        print("LIVE_CODEX", result.primaryValueText, result.primaryTimeText, result.secondarySummaryText)
        for b in result.buckets { print("WINDOW", b.label, b.remainingPercent, b.isUnavailable, b.isDisabled) }
    }
}
