import XCTest

final class HomeNavigationTests: XCTestCase {
    func testEachToolReturnsDirectlyHome() {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        let home = app.navigationBars["WiFi Printer"]
        XCTAssertTrue(home.waitForExistence(timeout: 20))
        for (tile, title) in [
            ("Compress PDF", "Compress PDF"), ("Image tools", "Image tools"),
            ("Merge & split PDF", "PDF tools"), ("Scan & library", "Scan library"),
            ("Extract text & OCR", "Extract text (OCR)"), ("Batch images", "Batch document tools"),
            ("Compress PDF", "Compress PDF")
        ] {
            let button = app.buttons[tile]
            XCTAssertTrue(button.waitForExistence(timeout: 8), tile)
            button.tap()
            let bar = app.navigationBars[title]
            XCTAssertTrue(bar.waitForExistence(timeout: 8), tile)
            bar.buttons.element(boundBy: 0).tap()
            XCTAssertTrue(home.waitForExistence(timeout: 8), "Back from "+tile+" should return directly to Home")
        }
    }
}
