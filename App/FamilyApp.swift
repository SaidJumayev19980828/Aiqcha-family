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
/// Добавки к имени: -dark, -uz; -live — как будто ответил сервер (без подписи «пример», занятия по плану);
/// -free — у Мишки демо, занятий по плану ещё не было; -away — Мишка привязан, но не на связи;
/// -nobear — устройство ребёнка ещё не подключено; -noplan — плана на сервере ещё нет (выбрать пакет). Экран входа: login — прежний, без сервера входа;
/// login-mail — сервер включил только почту; login-apple — почту и Apple; code — ввод кода из письма.
/// lock — замок с PIN (кнопка Face ID показана и без Face ID в симуляторе); pinnew — придумать PIN; pinchange — сменить.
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
        let live = name.contains("-live"), free = name.contains("-free")
        let away = name.contains("-away"), nobear = name.contains("-nobear"), noplan = name.contains("-noplan")
        let mail = name.contains("-mail"), apple = name.contains("-apple")
        let base = ["-dark", "-uz", "-live", "-free", "-away", "-nobear", "-noplan", "-mail", "-apple"].reduce(name) { $0.replacingOccurrences(of: $1, with: "") }
        Group {
            switch base {
            case "login": NavigationStack { LoginScreen() }
            case "email": NavigationStack { EmailLoginScreen() }
            case "code": NavigationStack { EmailLoginScreen(email: "name@gmail.com", sent: true) }
            case "intro": NavigationStack { IntroduceScreen() }
            case "mode": NavigationStack { ModeScreen() }
            case "pair": NavigationStack { PairScreen() }
            case "plan": MainTabs(tab: .plan)
            case "progress": MainTabs(tab: .progress)
            case "chat": MainTabs(tab: .chat)
            case "news": NavigationStack { NewsScreen(pushed: true) }
            case "week": NavigationStack { WeekScreen() }
            case "packs": MainTabs(tab: .packs)
            case "packdetail": NavigationStack { PackDetail(slug: "numbers") }
            case "packsoon": NavigationStack { PackDetail(slug: "colors") }
            case "settings": NavigationStack { SettingsScreen() }
            case "lock": PinLockScreen(previewBiometry: .faceID)
            case "pinnew": PinSetupScreen()
            case "pinchange": NavigationStack { PinSetupScreen(change: true) }
            default: MainTabs(tab: .today)
            }
        }
        .tint(Ink.ink)
        .onAppear {
            store.lang = uz ? "uz" : "ru"
            store.appearance = dark ? "dark" : "light"
            store.loginMode = mail || apple ? .server(AuthProviders(email: true, apple: apple, google: false, telegram: false)) : .legacy
            guard !["login", "email", "code"].contains(base) else { return }
            store.nickname = "Амир"
            // Номер Мишки виден в настройках только у настоящей семьи: для картинки — выдуманный.
            store.bearId = live && base == "settings" ? "3f9c2a71-0b5e-4d1a-9c77-2e8f5d6a1b40" : ""
            store.signedIn = true
            // PIN задан: в настройках видна строка «Сменить PIN-код». Сам PIN для картинок не нужен.
            store.hasPin = true
            store.provider = "google"
            store.deviceName = nobear ? "" : "iPad"
            store.deviceOnline = !nobear && !away
            store.aiMode = !["plan", "mode"].contains(base)
            if base != "intro" { Demo.fill(store) }
            if live {
                store.demo = false
                store.access = BearAccess(access: free ? "DEMO" : "PLAN", until: free ? nil : "2026-12-31")
            }
            if live, var week = store.week {
                // Как приходит с сервера: у прошедших занятий блоки сделаны, сказку ребёнок пропустил;
                // в демо занятий по плану ещё не было.
                for d in week.days.indices {
                    for i in week.days[d].sessions.indices {
                        if free { week.days[d].sessions[i].status = "PLANNED" }
                        guard week.days[d].sessions[i].status == "DONE" else { continue }
                        for b in week.days[d].sessions[i].blocks.indices {
                            let story = week.days[d].sessions[i].blocks[b].kind == "STORY"
                            week.days[d].sessions[i].blocks[b].status = story ? "SKIPPED" : "DONE"
                        }
                    }
                }
                store.week = week
            }
            if noplan {
                // Плана на сервере ещё нет: ни недели, ни отчёта, пакет не выбран.
                var empty = Store.defaultSettings
                empty.packSlug = ""
                store.settings = empty
                store.week = nil; store.report = nil
                store.planMissing = true
            }
        }
    }
}
