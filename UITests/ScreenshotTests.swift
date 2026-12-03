import XCTest

/// Opens the app with sample data and saves a picture of each main screen.
/// The cloud build passes the folder in TEST_RUNNER_SCREENSHOT_DIR.
final class ScreenshotTests: XCTestCase {
    override func setUp() {
        continueAfterFailure = true
    }

    private var folder: URL? {
        guard let dir = ProcessInfo.processInfo.environment["SCREENSHOT_DIR"], !dir.isEmpty else { return nil }
        let url = URL(fileURLWithPath: dir, isDirectory: true)
        try? FileManager.default.createDirectory(at: url, withIntermediateDirectories: true)
        return url
    }

    private func snap(_ app: XCUIApplication, _ name: String) {
        sleep(1)
        let shot = XCUIScreen.main.screenshot()
        let attachment = XCTAttachment(screenshot: shot)
        attachment.name = name
        attachment.lifetime = .keepAlways
        add(attachment)
        if let folder { try? shot.pngRepresentation.write(to: folder.appendingPathComponent("\(name).png")) }
    }

    private func launch(_ lang: String) -> XCUIApplication {
        let app = XCUIApplication()
        app.launchArguments = ["-demoData", "-lang", lang]
        app.launch()
        XCTAssertTrue(app.tabBars.firstMatch.waitForExistence(timeout: 15))
        return app
    }

    private func tab(_ app: XCUIApplication, _ index: Int) {
        let buttons = app.tabBars.firstMatch.buttons
        if buttons.count > index { buttons.element(boundBy: index).tap() }
    }

    /// Opens Statistics from Reports and saves each part of it, then goes back to Reports.
    private func openStatistics(_ app: XCUIApplication, _ lang: String) {
        let link = app.buttons["statistics"]
        guard link.waitForExistence(timeout: 5) else { return }
        link.tap()
        snap(app, "\(lang)-8-statistics-1")
        for i in 2...5 {
            app.swipeUp(velocity: .slow)
            snap(app, "\(lang)-8-statistics-\(i)")
        }
        app.navigationBars.buttons.firstMatch.tap()
    }

    func testEnglishScreens() {
        let app = launch("en")
        snap(app, "en-1-home")
        app.swipeUp()
        snap(app, "en-2-home-lower")
        app.buttons["Add an entry"].tap()
        snap(app, "en-3-add")
        app.buttons["Close"].firstMatch.tap()
        tab(app, 1); snap(app, "en-4-subscriptions")
        tab(app, 2); snap(app, "en-5-reports")
        openStatistics(app, "en")
        tab(app, 3); snap(app, "en-6-plan")
        tab(app, 4); snap(app, "en-7-settings")
    }

    func testAzerbaijaniScreens() {
        let app = launch("az")
        snap(app, "az-1-home")
        tab(app, 2); snap(app, "az-2-reports")
        openStatistics(app, "az")
    }

    func testRussianScreens() {
        let app = launch("ru")
        snap(app, "ru-1-home")
        tab(app, 1); snap(app, "ru-2-subscriptions")
    }
}
