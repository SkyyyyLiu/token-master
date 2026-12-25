import XCTest
@testable import NotchAIQuota

final class AntigravityQuotaTests: XCTestCase {
    let now = Date(timeIntervalSince1970: 1_798_162_000) // 2026-12-25T01:26:40Z

    private func iso(_ offset: TimeInterval) -> String {
        ISO8601DateFormatter().string(from: now.addingTimeInterval(offset))
    }

    private func parse(_ payload: [String: Any]) throws -> ToolQuotaSnapshot {
        let data = try JSONSerialization.data(withJSONObject: payload)
        return try XCTUnwrap(AntigravityQuotaProvider.parseUsageJSON(data, now: now))
    }

    func testShortWindowWinsOverPositiveWeeklyAcrossGroups() throws {
        let snap = try parse([
            "command": [
                "name": "usage",
                "data": [
                    "groups": [
                        [
                            "name": "Gemini Models",
                            "buckets": [
                                ["id": "gemini-weekly", "window": "weekly", "remaining_fraction": 0.98, "reset_time": iso(3 * 86400)],
                                ["id": "gemini-5h", "window": "5h", "remaining_fraction": 0.94, "reset_time": iso(5 * 3600)]
                            ]
                        ],
                        [
                            "name": "Claude and GPT models",
                            "buckets": [
                                ["id": "3p-weekly", "window": "weekly", "remaining_fraction": 0.18, "reset_time": iso(6 * 86400)],
                                ["id": "3p-5h", "window": "5h", "remaining_fraction": 1.0]
                            ]
                        ]
                    ]
                ]
            ]
        ])

        // Positive 18% weekly on Claude/GPT must NOT override active 5h windows (94% / 100%).
        XCTAssertEqual(snap.primaryValueText, "94%")
        XCTAssertEqual(snap.secondarySummaryText, "Gemini · 周剩余 98%")
        XCTAssertEqual(snap.buckets.count, 4)
        XCTAssertEqual(snap.buckets.map(\.groupName), ["Gemini", "Gemini", "Claude/GPT", "Claude/GPT"])
    }

    func testWeeklyExhaustedZeroesDisabledFiveHourAndDrivesPrimary() throws {
        let snap = try parse([
            "command": [
                "name": "usage",
                "data": [
                    "groups": [
                        [
                            "name": "Gemini Models",
                            "buckets": [
                                ["id": "gemini-weekly", "window": "weekly", "remaining_fraction": 0.0, "reset_time": iso(3 * 86400)],
                                ["id": "gemini-5h", "window": "5h", "remaining_fraction": 0.98, "disabled": true]
                            ]
                        ],
                        [
                            "name": "Claude and GPT models",
                            "buckets": [
                                ["id": "3p-weekly", "window": "weekly", "remaining_fraction": 0.71, "reset_time": iso(6 * 86400)],
                                ["id": "3p-5h", "window": "5h", "remaining_fraction": 0.42, "reset_time": iso(4 * 3600)]
                            ]
                        ]
                    ]
                ]
            ]
        ])

        XCTAssertEqual(snap.primaryValueText, "0%")
        XCTAssertTrue(snap.secondarySummaryText.contains("Gemini"))
        let gemini5h = try XCTUnwrap(snap.buckets.first { $0.id == "gemini-5h" })
        XCTAssertEqual(gemini5h.remainingPercent, 0)
        XCTAssertTrue(gemini5h.isDisabled)
        XCTAssertFalse(gemini5h.isUnavailable)
    }

    func testDisabledFiveHourWithoutWeeklyExhaustionFallsBackToWeekly() throws {
        let snap = try parse([
            "command": [
                "name": "usage",
                "data": [
                    "groups": [
                        [
                            "name": "Gemini Models",
                            "buckets": [
                                ["id": "gemini-weekly", "window": "weekly", "remaining_fraction": 0.65, "reset_time": iso(4 * 86400)],
                                ["id": "gemini-5h", "window": "5h", "remaining_fraction": 0.98, "disabled": true]
                            ]
                        ]
                    ]
                ]
            ]
        ])

        XCTAssertEqual(snap.primaryValueText, "65%")
        let gemini5h = try XCTUnwrap(snap.buckets.first { $0.id == "gemini-5h" })
        XCTAssertTrue(gemini5h.isDisabled)
        XCTAssertTrue(gemini5h.isUnavailable)
    }

