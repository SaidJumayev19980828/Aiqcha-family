import SwiftUI

/// Всё состояние приложения: кто ребёнок, настройки конструктора, план недели и отчёт.
@MainActor
final class Store: ObservableObject {
    private static let saved = UserDefaults.standard
    @Published var server = Store.saved.string(forKey: "server") ?? "http://localhost:8080" { didSet { Self.saved.set(server, forKey: "server") } }
    @Published var bearId = Store.saved.string(forKey: "bearId") ?? "" { didSet { Self.saved.set(bearId, forKey: "bearId") } }
    @Published var nickname = Store.saved.string(forKey: "nickname") ?? "" { didSet { Self.saved.set(nickname, forKey: "nickname") } }
    @Published var lang = Store.saved.string(forKey: "lang") ?? "ru" { didSet { Self.saved.set(lang, forKey: "lang"); Lang.uz = lang == "uz" } }
    @Published var birthYear = Store.saved.object(forKey: "birthYear") as? Int ?? (Calendar.current.component(.year, from: .now) - 3) { didSet { Self.saved.set(birthYear, forKey: "birthYear") } }

    // Вход. Пока это только экран: настоящий вход через Apple, Google, Telegram и почту появится вместе с сервером входа.
    @Published var signedIn = Store.saved.bool(forKey: "signedIn") { didSet { Self.saved.set(signedIn, forKey: "signedIn") } }
    @Published var provider = Store.saved.string(forKey: "provider") ?? "" { didSet { Self.saved.set(provider, forKey: "provider") } }
    @Published var email = Store.saved.string(forKey: "email") ?? "" { didSet { Self.saved.set(email, forKey: "email") } }

    /// Режим «Пусть Мишка решает»: ИИ сам меняет план и пишет итоги. По умолчанию выключен.
    @Published var aiMode = Store.saved.bool(forKey: "aiMode") { didSet { Self.saved.set(aiMode, forKey: "aiMode") } }
    /// Устройство ребёнка, к которому привязан Мишка.
    @Published var deviceName = Store.saved.string(forKey: "deviceName") ?? "" { didSet { Self.saved.set(deviceName, forKey: "deviceName") } }
    @Published var onboarded = Store.saved.bool(forKey: "onboarded") { didSet { Self.saved.set(onboarded, forKey: "onboarded") } }

    // Управление Мишкой (пока только в приложении).
    @Published var paused = false
    @Published var volume = Store.saved.object(forKey: "volume") as? Double ?? 0.7 { didSet { Self.saved.set(volume, forKey: "volume") } }
    @Published var music = Store.saved.object(forKey: "music") as? Bool ?? true { didSet { Self.saved.set(music, forKey: "music") } }
    @Published var sleepAt = Store.saved.string(forKey: "sleepAt") ?? "20:30" { didSet { Self.saved.set(sleepAt, forKey: "sleepAt") } }

    @Published var chat: [ChatLine] = []

    /// Настроение ребёнка за сегодня: Мишка замечает его на занятиях (улыбки, голос, охота играть).
    /// Пока это приходит только в примере; приложение Мишки будет присылать это на сервер.
    @Published var mood: [MoodPoint] = []

    /// Тема: «light», «dark» или «system» (как на телефоне).
    @Published var appearance = Store.saved.string(forKey: "appearance") ?? "light" { didSet { Self.saved.set(appearance, forKey: "appearance") } }
    var colorScheme: ColorScheme? { appearance == "dark" ? .dark : appearance == "light" ? .light : nil }

    @Published var packs: [PackSummary] = []
    @Published var settings = PlanSettings(packSlug: "numbers", nextPackSlug: nil, dailyMinutes: 30, sessionsPerDay: 2, days: [1, 2, 3, 4, 5, 6], startTimes: nil)
    @Published var week: WeekView?
    @Published var report: PlanReport?
    /// Сервер не ответил: на экране пример, а не настоящие данные.
    @Published var demo = false
    @Published var busy = false
    @Published var message: String?

