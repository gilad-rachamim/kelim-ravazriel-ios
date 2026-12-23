import SwiftUI

struct Halacha: Decodable, Identifiable {
    let t: String
    let h: String
    let o: String
    var id: String { t + h.prefix(20) }
}

struct FullQA: Codable, Hashable {
    let q: String
    let a: String
    let d: String
    let t: String?

    var shareText: String { "שאלה: \(q)\n\nתשובת הרב שאול עזריאל: \(a)" }
}

struct Row: Hashable, Identifiable {
    let id: Int
    let title: String
    let node: String
}

/// קורא את המאגר מתוך האפליקציה. החיפוש עובד בלי אינטרנט
final class Index {
    var rows: [Row] = []
    var haystack: [String] = []
    var titles: [String] = []
    var nodes: [String: String] = [:]
    var synonyms: [[String]] = []

    static let filler: Set<String> = Set("האם מותר אסור אפשר צריך מה הדין לגבי בעניין שאלה שאלתי כבוד הרב רב שלום תודה רבה יש אין איך מתי למה כמה בבקשה רציתי לדעת לשאול אני אנחנו שלי לי ניתן חייב בסדר אצל לפי גם רק על עם או כן לא של את אם כי זה זו".split(separator: " ").map { Index.normalize(String($0)) })

    static func normalize(_ s: String) -> String {
        let finals: [Character: Character] = ["ך": "כ", "ם": "מ", "ן": "נ", "ף": "פ", "ץ": "צ"]
        var out = ""
        for u in s.unicodeScalars {
            if (0x0591...0x05C7).contains(u.value) { continue }
            if u == "\"" || u == "'" || u == "״" || u == "׳" { continue }
            let c = Character(u)
            out.append(finals[c] ?? (c.isLetter || c.isNumber ? c : " "))
        }
        return out.split(separator: " ").joined(separator: " ")
    }

    init() {
        guard let url = Bundle.main.url(forResource: "index", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any],
              let raw = json["rows"] as? [[Any]] else { return }
        nodes = json["nodes"] as? [String: String] ?? [:]
        synonyms = (json["syn"] as? [[String]] ?? []).map { $0.map(Index.normalize) }
        for r in raw where r.count > 5 {
            guard let id = r[0] as? Int, let title = r[1] as? String, let node = r[3] as? String else { continue }
            rows.append(Row(id: id, title: title, node: node))
            let t = Index.normalize(title)
            titles.append(t)
            haystack.append(" " + t + " " + (r[4] as? String ?? "") + " " + (r[5] as? String ?? ""))
        }
    }

    func search(_ query: String) -> [Row] {
        let words = Index.normalize(query).split(separator: " ").map(String.init)
        var concepts = words.filter { !Index.filler.contains($0) && $0.count > 1 }
        if concepts.isEmpty { concepts = words.filter { $0.count > 1 } }
        if concepts.isEmpty { return [] }
        let forms: [[String]] = concepts.map { w in
            var f = [w]
            if w.count >= 4, "והבכלמש".contains(w.first!) { f.append(String(w.dropFirst())) }
            if w.count >= 5, w.hasSuffix("ימ") || w.hasSuffix("ות") { f.append(String(w.dropLast(2))) }
            for group in synonyms where group.contains(w) { f.append(contentsOf: group) }
            return Array(Set(f))
        }
        var hits: [(Int, Int)] = []
        for i in rows.indices {
            var score = 0
            var all = true
            for f in forms {
                if f.contains(where: { titles[i].range(of: $0, options: .literal) != nil }) { score += 4 }
                else if f.contains(where: { haystack[i].range(of: " " + $0, options: .literal) != nil }) { score += 1 }
                else { all = false; break }
            }
            if all { hits.append((i, score)) }
        }
        return hits.sorted { $0.1 != $1.1 ? $0.1 > $1.1 : rows[$0.0].id > rows[$1.0].id }.prefix(80).map { rows[$0.0] }
    }

    func children(of code: String) -> [(code: String, name: String)] {
        let depth = code.isEmpty ? 1 : code.split(separator: ".").count + 1
        return nodes.keys
            .filter { $0.split(separator: ".").count == depth && (code.isEmpty || $0.hasPrefix(code + ".")) }
            .sorted()
            .map { ($0, shortName($0)) }
    }

    func shortName(_ code: String) -> String {
        let full = nodes[code] ?? code
        return full.components(separatedBy: " › ").last ?? full
    }

    func rows(in code: String) -> [Row] { rows.filter { $0.node == code } }
}

@MainActor
final class Store: ObservableObject {
    let halachot: [Halacha]
    let offline: [FullQA]
    @Published var index: Index?
    @Published var saved: [FullQA] { didSet { persist(saved, "saved") } }
    @Published var readDays: [Int] { didSet { persist(readDays, "readDays") } }

    init() {
        // בחלק מהקטעים נשאר פסיק מהחיתוך מהספר; הטקסט עצמו לא משתנה
        let junk = CharacterSet(charactersIn: " ,.:;-").union(.whitespacesAndNewlines)
        halachot = (Store.bundled("hy") ?? [Halacha]()).map { Halacha(t: $0.t, h: String($0.h.drop { $0.unicodeScalars.allSatisfy(junk.contains) }), o: $0.o) }
        offline = Store.bundled("qa") ?? []
        saved = Store.restore("saved") ?? []
        readDays = Store.restore("readDays") ?? []
        Task {
            let loaded = await Task.detached(priority: .userInitiated) { Index() }.value
            index = loaded
        }
    }

    nonisolated static func day(_ date: Date = .now) -> Int {
        let local = date.timeIntervalSince1970 + Double(TimeZone.current.secondsFromGMT(for: date))
        return Int(floor(local / 86400))
    }

    func halacha(_ date: Date = .now) -> Halacha? {
        halachot.isEmpty ? nil : halachot[Store.day(date) % halachot.count]
    }

    func markRead() {
        let d = Store.day()
        if !readDays.contains(d) { readDays.append(d) }
    }

    var petals: Int { readDays.isEmpty ? 0 : (readDays.count - 1) % 12 + 1 }

    func toggle(_ qa: FullQA) {
        if let i = saved.firstIndex(of: qa) { saved.remove(at: i) } else { saved.insert(qa, at: 0) }
    }

    private static func bundled<T: Decodable>(_ name: String) -> T? {
        guard let url = Bundle.main.url(forResource: name, withExtension: "json"),
              let data = try? Data(contentsOf: url) else { return nil }
        return try? JSONDecoder().decode(T.self, from: data)
    }

    private static func restore<T: Decodable>(_ key: String) -> T? {
        UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
    }

    private func persist<T: Encodable>(_ value: T, _ key: String) {
        UserDefaults.standard.set(try? JSONEncoder().encode(value), forKey: key)
    }
}