    func testExpiredWeeklyCannotBlockActiveFiveHour() throws {
        let snap = try parse([
            "command": [
                "name": "usage",
                "data": [
                    "groups": [
                        [
                            "name": "Gemini Models",
                            "buckets": [
                                ["id": "gemini-weekly", "window": "weekly", "remaining_fraction": 0.0, "reset_time": iso(-60)],
                                ["id": "gemini-5h", "window": "5h", "remaining_fraction": 0.80, "reset_time": iso(3 * 3600)]
                            ]
                        ]
                    ]
                ]
            ]
        ])

        XCTAssertEqual(snap.primaryValueText, "80%")
        let geminiWeekly = try XCTUnwrap(snap.buckets.first { $0.id == "gemini-weekly" })
        XCTAssertTrue(geminiWeekly.isUnavailable)
        XCTAssertNil(geminiWeekly.resetDate)
    }

    func testPreEpochResetTimeTreatedAsNoScheduledReset() throws {
        let snap = try parse([
            "groups": [
                [
                    "name": "Claude and GPT models",
                    "buckets": [
                        ["id": "3p-5h", "window": "5h", "remaining_fraction": 1.0, "reset_time": "0001-01-01T00:00:00Z"]
                    ]
                ]
            ]
        ])

        XCTAssertEqual(snap.primaryValueText, "100%")
        XCTAssertEqual(snap.primaryTimeText, "满额")
        XCTAssertNil(snap.primaryResetDate)
        XCTAssertFalse(snap.buckets[0].isUnavailable)
    }

    func testCompactBarFocusesOnGeminiOnlyIgnoringLowerThirdPartyGroup() throws {
        let snap = try parse([
            "command": [
                "name": "usage",
                "data": [
                    "groups": [
                        [
                            "name": "Gemini Models",
                            "buckets": [
                                ["id": "gemini-weekly", "window": "weekly", "remaining_fraction": 0.98, "reset_time": iso(3 * 86400)],
                                ["id": "gemini-5h", "window": "5h", "remaining_fraction": 0.94, "reset_time": iso(5 * 3600)]
                            ]
                        ],
                        [
                            "name": "Claude and GPT models",
                            "buckets": [
                                ["id": "3p-weekly", "window": "weekly", "remaining_fraction": 0.0, "reset_time": iso(6 * 86400)],
                                ["id": "3p-5h", "window": "5h", "remaining_fraction": 0.12, "disabled": true]
                            ]
                        ]
                    ]
                ]
            ]
        ])

        // Compact bar must show Gemini (94% 5h / 98% weekly) even when Claude/GPT is exhausted
        XCTAssertEqual(snap.primaryValueText, "94%")
        XCTAssertTrue(snap.hasCompactDualWindows)
        XCTAssertEqual(snap.compactShortBucket?.id, "gemini-5h")
        XCTAssertEqual(snap.compactWeeklyBucket?.id, "gemini-weekly")
        XCTAssertFalse(snap.isCompactWeeklyExhausted)
        // Detail buckets still preserve both groups
        XCTAssertEqual(snap.buckets.count, 4)
    }

    @MainActor
    func testAutoDetectInstalledProvidersRespectsFilesystemAndBattery() throws {
        let tmp = FileManager.default.temporaryDirectory.appendingPathComponent("tm-detect-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: tmp) }

        // Create only ~/.codex in the isolated fake home directory
        try FileManager.default.createDirectory(at: tmp.appendingPathComponent(".codex"), withIntermediateDirectories: true)

        let detected = AppSettings.detectInstalledProviders(
            hasInternalBattery: true,
            customAgyCLIPath: "/nonexistent/agy",
            homeDirectory: tmp,
            hasDeepSeekKey: false
        )
        XCTAssertTrue(detected.contains(.codex))
        XCTAssertTrue(detected.contains(.battery))
        XCTAssertFalse(detected.contains(.deepseek))
    }
}