    var api: API { API(base: server) }
    var registered: Bool { !bearId.isEmpty }
    var sessionMinutes: Int { settings.dailyMinutes / max(1, settings.sessionsPerDay) }

    func title(_ ru: String, _ uz: String) -> String { lang == "uz" ? uz : ru }

    func register(nickname: String, birthYear: Int?) async {
        busy = true; defer { busy = false }
        do {
            let made = try await api.createFamily(nickname: nickname, birthYear: birthYear, lang: lang)
            self.nickname = nickname
            bearId = made.bearId
            message = nil
            await load()
        } catch {
            message = L("Сервер не отвечает. Проверьте адрес: значок шестерёнки.", "Server javob bermayapti. Manzilni tekshiring: sozlamalar belgisi.")
        }
    }

    /// Пример без сервера — только посмотреть экраны.
    func enterDemo() {
        nickname = nickname.isEmpty ? "Амир" : nickname
        Demo.fill(self)
    }

    func load() async {
        guard registered else { return }
        busy = true; defer { busy = false }
        do {
            packs = try await api.packs()
            do { settings = try await api.settings(bear: bearId) }
            catch APIError.notFound { settings = try await api.save(settings, bear: bearId) }
            week = try await api.week(bear: bearId)
            report = try await api.report(bear: bearId)
            demo = false
        } catch {
            Demo.fill(self)
        }
    }

    func saveSettings() async {
        if demo { return }
        do {
            settings = try await api.save(settings, bear: bearId)
            week = try await api.week(bear: bearId)
            report = try await api.report(bear: bearId)
        } catch { message = L("Не получилось сохранить: сервер не отвечает.", "Saqlab bo‘lmadi: server javob bermayapti.") }
    }

    func edit(block: BlockView, _ action: String) async {
        if demo { Demo.edit(self, block: block, action); return }
        do {
            let changed = try await api.block(block.id, action)
            replace(changed)
        } catch { message = L("Не получилось изменить блок.", "Qismni o‘zgartirib bo‘lmadi.") }
    }

    func replace(_ changed: BlockView) {
        guard var w = week else { return }
        for d in w.days.indices { for s in w.days[d].sessions.indices {
            if let b = w.days[d].sessions[s].blocks.firstIndex(where: { $0.id == changed.id }) {
                w.days[d].sessions[s].blocks[b] = changed
            }
        } }
        week = w
    }

    func forget() {
        bearId = ""; week = nil; report = nil; demo = false; onboarded = false; deviceName = ""
    }

    func signIn(_ via: String, email: String = "") {
        provider = via
        if !email.isEmpty { self.email = email }
        signedIn = true
    }

    func signOut() {
        forget(); signedIn = false; provider = ""; email = ""; chat = []
    }

    /// Привязка устройства ребёнка по 6 цифрам с его экрана. Сервер привязки ещё не готов — пока сохраняем у себя.
    func pair(code: String) -> Bool {
        guard code.filter(\.isNumber).count == 6 else { return false }
        deviceName = "device"
        return true
    }
    /// Как показать устройство: настоящее имя придёт с сервера привязки, пока — общее слово.
    var deviceTitle: String { deviceName == "device" ? L("Устройство ребёнка", "Bola qurilmasi") : deviceName }

    /// Чат с поддержкой AiQcha. Сервера поддержки ещё нет: сообщение остаётся в телефоне, а приложение говорит об этом прямо.
    func send(_ text: String) {
        let t = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !t.isEmpty else { return }
        chat.append(ChatLine(fromParent: true, text: t))
        chat.append(ChatLine(fromParent: false, text: "Спасибо, сообщение получили. Ответим здесь же, как только сможем.",
                             textUz: "Rahmat, xabaringizni oldik. Imkon bo‘lishi bilan shu yerda javob beramiz."))
    }
}

enum MoodKind: Int {
    case sad, tired, calm, happy, delighted
    init(_ value: Double) {
        switch value {
        case ..<0.2: self = .sad
        case ..<0.4: self = .tired
        case ..<0.6: self = .calm
        case ..<0.8: self = .happy
        default: self = .delighted
        }
    }
}

