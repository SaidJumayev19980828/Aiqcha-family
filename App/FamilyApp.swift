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
            .preferredColorScheme(store.colorScheme)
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
        Group {
            switch name {
            case "login": NavigationStack { LoginScreen() }
            case "email": NavigationStack { EmailLoginScreen() }
            case "intro": NavigationStack { IntroduceScreen() }
            case "mode": NavigationStack { ModeScreen() }
            case "pair": NavigationStack { PairScreen() }
            case "plan": MainTabs(tab: .plan)
            case "progress": MainTabs(tab: .progress)
            case "chat": MainTabs(tab: .chat)
            case "news": MainTabs(tab: .news)
            case "week": NavigationStack { WeekScreen() }
            case "packs": NavigationStack { PacksScreen() }
            case "settings": NavigationStack { SettingsScreen() }
            case "today-dark": MainTabs(tab: .today)
            case "plan-dark": MainTabs(tab: .plan)
            case "chat-dark": MainTabs(tab: .chat)
            default: MainTabs(tab: .today)
            }
        }
        .tint(Ink.ink)
        .onAppear {
            guard !["login", "email"].contains(name) else { return }
            store.nickname = "Амир"
            store.signedIn = true
            store.provider = "google"
            store.deviceName = "iPad Амира"
            store.aiMode = !["plan", "mode", "plan-dark"].contains(name)
            store.appearance = name.hasSuffix("-dark") ? "dark" : "light"
            if name != "intro" { Demo.fill(store) }
        }
    }
}
