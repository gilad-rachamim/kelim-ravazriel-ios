import XCTest

final class RavAzrielUITests: XCTestCase {
    private var app = XCUIApplication()
    private let mock = "http://127.0.0.1:8765/ok/"
    private let dead = "http://127.0.0.1:1/"

    override func setUp() { continueAfterFailure = false }

    private func launch(api: String? = nil, reset: Bool = true, skipGuide: Bool = true) {
        app.terminate()
        // הווים נקראים באפליקציה רק בתוך #if DEBUG
        app.launchEnvironment = ["UITEST_API": api ?? mock]
        if reset { app.launchEnvironment["UITEST_RESET"] = "1" }
        app.launchArguments = ["-AppleLanguages", "(he)", "-AppleLocale", "he_IL"]
        if skipGuide { app.launchArguments += ["-seenGuide", "YES"] }
        app.launch()
    }

    private func shot(_ name: String) {
        let a = XCTAttachment(screenshot: XCUIScreen.main.screenshot())
        a.name = name
        a.lifetime = .keepAlways
        add(a)
    }

    // טקסט עם ערך משתנה מקבל תווי כיווניות בלתי נראים (U+2068), ולכן מתעלמים מתווי Cf
    private func like(_ part: String) -> NSPredicate {
        let p = part.map { NSRegularExpression.escapedPattern(for: String($0)) }.joined(separator: "\\p{Cf}*")
        return NSPredicate(format: "label MATCHES %@", "(?s).*\(p).*")
    }

    private func text(_ part: String) -> XCUIElement {
        app.staticTexts.matching(like(part)).firstMatch
    }

    private func button(_ part: String) -> XCUIElement {
        app.buttons.matching(like(part)).firstMatch
    }

    private func has(_ part: String, _ wait: TimeInterval = 20) -> Bool { text(part).waitForExistence(timeout: wait) }

    private func tap(_ element: XCUIElement, file: StaticString = #filePath, line: UInt = #line) {
        _ = element.waitForExistence(timeout: 15)
        for _ in 0..<8 where !(element.exists && element.isHittable) { app.swipeUp() }
        XCTAssertTrue(element.exists, "missing \(element)", file: file, line: line)
        element.tap()
    }

    private func back() { app.navigationBars.buttons.element(boundBy: 0).tap() }

    private func search(_ query: String) {
        let field = app.textFields["מה רצית לשאול?"]
        tap(field)
        field.typeText(query + "\n")
        XCTAssertTrue(app.navigationBars["חיפוש"].waitForExistence(timeout: 10))
    }

    private var firstRow: XCUIElement { app.scrollViews.buttons.firstMatch }
    private var bookmark: XCUIElement { app.buttons["סימנייה"] }

    func testFirstRunGuideShownOnce() {
        launch(skipGuide: false)
        XCTAssertTrue(has("הקונטרס של הרב"))
        tap(app.buttons["הבא"])
        XCTAssertTrue(has("שואלים ומוצאים"))
        tap(app.buttons["הבא"])
        tap(app.buttons["מתחילים"])
        XCTAssertTrue(has("ההלכה של היום"))
        launch(reset: false, skipGuide: false)
        XCTAssertTrue(has("ההלכה של היום"))
        XCTAssertFalse(app.buttons["דלג"].waitForExistence(timeout: 2), "guide shown again")
        tap(app.buttons["הדרכה"])
        XCTAssertTrue(app.buttons["דלג"].waitForExistence(timeout: 5))
    }

    /// חיפוש, פתיחת תשובה מהשרת, סימנייה, ושמירה אחרי הפעלה מחדש ובלי רשת
    func testSearchOpenBookmarkAndReadOffline() {
        launch()
        shot("1-home")
        search("נרות שבת")
        XCTAssertTrue(firstRow.waitForExistence(timeout: 30), "no results")
        XCTAssertTrue(firstRow.label.contains("נרות"), firstRow.label)
        let title = String(firstRow.label.prefix(12))
        shot("2-results")
        tap(firstRow)
        XCTAssertTrue(has("תשובה לבדיקה"), "answer not loaded")
        XCTAssertTrue(text("פסקה \"שניה\"").exists, "second paragraph lost")
        XCTAssertTrue(text(title).exists)
        shot("3-answer")
        tap(bookmark)

        launch(api: dead, reset: false)
        tap(button("הסימניות שלי"))
        XCTAssertTrue(firstRow.waitForExistence(timeout: 10), "bookmark lost after relaunch")
        XCTAssertTrue(firstRow.label.hasPrefix(title), firstRow.label)
        tap(firstRow)
        XCTAssertTrue(has("תשובה לבדיקה"))
        tap(bookmark)
        back()
        XCTAssertTrue(has("עדיין ריק"), "bookmark not removed")

        // תשובה שכבר נקראה זמינה גם בלי רשת
        back()
        search("נרות שבת")
        tap(firstRow)
        XCTAssertTrue(has("תשובה לבדיקה"), "cached answer unavailable offline")
    }

