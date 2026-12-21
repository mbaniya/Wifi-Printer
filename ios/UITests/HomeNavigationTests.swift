import XCTest

final class HomeNavigationTests: XCTestCase {
    func testDashboardRoutes() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let home = app.navigationBars["WiFi Printer"]
        XCTAssertTrue(home.waitForExistence(timeout: 20))
        let camera = app.buttons["dashboard.camera"]
        for _ in 0..<2 {
            XCTAssertTrue(camera.waitForExistence(timeout: 8))
            camera.tap()
            let scans = app.navigationBars["Scan library"]
            XCTAssertTrue(scans.waitForExistence(timeout: 8))
            scans.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(home.waitForExistence(timeout: 8))
        }
        app.tabBars.buttons["Printers"].tap()
        XCTAssertTrue(app.navigationBars["My Printers"].waitForExistence(timeout: 8))
        app.tabBars.buttons["Home"].tap()
        home.buttons["Settings"].tap()
        let settings = app.navigationBars["Settings"]
        XCTAssertTrue(settings.waitForExistence(timeout: 8))
        settings.buttons["Done"].tap()
        XCTAssertTrue(home.waitForExistence(timeout: 8))
        XCTAssertFalse(app.buttons["Extract text & OCR"].exists)
    }
}
