import XCTest
@testable import NotchAIQuota

final class FullscreenDetectionTests: XCTestCase {
    let mbpScreen = CGRect(x: 0, y: 0, width: 1512, height: 982)
    let ownPID: Int32 = 9999

    func testMaximizedRegularWindowWithAutoHiddenMenuBarDoesNotFalseHide() {
        // Even with menu bar auto-hidden (no layer 24), a normal maximized window below the notch must NOT trigger hide
        let windows = [
            DockedWindowController.WindowSnapshot(
                layer: 0, ownerPID: 62539, ownerName: "Final Cut Pro", alpha: 1.0,
                bounds: CGRect(x: -1, y: 33, width: 1512, height: 949)
            )
        ]
        XCTAssertFalse(
            DockedWindowController.isFullScreenAppCovering(
                screenCGRect: mbpScreen, notchSafeTop: 32, windows: windows, ownPID: ownPID, frontPID: 62539
            )
        )
    }

    func testBackgroundUtilityOverlayOrDimmerDoesNotFalseHide() {
        // Background utilities (BetterDisplay dimmer, f.lux, TopNotch, live wallpaper) must NEVER trigger hide
        let windows = [
            DockedWindowController.WindowSnapshot(
                layer: 1000, ownerPID: 4100, ownerName: "BetterDisplay", alpha: 0.25,
                bounds: CGRect(x: 0, y: 0, width: 1512, height: 982)
            ),
            DockedWindowController.WindowSnapshot(
                layer: 25, ownerPID: 4200, ownerName: "TopNotch", alpha: 1.0,
                bounds: CGRect(x: 0, y: 0, width: 1512, height: 982)
            )
        ]
        XCTAssertFalse(
            DockedWindowController.isFullScreenAppCovering(
                screenCGRect: mbpScreen, notchSafeTop: 32, windows: windows, ownPID: ownPID, frontPID: 725
            )
        )
    }

    func testKeynoteOrPowerPointPresentationAtElevatedLayerHidesEvenWhenUnfocused() {
        let windows = [
            DockedWindowController.WindowSnapshot(
                layer: 1000, ownerPID: 5100, ownerName: "Keynote", alpha: 1.0,
                bounds: CGRect(x: 0, y: 32, width: 1512, height: 950)
            )
        ]
        XCTAssertTrue(
            DockedWindowController.isFullScreenAppCovering(
                screenCGRect: mbpScreen, notchSafeTop: 32, windows: windows, ownPID: ownPID, frontPID: 725
            )
        )
    }

    func testBorderlessForcedFullscreenPlayerHides() {
        let windows = [
            DockedWindowController.WindowSnapshot(
                layer: 0, ownerPID: 8800, ownerName: "IINA", alpha: 1.0,
                bounds: CGRect(x: 0, y: 0, width: 1512, height: 982)
            )
        ]
        XCTAssertTrue(
            DockedWindowController.isFullScreenAppCovering(
                screenCGRect: mbpScreen, notchSafeTop: 32, windows: windows, ownPID: ownPID, frontPID: 725
            )
        )
    }

    func testFrontmostBorderlessGameFullscreenHides() {
        let windows = [
            DockedWindowController.WindowSnapshot(
                layer: 0, ownerPID: 7700, ownerName: "Baldur's Gate 3", alpha: 1.0,
                bounds: CGRect(x: 0, y: 0, width: 1512, height: 982)
            )
        ]
        XCTAssertTrue(
            DockedWindowController.isFullScreenAppCovering(
                screenCGRect: mbpScreen, notchSafeTop: 32, windows: windows, ownPID: ownPID, frontPID: 7700
            )
        )
    }
}
