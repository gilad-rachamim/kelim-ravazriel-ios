import SwiftUI

@main
struct RavAzrielApp: App {
    @StateObject private var store = Store()

    #if DEBUG
    init() {
        // בדיקות בלבד: מצב נקי
        if ProcessInfo.processInfo.environment["UITEST_RESET"] != nil {
            UserDefaults.standard.removePersistentDomain(forName: Bundle.main.bundleIdentifier!)
            let dir = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask)[0]
            for f in (try? FileManager.default.contentsOfDirectory(at: dir, includingPropertiesForKeys: nil)) ?? []
            where f.lastPathComponent.hasPrefix("qa-") {
                try? FileManager.default.removeItem(at: f)
            }
        }
    }
    #endif

    var body: some Scene {
        WindowGroup {
            HomeView()
                .environmentObject(store)
                .environment(\.layoutDirection, .rightToLeft)
                .environment(\.locale, Locale(identifier: "he_IL"))
                .preferredColorScheme(.light)
                .tint(Theme.terra)
        }
    }
}
