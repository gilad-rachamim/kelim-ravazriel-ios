import XCTest
@testable import RavAzriel

final class RavAzrielTests: XCTestCase {
    func testStoreRequirements() {
        let info = Bundle.main.infoDictionary ?? [:]
        XCTAssertFalse((info["CFBundleDisplayName"] as? String ?? "").isEmpty)
        // אפל דוחה העלאה בלי ארבעת הכיוונים
        XCTAssertEqual((info["UISupportedInterfaceOrientations"] as? [String])?.count, 4)
    }

    func testNormalize() {
        XCTAssertEqual(Index.normalize("שָׁלוֹם, מלך!"), "שלומ מלכ")
        XCTAssertEqual(Index.normalize("ביה\"ח"), "ביהח")
    }

    func testSearch() {
        let index = Index()
        XCTAssertGreaterThan(index.rows.count, 30_000)
        let hits = index.search("האם מותר להדליק נרות בשבת?")
        XCTAssertFalse(hits.isEmpty)
        XCTAssertLessThanOrEqual(hits.count, 80)
        XCTAssertFalse(index.search("נרות שבת").isEmpty)
        XCTAssertTrue(index.search("").isEmpty)
        XCTAssertTrue(index.search("קקקקקקק").isEmpty)
    }

    func testTreeReachesEveryRow() {
        let index = Index()
        var seen = 0
        func walk(_ code: String) {
            seen += index.rows(in: code).count
            for child in index.children(of: code) { walk(child.code) }
        }
        walk("")
        XCTAssertEqual(seen, index.rows.count, "rows that cannot be browsed to")
    }

    func testParseAnswerPage() {
        let html = """
        <details id="q7"><p class="q">שאלה &amp; עוד<br>שורה</p><div class="a"><p>א <b>מודגש</b></p><p>ב</p></div><time>כ׳ בכסלו</time></details>
        <details id="q8"><p class="q">אחר</p><div class="a"><p>ג</p></div></details>
        """
        let qa = Remote.parse(html, id: 7)
        XCTAssertEqual(qa?.q, "שאלה & עוד\nשורה")
        XCTAssertEqual(qa?.a, "א מודגש\n\nב")
        XCTAssertEqual(qa?.d, "כ׳ בכסלו")
        XCTAssertNil(Remote.parse(html, id: 9))
    }

    @MainActor
    func testBundledContentAndBookmarks() {
        let store = Store()
        XCTAssertFalse(store.halachot.isEmpty)
        XCTAssertFalse(store.offline.isEmpty)
        for h in store.halachot { XCTAssertFalse(h.t.isEmpty || h.h.isEmpty, h.t) }
        let before = store.saved
        let qa = FullQA(q: "בדיקה", a: "א", d: "", t: nil)
        store.toggle(qa)
        XCTAssertEqual(Store().saved.first, qa)
        store.toggle(qa)
        XCTAssertEqual(store.saved, before)
    }
}
