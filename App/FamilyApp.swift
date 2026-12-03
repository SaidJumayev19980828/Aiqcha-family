import SwiftUI

@main
struct FamilyApp: App {
    @StateObject private var store = Store()
    var body: some Scene {
        WindowGroup {
            Group {
                if let screen = Shots.requested { Shots.view(screen, store: store) } else { RootView() }
            }
            .environmentObject(store)
            .preferredColorScheme(.light)
        }
    }
}

/// Для проверки в облачной сборке: запуск с «-screen имя» сразу открывает нужный экран с примером.
@MainActor
enum Shots {
    static var requested: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-screen"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    @ViewBuilder
    static func view(_ name: String, store: Store) -> some View {
        NavigationStack {
            switch name {
            case "welcome": WelcomeScreen()
            case "packs": PacksScreen()
            case "week": WeekScreen()
            case "report": ReportScreen()
            default: BuildScreen()
            }
        }
        .tint(Ink.ink)
        .onAppear { if name != "welcome" { store.nickname = "Амир"; Demo.fill(store) } }
    }
}
