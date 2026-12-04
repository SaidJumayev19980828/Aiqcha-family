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
    /// Выходил ли Мишка на связь в последние две минуты (говорит сервер).
    @Published var deviceOnline = false
    @Published var onboarded = Store.saved.bool(forKey: "onboarded") { didSet { Self.saved.set(onboarded, forKey: "onboarded") } }

    // Управление Мишкой. Значения живут и в телефоне, и на сервере: устройство ребёнка забирает их оттуда.
    @Published var paused = Store.saved.bool(forKey: "paused") { didSet { Self.saved.set(paused, forKey: "paused") } }
    @Published var volume = Store.saved.object(forKey: "volume") as? Double ?? 0.7 { didSet { Self.saved.set(volume, forKey: "volume") } }
    @Published var music = Store.saved.object(forKey: "music") as? Bool ?? true { didSet { Self.saved.set(music, forKey: "music") } }
    /// «ЧЧ:мм» или пустая строка — время сна не задано.
    @Published var sleepAt = Store.saved.string(forKey: "sleepAt") ?? "20:30" { didSet { Self.saved.set(sleepAt, forKey: "sleepAt") } }

    /// Дошли ли настройки Мишки до сервера.
    enum ControlSync { case synced, waiting, unsupported }
    @Published var controlSync: ControlSync = Store.saved.bool(forKey: "controlPending") ? .waiting : .synced
    /// Есть изменения, которые сервер ещё не получил. Помним и после перезапуска, чтобы отправить их, а не затереть ответом сервера.
    private var controlPending = Store.saved.bool(forKey: "controlPending") { didSet { Self.saved.set(controlPending, forKey: "controlPending") } }
    /// Что сервер знает о настройках Мишки; nil — ещё не спрашивали.
    private var serverControl: BearControl?
    private var controlTask: Task<Void, Never>?
    private var controlRetry: Task<Void, Never>?

    @Published var chat: [ChatLine] = []

    /// Тема: «light», «dark» или «system» (как на телефоне).
    @Published var appearance = Store.saved.string(forKey: "appearance") ?? "light" { didSet { Self.saved.set(appearance, forKey: "appearance") } }
    var colorScheme: ColorScheme? { appearance == "dark" ? .dark : appearance == "light" ? .light : nil }

    @Published var packs: [PackSummary] = []
    @Published var settings = PlanSettings(packSlug: "numbers", nextPackSlug: nil, dailyMinutes: 30, sessionsPerDay: 2, days: [1, 2, 3, 4, 5, 6], startTimes: nil)
    @Published var week: WeekView?
    @Published var report: PlanReport?
    /// На экране пример, а не данные ребёнка. Включается только по кнопке «Посмотреть пример».
    /// Запоминаем его лишь у того, кто пришёл посмотреть пример без своей семьи на сервере.
    @Published var demo = Store.saved.bool(forKey: "demo") && (Store.saved.string(forKey: "bearId") ?? "").isEmpty {
        didSet { Self.saved.set(demo && !registered, forKey: "demo") }
    }
    /// Сервер не ответил при последней загрузке: на экранах то, что успели получить раньше, или честное «нет связи».
    @Published var offline = false
    /// Завтрашний день, когда он уже в следующей неделе (сегодня воскресенье).
    @Published var nextWeekDay: WeekView.Day?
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

    /// Убрать пример и показать то, что на самом деле знает сервер.
    func leaveDemo() async {
        demo = false; week = nil; report = nil; nextWeekDay = nil
        await load()
    }

    /// Всё, что показывают экраны, — с сервера. Если он не ответил, остаётся прежнее и флаг offline; пример сам не включается.
    func load() async {
        guard registered else {
            if demo { if week == nil { Demo.fill(self) }; return }
            // Знакомство пройдено, а семьи на сервере нет (он тогда не ответил) — пробуем ещё раз.
            if signedIn, onboarded, !busy {
                if !nickname.isEmpty { await register(nickname: nickname, birthYear: birthYear) }
                offline = !registered
            }
            return
        }
        busy = true; defer { busy = false }
        do {
            packs = try await api.packs()
            do { settings = try await api.settings(bear: bearId) }
            catch APIError.notFound { settings = try await api.save(settings, bear: bearId) }
            let fresh = try await api.week(bear: bearId)
            let freshReport = try await api.report(bear: bearId)
            week = fresh; report = freshReport
            demo = false; offline = false
            await loadTomorrow()
            await refreshDevice()
        } catch {
            if !demo { offline = true }
        }
    }

    /// В воскресенье «завтра» — уже следующая неделя: берём её первый день отдельным запросом.
    private func loadTomorrow() async {
        nextWeekDay = nil
        guard let w = week, let i = todayIndex, i == w.days.count - 1,
              let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) else { return }
        let f = DateFormatter()
        f.calendar = Calendar(identifier: .gregorian); f.locale = Locale(identifier: "en_US_POSIX"); f.dateFormat = "yyyy-MM-dd"
        nextWeekDay = try? await api.week(bear: bearId, from: f.string(from: tomorrow)).days.first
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
        bearId = ""; week = nil; report = nil; nextWeekDay = nil; demo = false; offline = false; onboarded = false
        deviceName = ""; deviceOnline = false
        controlTask?.cancel(); controlRetry?.cancel()
        serverControl = nil; controlPending = false; controlSync = .synced; paused = false
    }

    func signIn(_ via: String, email: String = "") {
        provider = via
        if !email.isEmpty { self.email = email }
        signedIn = true
    }

    func signOut() {
        forget(); signedIn = false; provider = ""; email = ""; chat = []
    }

    enum PairResult { case paired, wrongCode, noServer }

    /// Привязка устройства ребёнка по 6 цифрам с его экрана.
    /// Если семьи на сервере ещё нет, сначала создаём её: код привязывается к Мишке этого ребёнка.
    func pair(code: String) async -> PairResult {
        let digits = code.filter(\.isNumber)
        guard digits.count == 6 else { return .wrongCode }
        busy = true; defer { busy = false }
        if !registered { await register(nickname: nickname, birthYear: birthYear) }
        guard registered else { return .noServer }
        do {
            apply(try await api.pair(bear: bearId, code: digits))
            return .paired
        } catch APIError.notFound {
            return .wrongCode
        } catch {
            return .noServer
        }
    }

    /// Спросить сервер, на каком устройстве живёт Мишка, на связи ли он и что ему велено.
    func refreshDevice() async {
        guard registered, !demo else { return }
        if let found = try? await api.device(bear: bearId) { apply(found) }
        await refreshControl()
    }

    // MARK: Управление Мишкой

    private var localControl: BearControl {
        BearControl(paused: paused, volume: Int((volume * 100).rounded()), music: music, sleepAt: sleepAt.isEmpty ? nil : sleepAt, endSessionAt: nil)
    }

    /// Забрать настройки Мишки с сервера. Если в телефоне есть неотправленные изменения, сначала отправляем их.
    func refreshControl() async {
        guard registered, !demo else { return }
        if controlPending { await pushControl(); return }
        do {
            let c = try await api.control(bear: bearId)
            serverControl = c.settingsOnly
            paused = c.paused; volume = Double(c.volume) / 100; music = c.music; sleepAt = c.sleepAt ?? ""
            controlSync = .synced
        } catch let e as APIError where Self.unsupported(e) {
            controlSync = .unsupported
        } catch {}
    }

    /// Родитель что-то поменял на экране. Ползунок громкости шлёт десятки значений — ждём, пока палец остановится.
    func controlChanged(debounce: Bool = false) {
        guard registered, !demo, localControl != serverControl else { return }
        controlTask?.cancel()
        controlTask = Task {
            if debounce { try? await Task.sleep(nanoseconds: 500_000_000) }
            if Task.isCancelled { return }
            await pushControl()
        }
    }

    private func pushControl() async {
        guard registered, !demo else { return }
        let sending = localControl
        do {
            let saved = try await api.save(sending, bear: bearId)
            // Пока шёл запрос, родитель мог поменять что-то ещё: тогда сравнение ниже отправит и это.
            serverControl = saved.settingsOnly
            controlPending = false; controlSync = .synced; controlRetry?.cancel()
            if localControl != serverControl { controlChanged() }
        } catch let e as APIError where Self.unsupported(e) {
            controlPending = false; controlSync = .unsupported
        } catch {
            controlPending = true; controlSync = .waiting
            retryControlLater()
        }
    }

    /// Сервер не ответил: пробуем снова каждые 15 секунд, пока приложение открыто. После перезапуска — при первой загрузке.
    private func retryControlLater() {
        controlRetry?.cancel()
        controlRetry = Task {
            try? await Task.sleep(nanoseconds: 15_000_000_000)
            if Task.isCancelled || !controlPending { return }
            await pushControl()
        }
    }

    enum EndResult { case done, notSent, unsupported }

    /// «Закончить занятие». Команду не откладываем: дойди она через час, Мишка оборвал бы уже другое занятие.
    func endSession() async -> EndResult {
        if demo { return .done }
        guard registered else { return .notSent }
        do {
            _ = try await api.endSession(bear: bearId)
            return .done
        } catch let e as APIError where Self.unsupported(e) {
            return .unsupported
        } catch {
            return .notSent
        }
    }

    /// Сервер старой версии: таких адресов у него ещё нет.
    private static func unsupported(_ e: APIError) -> Bool {
        switch e {
        case .notFound, .server(405), .server(501): true
        default: false
        }
    }

    func unpair() async {
        guard registered, !demo else { deviceName = ""; deviceOnline = false; return }
        if (try? await api.unpair(bear: bearId)) != nil { apply(nil) }
    }

    private func apply(_ device: BearDevice?) {
        deviceName = device.map { $0.deviceKind ?? "device" } ?? ""
        deviceOnline = device?.online ?? false
    }

    /// Как показать устройство: «iPad», «iPhone» или общее слово, если вид неизвестен.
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
    /// fresh — не пример, а то, что сервер отдаёт только что созданной семье: план есть, занятий ещё не было.
    /// Нужен для картинок в сборке, где сервера нет.
    static func fill(_ s: Store, fresh: Bool = false) {
        s.demo = !fresh
        s.offline = false
        s.nextWeekDay = nil
        if s.chat.isEmpty && !fresh {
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
        let unit = fresh ? UnitRef(position: 1, titleRu: "Цифра 1", titleUz: "1 raqami") : UnitRef(position: 3, titleRu: "Цифра 3", titleUz: "3 raqami")
        var passed = false
        func block(_ id: String, _ pos: Int, _ kind: String, _ ru: String, _ uz: String) -> BlockView {
            BlockView(id: id, position: pos, kind: kind, status: passed ? "DONE" : "PLANNED", editedByParent: false, returning: false, unit: unit, titleRu: ru, titleUz: uz, alternatives: 3)
        }
        var days: [WeekView.Day] = []
        for i in 0..<7 {
            let study = i < 6
            passed = !fresh && i < 5
            let sessions: [SessionView] = !study ? [] : [
                SessionView(id: "s\(i)a", date: "day\(i)", slot: 1, startTime: "09:30", plannedMinutes: 15, status: passed ? "DONE" : "PLANNED", unit: unit, blocks: [
                    block("b\(i)1", 0, "WARMUP", "Прыгаем, как зайчик, и считаем до 3", "Quyoncha kabi sakrab, 3 gacha sanaymiz"),
                    block("b\(i)2", 1, "LESSON", "Цифра 3: считаем яблоки", "3 raqami: olmalarni sanaymiz"),
                    block("b\(i)3", 2, "GAME", "Найди картинку, где рыбок 3", "3 ta baliqcha bor rasmni top"),
                ]),
                SessionView(id: "s\(i)b", date: "day\(i)", slot: 2, startTime: "18:00", plannedMinutes: 15, status: passed ? "DONE" : "PLANNED", unit: unit, blocks: [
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
                fresh ? PlanReport.Unit(position: n, titleRu: "Цифра \(n)", titleUz: "\(n) raqami", state: "AHEAD", correctStreak: 0, inPlan: true)
                      : PlanReport.Unit(position: n, titleRu: "Цифра \(n)", titleUz: "\(n) raqami", state: n <= 2 ? "KNOWN" : n == 3 ? "LEARNING" : "AHEAD", correctStreak: n == 3 ? 1 : n <= 2 ? 3 : 0, inPlan: true)
            },
            week: fresh ? PlanReport.Week(total: 12, done: 0, planned: 12, missed: 0) : PlanReport.Week(total: 12, done: 5, planned: 6, missed: 1),
            returning: fresh ? [] : [PlanReport.Returning(kind: "STORY", titleRu: "Сказка в картинках про цифру 3", titleUz: "3 raqami haqida rasmli ertak", outcome: "SKIPPED", skippedOn: nil, returnsOn: nil)])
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
