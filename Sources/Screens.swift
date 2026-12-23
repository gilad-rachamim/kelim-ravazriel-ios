import SwiftUI

/// טקסט לקריאה: צביטה בשתי אצבעות מגדילה את האות
struct ReadingPage<Content: View>: View {
    @AppStorage("readSize") private var size = 21.0
    @GestureState private var pinch = 1.0
    @ViewBuilder var content: (CGFloat) -> Content

    var body: some View {
        PaperScroll { content(CGFloat(min(34, max(17, size * pinch)))) }
            .simultaneousGesture(
                MagnificationGesture()
                    .updating($pinch) { value, state, _ in state = value }
                    .onEnded { size = min(34, max(17, size * $0)) }
            )
    }
}

struct HalachaView: View {
    @EnvironmentObject var store: Store
    let halacha: Halacha
    var today = false

    var body: some View {
        ReadingPage { size in
            Text(halacha.o).font(.footnote.weight(.bold)).foregroundStyle(Theme.terra)
            Text(halacha.t).font(Theme.serif(size + 7, .bold)).foregroundStyle(Theme.green)
            Text(halacha.h).font(Theme.serif(size)).lineSpacing(7).textSelection(.enabled)
        }
        .toolbar { ShareLink(item: "\(halacha.t)\n\n\(halacha.h)\n\nמתוך ספרי הרב שאול עזריאל") }
        .onAppear { if today { store.markRead() } }
    }
}

struct PastView: View {
    @EnvironmentObject var store: Store

    var body: some View {
        PaperScroll {
            ForEach(1..<8, id: \.self) { back in
                if let date = Calendar.current.date(byAdding: .day, value: -back, to: .now), let h = store.halacha(date) {
                    NavigationLink { HalachaView(halacha: h) } label: {
                        TocRow(title: h.t, detail: back == 1 ? "אתמול" : "לפני \(back) ימים")
                    }
                }
            }
        }
        .navigationTitle("הלכות מהשבוע")
    }
}

struct AnswerView: View {
    @EnvironmentObject var store: Store
    let qa: FullQA

    var body: some View {
        ReadingPage { size in
            Text(qa.q).font(Theme.serif(size, .semibold))
            Rectangle().fill(Theme.gold).frame(height: 1)
            Text("תשובת הרב").font(.footnote.weight(.bold)).foregroundStyle(Theme.terra)
            Text(qa.a).font(Theme.serif(size)).lineSpacing(7).textSelection(.enabled)
            Text(qa.d).font(.footnote).foregroundStyle(.secondary)
        }
        .toolbar {
            Button { store.toggle(qa) } label: {
                Image(systemName: store.saved.contains(qa) ? "bookmark.fill" : "bookmark")
            }
            .accessibilityLabel("סימנייה")
            ShareLink(item: qa.shareText)
        }
    }
}

struct RemoteAnswerView: View {
    let row: Row
    @State private var qa: FullQA?
    @State private var failed = false
    @State private var attempt = 0

    var body: some View {
        Group {
            if let qa {
                AnswerView(qa: qa)
            } else {
                PaperScroll {
                    Text(row.title).font(Theme.serif(22, .semibold))
                    if failed {
                        Text("אין כרגע חיבור לאינטרנט. התשובה תישמר בטלפון אחרי הקריאה הראשונה.")
                        Button("לנסות שוב") { failed = false; attempt += 1 }.buttonStyle(.borderedProminent)
                        Link("לפתוח באתר", destination: Remote.url(row))
                    } else {
                        ProgressView().frame(maxWidth: .infinity)
                    }
                }
            }
        }
        .task(id: attempt) {
            do { qa = try await Remote.answer(row) } catch { failed = true }
        }
    }
}

struct SearchView: View {
    @EnvironmentObject var store: Store
    @State var query: String
    @State private var results: [Row] = []
    @State private var searching = true

    var body: some View {
        PaperScroll {
            if searching {
                ProgressView("מחפשים במאגר…").frame(maxWidth: .infinity)
            } else if results.isEmpty {
                Text("לא נמצאה תשובה. כדאי לנסות מילה אחת, או לשאול את הרב.")
            }
            LazyVStack(spacing: 16) {
                ForEach(results) { row in
                    NavigationLink(value: Route.row(row)) { TocRow(title: row.title) }
                }
            }
        }
        .navigationTitle("חיפוש")
        .navigationBarTitleDisplayMode(.inline)
        .searchable(text: $query, placement: .navigationBarDrawer(displayMode: .always), prompt: "מילה או שתיים")
        .task(id: query + (store.index == nil ? "0" : "1")) {
            guard let index = store.index else { return }
            searching = true
            try? await Task.sleep(for: .milliseconds(250))
            if Task.isCancelled { return }
            let q = query
            let found = await Task.detached { index.search(q) }.value
            if Task.isCancelled { return }
            results = found
            searching = false
        }
    }
}

