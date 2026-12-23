import SwiftUI

enum Route: Hashable {
    case halacha, search(String), tree(String), shelf, group(String), saved, past, qa(FullQA), row(Row)
}

struct HomeView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    @AppStorage("seenGuide") private var seenGuide = false
    @AppStorage("remind") private var remind = false
    @AppStorage("remindAt") private var remindAt = 8 * 60
    @State private var path: [Route] = []
    @State private var guide = false
    @State private var settings = false
    @State private var query = ""

    private var hebrewDate: String {
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .hebrew)
        f.locale = Locale(identifier: "he_IL")
        f.dateStyle = .long
        return f.string(from: .now)
    }

    var body: some View {
        NavigationStack(path: $path) {
            PaperScroll {
                VStack(spacing: 6) {
                    Rosette(filled: store.petals)
                    Text("הרב שאול עזריאל").font(Theme.serif(32, .bold)).foregroundStyle(Theme.green)
                    Text("הלכה כמנהג חכמי מרוקו").font(Theme.serif(17))
                    Text(hebrewDate).font(.subheadline).foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)

                if let h = store.halacha() {
                    Button { path.append(.halacha) } label: {
                        VStack(alignment: .leading, spacing: 8) {
                            Text("ההלכה של היום").font(.footnote.weight(.bold)).foregroundStyle(Theme.terra)
                            Text(h.t).font(Theme.serif(22, .bold))
                            Text(h.h).font(Theme.serif(17)).lineLimit(3)
                        }
                        .multilineTextAlignment(.leading)
                        .foregroundStyle(Theme.ink)
                        .padding(16)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .overlay(RoundedRectangle(cornerRadius: 4).stroke(Theme.gold, lineWidth: 1))
                        .padding(4)
                        .overlay(RoundedRectangle(cornerRadius: 6).stroke(Theme.gold.opacity(0.5), lineWidth: 1))
                    }
                }

                HStack {
                    Image(systemName: "magnifyingglass").foregroundStyle(Theme.terra)
                    TextField("מה רצית לשאול?", text: $query)
                        .submitLabel(.search)
                        .onSubmit { if !query.isEmpty { path.append(.search(query)) } }
                }
                .padding(14)
                .background(Color.white.opacity(0.75), in: Capsule())

                Text("תוכן העניינים").font(.footnote.weight(.bold)).foregroundStyle(Theme.green).padding(.top, 6)
                Button { path.append(.tree("")) } label: { TocRow(title: "מפתח הנושאים", detail: "כל המאגר") }
                Button { path.append(.shelf) } label: { TocRow(title: "בלי אינטרנט", detail: "\(store.offline.count) תשובות") }
                Button { path.append(.saved) } label: { TocRow(title: "הסימניות שלי", detail: "\(store.saved.count)") }
                Button { path.append(.past) } label: { TocRow(title: "הלכות מהשבוע") }
                Link(destination: URL(string: Remote.site + "shiurim.html")!) { TocRow(title: "שיעורי הרב", detail: "באתר ↗") }
                Link(destination: askURL()) { TocRow(title: "לשאול את הרב", detail: "בוואטסאפ ↗") }

                Text("מיזם הכלים של גילעד רחמים · בחינם, בלי פרסומות ובלי הרשמה")
                    .font(.footnote).foregroundStyle(.secondary).frame(maxWidth: .infinity)
            }
            .navigationTitle("")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button { guide = true } label: { Image(systemName: "questionmark.circle") }.accessibilityLabel("הדרכה")
                }
                ToolbarItem(placement: .topBarTrailing) {
                    Button { settings = true } label: { Image(systemName: remind ? "bell.fill" : "bell") }.accessibilityLabel("תזכורת יומית")
                }
            }
            .navigationDestination(for: Route.self) { route in
                switch route {
                case .halacha: if let h = store.halacha() { HalachaView(halacha: h, today: true) }
                case .search(let q): SearchView(query: q)
                case .tree(let code): TreeView(code: code)
                case .shelf: ShelfView()
                case .group(let name): QAList(title: name, items: store.offline.filter { $0.t == name })
                case .saved: QAList(title: "הסימניות שלי", items: store.saved)
                case .past: PastView()
                case .qa(let qa): AnswerView(qa: qa)
                case .row(let row): RemoteAnswerView(row: row)
                }
            }
        }
        .fullScreenCover(isPresented: $guide, onDismiss: { seenGuide = true }) { GuideView() }
        .sheet(isPresented: $settings) { ReminderView() }
        .onAppear {
            switch ProcessInfo.processInfo.environment["RA_SCREEN"] {
            case "home": seenGuide = true
            case "search": seenGuide = true; path = [.search("נרות שבת")]
            case "halacha": seenGuide = true; path = [.halacha]
            case "row": seenGuide = true; path = [.row(Row(id: 46700, title: "מישהי שנפטרה 12 דקות אחרי השקיעה", node: "02.05.01.04"))]
            default: if !seenGuide { guide = true }
            }
        }
        .onChange(of: phase) {
            // בכל חזרה לאפליקציה מאריכים את התור של ההתראות
            if phase == .active && remind { Task { _ = await Reminder.schedule(store.halachot, minutes: remindAt) } }
        }
    }

    private func askURL() -> URL {
        let text = "שלום כבוד הרב, קודם כל תודה רבה על כל ההשקעה. רציתי לשאול לגבי: "
        return URL(string: "https://wa.me/972525439581?text=" + (text.addingPercentEncoding(withAllowedCharacters: .alphanumerics) ?? ""))!
    }
}
