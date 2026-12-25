import XCTest
@testable import NotchAIQuota

final class FullscreenDetectionTests: XCTestCase {
    let mbpScreen = CGRect(x: 0, y: 0, width: 1512, height: 982)
    let ownPID: Int32 = 9999

    func testMaximizedRegularWindowWithVisibleMenuBarDoesNotHide() {
        let windows = [
            DockedWindowController.WindowSnapshot(
                layer: 24, ownerPID: 100, ownerName: "Window Server", alpha: 1.0,
                bounds: CGRect(x: 0, y: 0, width: 1512, height: 33)
            ),
            DockedWindowController.WindowSnapshot(
                layer: 0, ownerPID: 62539, ownerName: "Final Cut Pro", alpha: 1.0,
                bounds: CGRect(x: -1, y: 33, width: 1512, height: 949)
            )
        ]
        XCTAssertFalse(
            DockedWindowController.isFullScreenAppCovering(
                screenCGRect: mbpScreen, notchSafeTop: 32, windows: windows, ownPID: ownPID
            )
        )
    }

    func testNotchedNativeOrWebVideoFullscreenHidesWhenMenuBarAbsent() {
        let windows = [
            DockedWindowController.WindowSnapshot(
                layer: 0, ownerPID: 725, ownerName: "Google Chrome", alpha: 1.0,
                bounds: CGRect(x: 0, y: 32, width: 1512, height: 950)
            )
        ]
        XCTAssertTrue(
            DockedWindowController.isFullScreenAppCovering(
                screenCGRect: mbpScreen, notchSafeTop: 32, windows: windows, ownPID: ownPID
            )
        )
    }

    func testKeynoteOrPowerPointPresentationAtElevatedLayerHides() {
        let windows = [
            DockedWindowController.WindowSnapshot(
                layer: 24, ownerPID: 100, ownerName: "Window Server", alpha: 1.0,
                bounds: CGRect(x: 0, y: 0, width: 1512, height: 33)
            ),
            DockedWindowController.WindowSnapshot(
                layer: 1000, ownerPID: 5100, ownerName: "Keynote", alpha: 1.0,
                bounds: CGRect(x: 0, y: 32, width: 1512, height: 950)
            )
        ]
        XCTAssertTrue(
            DockedWindowController.isFullScreenAppCovering(
                screenCGRect: mbpScreen, notchSafeTop: 32, windows: windows, ownPID: ownPID
            )
        )
    }

    func testBorderlessForcedFullscreenCoveringMenuBarHides() {
        let windows = [
            DockedWindowController.WindowSnapshot(
                layer: 0, ownerPID: 8800, ownerName: "IINA", alpha: 1.0,
                bounds: CGRect(x: 0, y: 0, width: 1512, height: 982)
            )
        ]
        XCTAssertTrue(
            DockedWindowController.isFullScreenAppCovering(
                screenCGRect: mbpScreen, notchSafeTop: 32, windows: windows, ownPID: ownPID
            )
        )
    }
}
