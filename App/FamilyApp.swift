import SwiftUI

@main
struct FamilyApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            RootView()
                .environmentObject(store)
                .preferredColorScheme(.light)
                .task { if ProcessInfo.processInfo.arguments.contains("-shots") { Shots.write() } }
        }
    }
}

/// Для проверки в облачной сборке: каждый экран с примером — картинкой в Documents.
@MainActor
enum Shots {
    static func write() {
        let store = Store()
        store.nickname = "Амир"
        Demo.fill(store)
        let dir = FileManager.default.urls(for: .documentDirectory, in: .userDomainMask)[0]
        let screens: [(String, AnyView)] = [
            ("1-welcome", AnyView(WelcomeScreen())),
            ("2-build", AnyView(BuildScreen())),
            ("3-packs", AnyView(PacksScreen())),
            ("4-week", AnyView(WeekScreen())),
            ("5-report", AnyView(ReportScreen())),
        ]
        for (name, screen) in screens {
            let view = NavigationStack { screen }.environmentObject(store).frame(width: 390, height: 844)
            let renderer = ImageRenderer(content: view)
            renderer.scale = 2
            if let data = renderer.uiImage?.jpegData(compressionQuality: 0.8) {
                try? data.write(to: dir.appendingPathComponent("screen-" + name + ".jpg"))
            }
        }
    }
}
