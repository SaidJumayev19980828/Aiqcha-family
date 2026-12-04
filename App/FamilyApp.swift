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
/// Добавки к имени: -dark, -uz; -new — семья только создана, Мишка не подключён; -ready — то же, Мишка подключён;
/// -offline — сервер не ответил и данных нет.
@MainActor
enum Shots {
    static var requested: String? {
        let args = ProcessInfo.processInfo.arguments
        guard let i = args.firstIndex(of: "-screen"), i + 1 < args.count else { return nil }
        return args[i + 1]
    }

    @ViewBuilder
    static func view(_ name: String, store: Store) -> some View {
        let dark = name.contains("-dark"), uz = name.contains("-uz")
        let isNew = name.contains("-new"), ready = name.contains("-ready"), offline = name.contains("-offline")
        let base = ["-dark", "-uz", "-new", "-ready", "-offline"].reduce(name) { $0.replacingOccurrences(of: $1, with: "") }
        Group {
            switch base {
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
            default: MainTabs(tab: .today)
            }
        }
        .tint(Ink.ink)
        .onAppear {
            store.lang = uz ? "uz" : "ru"
            store.appearance = dark ? "dark" : "light"
            guard !["login", "email"].contains(base) else { return }
            store.nickname = "Амир"
            store.signedIn = true
            store.provider = "google"
            store.deviceName = isNew ? "" : "iPad"
            store.deviceOnline = !isNew && !offline
            store.aiMode = !["plan", "mode"].contains(base)
            store.controlSync = offline ? .waiting : .synced
            if offline {
                store.demo = false; store.week = nil; store.report = nil; store.offline = true
            } else if base != "intro" {
                Demo.fill(store, fresh: isNew || ready)
            }
        }
    }
}