struct MoodPoint: Identifiable {
    var kind: MoodKind { MoodKind(value) }
    let id = UUID()
    let time: String
    /// 0 — грустный, 1 — в восторге.
    let value: Double
    let noteRu: String
    let noteUz: String
    var note: String { L(noteRu, noteUz) }

    var word: String {
        switch value {
        case ..<0.2: L("Грустит", "Xafa")
        case ..<0.4: L("Устал", "Charchagan")
        case ..<0.6: L("Спокойный", "Xotirjam")
        case ..<0.8: L("Весёлый", "Quvnoq")
        default: L("В восторге", "Juda xursand")
        }
    }
}

struct ChatLine: Identifiable, Equatable {
    let id = UUID()
    let fromParent: Bool
    let text: String
    var textUz: String? = nil
    var note: String? = nil
    var shown: String { L(text, textUz ?? text) }
}

/// Пример для показа без сервера и для картинок в сборке.
@MainActor
enum Demo {
    static let hello = ("Здравствуйте! Это поддержка AiQcha. Чем помочь?", "Assalomu alaykum! Bu AiQcha yordam xizmati. Qanday yordam bera olamiz?")
    static func fill(_ s: Store) {
        s.demo = true
        s.mood = [
            MoodPoint(time: "09:30", value: 0.86, noteRu: "Смеялся, когда считали яблоки", noteUz: "Olmalarni sanaganda kuldi"),
            MoodPoint(time: "18:00", value: 0.62, noteRu: "К вечеру немного устал, но игру с рыбками доиграл", noteUz: "Kechga borib biroz charchadi, lekin baliqchalar o‘yinini oxirigacha o‘ynadi"),
        ]
        if s.chat.isEmpty {
            s.chat = [
                ChatLine(fromParent: false, text: hello.0, textUz: hello.1),
                ChatLine(fromParent: true, text: "Мишка не слышит ребёнка", textUz: "Ayiqcha bolani eshitmayapti"),
                ChatLine(fromParent: false, text: "Проверьте, что AiQcha на планшете разрешён микрофон: Настройки → AiQcha → Микрофон. Если включён, напишите модель планшета, посмотрим.",
                         textUz: "Planshetda AiQcha’ga mikrofon ruxsati berilganini tekshiring: Sozlamalar → AiQcha → Mikrofon. Yoqilgan bo‘lsa, planshet modelini yozing, ko‘rib chiqamiz."),
            ]
        }
        s.packs = [
            PackSummary(slug: "numbers", titleRu: "Цифры", titleUz: "Raqamlar", unitCount: 10, comingSoon: false),
            PackSummary(slug: "colors", titleRu: "Цвета", titleUz: "Ranglar", unitCount: 0, comingSoon: true),
            PackSummary(slug: "letters", titleRu: "Буквы", titleUz: "Harflar", unitCount: 0, comingSoon: true),
            PackSummary(slug: "habits", titleRu: "Полезные привычки", titleUz: "Foydali odatlar", unitCount: 0, comingSoon: true),
        ]
        let unit = UnitRef(position: 3, titleRu: "Цифра 3", titleUz: "3 raqami")
        func block(_ id: String, _ pos: Int, _ kind: String, _ ru: String, _ uz: String) -> BlockView {
            BlockView(id: id, position: pos, kind: kind, status: "PLANNED", editedByParent: false, returning: false, unit: unit, titleRu: ru, titleUz: uz, alternatives: 3)
        }
        var days: [WeekView.Day] = []
        for i in 0..<7 {
            let study = i < 6
            let sessions: [SessionView] = !study ? [] : [
                SessionView(id: "s\(i)a", date: "day\(i)", slot: 1, startTime: "09:30", plannedMinutes: 15, status: i < 5 ? "DONE" : "PLANNED", unit: unit, blocks: [
                    block("b\(i)1", 0, "WARMUP", "Прыгаем, как зайчик, и считаем до 3", "Quyoncha kabi sakrab, 3 gacha sanaymiz"),
                    block("b\(i)2", 1, "LESSON", "Цифра 3: считаем яблоки", "3 raqami: olmalarni sanaymiz"),
                    block("b\(i)3", 2, "GAME", "Найди картинку, где рыбок 3", "3 ta baliqcha bor rasmni top"),
                ]),
                SessionView(id: "s\(i)b", date: "day\(i)", slot: 2, startTime: "18:00", plannedMinutes: 15, status: i < 5 ? "DONE" : "PLANNED", unit: unit, blocks: [
                    block("b\(i)4", 0, "WARMUP", "Тянемся к солнышку и считаем до 3", "Quyoshga qarab cho‘zilamiz va 3 gacha sanaymiz"),
                    block("b\(i)5", 1, "STORY", "Сказка в картинках про цифру 3", "3 raqami haqida rasmli ertak"),
                    block("b\(i)6", 2, "CHECK", "Сколько тут шариков?", "Bu yerda nechta shar bor?"),
                ]),
            ]
            days.append(.init(date: "day\(i)", weekday: i + 1, studyDay: study, sessions: sessions))
        }
        s.week = WeekView(from: "", to: "", days: days)
        s.report = PlanReport(
            packSlug: "numbers",
            units: (1...10).map { n in
                .init(position: n, titleRu: "Цифра \(n)", titleUz: "\(n) raqami", state: n <= 2 ? "KNOWN" : n == 3 ? "LEARNING" : "AHEAD", correctStreak: n == 3 ? 1 : n <= 2 ? 3 : 0, inPlan: true)
            },
            week: .init(total: 12, done: 5, planned: 6, missed: 1),
            returning: [.init(kind: "STORY", titleRu: "Сказка в картинках про цифру 3", titleUz: "3 raqami haqida rasmli ertak", outcome: "SKIPPED", skippedOn: nil, returnsOn: nil)])
    }