struct TreeView: View {
    @EnvironmentObject var store: Store
    let code: String

    var body: some View {
        PaperScroll {
            if let index = store.index {
                LazyVStack(spacing: 16) {
                    ForEach(index.children(of: code), id: \.code) { child in
                        NavigationLink(value: Route.tree(child.code)) { TocRow(title: child.name) }
                    }
                    ForEach(index.rows(in: code)) { row in
                        NavigationLink(value: Route.row(row)) { TocRow(title: row.title) }
                    }
                }
            } else {
                ProgressView().frame(maxWidth: .infinity)
            }
        }
        .navigationTitle(code.isEmpty ? "מפתח הנושאים" : store.index?.shortName(code) ?? "")
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ShelfView: View {
    @EnvironmentObject var store: Store

    private var groups: [String] {
        var seen: [String] = []
        for q in store.offline { if let t = q.t, !seen.contains(t) { seen.append(t) } }
        return seen
    }

    var body: some View {
        PaperScroll {
            LazyVStack(spacing: 16) {
                ForEach(groups, id: \.self) { name in
                    NavigationLink(value: Route.group(name)) {
                        TocRow(title: name, detail: "\(store.offline.filter { $0.t == name }.count)")
                    }
                }
            }
        }
        .navigationTitle("בלי אינטרנט")
    }
}

struct QAList: View {
    let title: String
    let items: [FullQA]

    var body: some View {
        PaperScroll {
            if items.isEmpty { Text("עדיין ריק. בתוך תשובה לוחצים על סימן הסימנייה והיא נשמרת כאן.") }
            LazyVStack(spacing: 16) {
                ForEach(items, id: \.self) { qa in
                    NavigationLink(value: Route.qa(qa)) { TocRow(title: String(qa.q.replacingOccurrences(of: "\n", with: " ").prefix(90))) }
                }
            }
        }
        .navigationTitle(title)
        .navigationBarTitleDisplayMode(.inline)
    }
}

struct ReminderView: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    @AppStorage("remind") private var remind = false
    @AppStorage("remindAt") private var remindAt = 8 * 60
    @State private var denied = false

    private var time: Binding<Date> {
        Binding(
            get: { Calendar.current.date(bySettingHour: remindAt / 60, minute: remindAt % 60, second: 0, of: .now) ?? .now },
            set: {
                let c = Calendar.current.dateComponents([.hour, .minute], from: $0)
                remindAt = (c.hour ?? 8) * 60 + (c.minute ?? 0)
            })
    }

    var body: some View {
        NavigationStack {
            Form {
                Toggle("הלכה יומית בהתראה", isOn: $remind)
                if remind { DatePicker("בשעה", selection: time, displayedComponents: .hourAndMinute) }
                if denied { Text("ההתראות חסומות. אפשר לפתוח אותן בהגדרות האייפון, תחת שם האפליקציה.").font(.footnote) }
            }
            .navigationTitle("תזכורת יומית")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar { Button("סגור") { dismiss() } }
        }
        .presentationDetents([.medium])
        .task(id: "\(remind)-\(remindAt)") {
            if remind {
                if await Reminder.schedule(store.halachot, minutes: remindAt) == false { remind = false; denied = true }
            } else if !denied {
                Reminder.cancel()
            }
        }
    }
}

struct GuideView: View {
    @Environment(\.dismiss) private var dismiss
    @State private var page = 0

    private let pages = [
        ("הקונטרס של הרב", "הלכה אחת בכל יום, ותשובות הרב שאול עזריאל כמנהג חכמי מרוקו."),
        ("שואלים ומוצאים", "כותבים מילה או שתיים בשורת החיפוש. החיפוש עובד גם בלי אינטרנט."),
        ("שתים עשרה עלים", "כל יום שקוראים בו את ההלכה ממלא עלה בחותם. הפעמון למעלה שולח את ההלכה כהתראה, ורק אז נבקש הרשאה."),
    ]

    var body: some View {
        VStack(spacing: 24) {
            HStack { Spacer(); Button("דלג") { dismiss() } }
            Spacer()
            Rosette(filled: (page + 1) * 4).scaleEffect(1.6)
            Spacer().frame(height: 24)
            Text(pages[page].0).font(Theme.serif(28, .bold)).foregroundStyle(Theme.green)
            Text(pages[page].1).font(Theme.serif(19)).multilineTextAlignment(.center)
            Spacer()
            Button {
                if page == pages.count - 1 { dismiss() } else { withAnimation { page += 1 } }
            } label: {
                Text(page == pages.count - 1 ? "מתחילים" : "הבא").foregroundStyle(.white).padding(.horizontal, 20)
            }
            .buttonStyle(.borderedProminent)
            .controlSize(.large)
        }
        .padding(28)
        .frame(maxWidth: .infinity)
        .foregroundStyle(Theme.ink)
        .background(Theme.paper.ignoresSafeArea())
    }
}
