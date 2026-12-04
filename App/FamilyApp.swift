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
        let dark = name.contains("-dark"), uz = name.contains("-uz")
        let base = name.replacingOccurrences(of: "-dark", with: "").replacingOccurrences(of: "-uz", with: "")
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
            case "mood-sad", "mood-tired", "mood-calm", "mood-delighted", "mood-none": MoodPreview()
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
            store.deviceName = "iPad"
            store.aiMode = !["plan", "mode"].contains(base)
            if base != "intro" { Demo.fill(store) }
            if base.hasPrefix("mood-") {
                let values: [String: Double] = ["mood-sad": 0.1, "mood-tired": 0.3, "mood-calm": 0.5, "mood-delighted": 0.9]
                store.mood = values[base].map { [MoodPoint(time: "09:30", value: $0, noteRu: "Пример для проверки", noteUz: "Tekshirish uchun namuna")] } ?? []
            }
        }
    }
}

/// Только для проверочных картинок: карточка настроения отдельно.
struct MoodPreview: View {
    @EnvironmentObject var store: Store
    var body: some View {
        VStack {
            MoodCard(points: store.mood).padding(24)
            Spacer()
        }
        .background(Ink.paper.ignoresSafeArea())
    }
}