    static let alternatives: [String: [(String, String)]] = [
        "WARMUP": [("Прыгаем, как зайчик, и считаем до 3", "Quyoncha kabi sakrab, 3 gacha sanaymiz"), ("Хлопаем над головой и считаем до 3", "Bosh ustida chapak chalib, 3 gacha sanaymiz"), ("Топаем, как медведь, и считаем до 3", "Ayiqcha kabi do‘p-do‘p yuramiz va 3 gacha sanaymiz"), ("Тянемся к солнышку и считаем до 3", "Quyoshga qarab cho‘zilamiz va 3 gacha sanaymiz")],
        "LESSON": [("Цифра 3: считаем яблоки", "3 raqami: olmalarni sanaymiz"), ("Цифра 3: считаем машинки", "3 raqami: mashinalarni sanaymiz")],
        "GAME": [("Найди картинку, где рыбок 3", "3 ta baliqcha bor rasmni top"), ("Дай Мишке ягод: 3", "Ayiqchaga 3 ta rezavor ber")],
        "STORY": [("Сказка в картинках про цифру 3", "3 raqami haqida rasmli ertak"), ("Как Мишка считал звёзды", "Ayiqcha yulduzlarni qanday sanadi")],
        "CHECK": [("Сколько тут шариков?", "Bu yerda nechta shar bor?"), ("Где цифра 3?", "3 raqami qani?")],
    ]

    static func edit(_ s: Store, block: BlockView, _ action: String) {
        var b = block
        switch action {
        case "remove": b.status = "REMOVED"
        case "restore": b.status = "PLANNED"
        default:
            let options = alternatives[block.kind] ?? []
            if let i = options.firstIndex(where: { $0.0 == block.titleRu }) {
                let next = options[(i + 1) % options.count]
                b.titleRu = next.0; b.titleUz = next.1
            } else if let first = options.first { b.titleRu = first.0; b.titleUz = first.1 }
        }
        s.replace(b)
    }
}
