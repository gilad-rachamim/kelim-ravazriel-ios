import Foundation

/// תשובה מלאה מהאתר; נשמרת בטלפון אחרי הקריאה הראשונה
enum Remote {
    static var site: String {
        #if DEBUG
        if let api = ProcessInfo.processInfo.environment["UITEST_API"] { return api }
        #endif
        return "https://ravazriel.co.il/"
    }

    static func url(_ row: Row) -> URL { URL(string: "\(site)t-\(row.node).html#q\(row.id)")! }

    private static func cacheFile(_ id: Int) -> URL {
        FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0].appendingPathComponent("qa-\(id).json")
    }

    static func answer(_ row: Row) async throws -> FullQA {
        if let data = try? Data(contentsOf: cacheFile(row.id)), let qa = try? JSONDecoder().decode(FullQA.self, from: data) {
            return qa
        }
        let page = URL(string: "\(site)t-\(row.node).html")!
        let (data, response) = try await URLSession.shared.data(from: page)
        guard (response as? HTTPURLResponse)?.statusCode == 200,
              let html = String(data: data, encoding: .utf8),
              let qa = parse(html, id: row.id) else { throw URLError(.badServerResponse) }
        try? JSONEncoder().encode(qa).write(to: cacheFile(row.id))
        return qa
    }

    static func parse(_ html: String, id: Int) -> FullQA? {
        guard let start = html.range(of: "id=\"q\(id)\"") else { return nil }
        let rest = html[start.upperBound...]
        let block = String(rest[..<(rest.range(of: "</details>")?.lowerBound ?? rest.endIndex)])
        guard let q = between(block, "<p class=\"q\">", "</p>"),
              let answer = between(block, "<div class=\"a\">", "</div>") else { return nil }
        var paragraphs: [String] = []
        var tail = answer[...]
        while let open = tail.range(of: "<p>"), let close = tail.range(of: "</p>", range: open.upperBound..<tail.endIndex) {
            paragraphs.append(clean(String(tail[open.upperBound..<close.lowerBound])))
            tail = tail[close.upperBound...]
        }
        let date = between(block, "<time>", "</time>").map(clean) ?? ""
        return FullQA(q: clean(q), a: paragraphs.joined(separator: "\n\n"), d: date, t: nil)
    }

    private static func between(_ s: String, _ a: String, _ b: String) -> String? {
        guard let x = s.range(of: a), let y = s.range(of: b, range: x.upperBound..<s.endIndex) else { return nil }
        return String(s[x.upperBound..<y.lowerBound])
    }

    private static func clean(_ s: String) -> String {
        var t = s.replacingOccurrences(of: "<br>", with: "\n")
            .replacingOccurrences(of: "<[^>]+>", with: "", options: .regularExpression)
        for (k, v) in [("&quot;", "\""), ("&#x27;", "'"), ("&#39;", "'"), ("&lt;", "<"), ("&gt;", ">"), ("&amp;", "&")] {
            t = t.replacingOccurrences(of: k, with: v)
        }
        return t.trimmingCharacters(in: .whitespacesAndNewlines)
    }
}
