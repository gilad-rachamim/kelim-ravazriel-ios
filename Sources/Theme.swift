import SwiftUI

enum Theme {
    static let paper = Color(red: 0.953, green: 0.922, blue: 0.867)
    static let ink = Color(red: 0.16, green: 0.12, blue: 0.08)
    static let green = Color(red: 0.118, green: 0.353, blue: 0.29)
    static let terra = Color(red: 0.647, green: 0.263, blue: 0.176)
    static let gold = Color(red: 0.66, green: 0.54, blue: 0.29)

    static func serif(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        .system(size: size, weight: weight, design: .serif)
    }
}

/// חותם שנים עשר העלים: עלה אחד מתמלא על כל יום שבו קראו את ההלכה
struct Rosette: View {
    var filled: Int

    var body: some View {
        ZStack {
            ForEach(0..<12, id: \.self) { i in
                Petal()
                    .fill((i % 2 == 0 ? Theme.green : Theme.terra).opacity(i < filled ? 1 : 0.16))
                    .overlay(Petal().stroke(i % 2 == 0 ? Theme.green : Theme.terra, lineWidth: 1))
                    .rotationEffect(.degrees(Double(i) * 30))
            }
            Circle().fill(Theme.paper).frame(width: 18, height: 18)
            Circle().stroke(Theme.gold, lineWidth: 2).frame(width: 18, height: 18)
        }
        .frame(width: 92, height: 92)
        .environment(\.layoutDirection, .leftToRight)
        .accessibilityElement()
        .accessibilityLabel("חותם הלימוד: \(filled) מתוך 12 ימים")
    }
}

private struct Petal: Shape {
    func path(in r: CGRect) -> Path {
        let c = CGPoint(x: r.midX, y: r.midY)
        let s = r.width / 100
        var p = Path()
        p.move(to: c)
        p.addLine(to: CGPoint(x: c.x - 9 * s, y: c.y - 26 * s))
        p.addLine(to: CGPoint(x: c.x, y: c.y - 46 * s))
        p.addLine(to: CGPoint(x: c.x + 9 * s, y: c.y - 26 * s))
        p.closeSubpath()
        return p
    }
}

struct PaperScroll<Content: View>: View {
    @ViewBuilder var content: Content

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) { content }
                .padding(20)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .background(Theme.paper.ignoresSafeArea())
        .foregroundStyle(Theme.ink)
        .toolbarBackground(Theme.paper, for: .navigationBar)
    }
}

/// שורה בתוכן העניינים
struct TocRow: View {
    let title: String
    var detail: String = ""

    var body: some View {
        VStack(spacing: 10) {
            HStack(alignment: .firstTextBaseline) {
                Text(title).font(Theme.serif(20, .semibold)).multilineTextAlignment(.leading)
                Spacer(minLength: 12)
                Text(detail).font(.subheadline).foregroundStyle(.secondary)
            }
            Rectangle().fill(Theme.gold.opacity(0.45)).frame(height: 1)
        }
        .contentShape(Rectangle())
        .foregroundStyle(Theme.ink)
    }
}