    func testUnreadAnswerOfflineShowsMessage() {
        launch(api: dead)
        search("נרות שבת")
        XCTAssertTrue(firstRow.waitForExistence(timeout: 30), "search must work offline")
        tap(firstRow)
        XCTAssertTrue(has("אין כרגע חיבור לאינטרנט", 30))
        tap(app.buttons["לנסות שוב"])
        XCTAssertTrue(has("אין כרגע חיבור לאינטרנט", 30))
    }

    func testSearchWithoutResults() {
        launch()
        search("קקקקקקק")
        XCTAssertTrue(has("לא נמצאה תשובה", 30))
    }

    func testBrowseTopicTree() {
        launch()
        tap(button("מפתח הנושאים"))
        tap(button("הלכות שבת"))
        tap(button("ערב שבת וכניסת השבת"))
        tap(button("הכנות לשבת ומלאכה בערב שבת"))
        XCTAssertTrue(app.navigationBars["הכנות לשבת ומלאכה בערב שבת"].waitForExistence(timeout: 10))
        XCTAssertTrue(firstRow.waitForExistence(timeout: 10))
        tap(firstRow)
        XCTAssertTrue(has("תשובה לבדיקה"))
    }

    func testOfflineShelf() {
        launch(api: dead)
        tap(button("בלי אינטרנט"))
        tap(button("הדלקת נרות שבת"))
        XCTAssertTrue(firstRow.waitForExistence(timeout: 10))
        tap(firstRow)
        XCTAssertTrue(has("תשובת הרב"))
        tap(app.buttons["שיתוף"].exists ? app.buttons["שיתוף"] : app.navigationBars.buttons.matching(NSPredicate(format: "label IN %@", ["Share", "שיתוף", "שתף"])).firstMatch)
        XCTAssertTrue(app.otherElements["ActivityListView"].waitForExistence(timeout: 15), "share sheet did not open")
    }

    private func seal(_ n: Int) -> XCUIElement {
        app.descendants(matching: .any).matching(NSPredicate(format: "label == %@", "חותם הלימוד: \(n) מתוך 12 ימים")).firstMatch
    }

    func testDailyHalachaFillsTheSeal() {
        launch()
        XCTAssertTrue(seal(0).waitForExistence(timeout: 15))
        tap(button("ההלכה של היום"))
        XCTAssertTrue(app.navigationBars.buttons.element(boundBy: 0).waitForExistence(timeout: 10))
        shot("4-halacha")
        back()
        XCTAssertTrue(seal(1).waitForExistence(timeout: 10), "reading not counted")
        launch(reset: false)
        XCTAssertTrue(seal(1).waitForExistence(timeout: 15), "count lost after relaunch")
    }

    func testPastHalachot() {
        launch()
        tap(button("הלכות מהשבוע"))
        XCTAssertTrue(button("אתמול").waitForExistence(timeout: 10))
        tap(button("אתמול"))
        XCTAssertTrue(app.scrollViews.staticTexts.element(boundBy: 2).waitForExistence(timeout: 10))
        XCTAssertFalse(text("אתמול").isHittable)
    }

    func testDailyReminderSurvivesRelaunch() {
        launch()
        tap(app.buttons["תזכורת יומית"])
        let toggle = app.switches["הלכה יומית בהתראה"]
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        let knob = toggle.switches.firstMatch
        (knob.exists ? knob : toggle).tap()
        let alert = XCUIApplication(bundleIdentifier: "com.apple.springboard").alerts.firstMatch
        if alert.waitForExistence(timeout: 8) { alert.buttons.element(boundBy: 1).tap() }
        XCTAssertTrue(app.datePickers.firstMatch.waitForExistence(timeout: 10), "time picker missing")
        XCTAssertEqual(toggle.value as? String, "1")
        launch(reset: false)
        tap(app.buttons["תזכורת יומית"])
        XCTAssertTrue(toggle.waitForExistence(timeout: 10))
        XCTAssertEqual(toggle.value as? String, "1")
    }
}
