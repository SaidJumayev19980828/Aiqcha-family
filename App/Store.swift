import SwiftUI

/// Всё состояние приложения: кто ребёнок, настройки конструктора, план недели и отчёт.
@MainActor
final class Store: ObservableObject {
    private static let saved = UserDefaults.standard
    @Published var server = Store.homeServer(Store.saved.string(forKey: "server")) { didSet { Self.saved.set(server, forKey: "server") } }
    @Published var bearId = Store.saved.string(forKey: "bearId") ?? "" { didSet { Self.saved.set(bearId, forKey: "bearId") } }
    @Published var nickname = Store.saved.string(forKey: "nickname") ?? "" { didSet { Self.saved.set(nickname, forKey: "nickname") } }
    /// Язык приложения и Мишки. Устройство ребёнка берёт язык с сервера, поэтому каждое изменение уходит туда.
    @Published var lang = Store.saved.string(forKey: "lang") ?? "ru" {
        didSet {
            Self.saved.set(lang, forKey: "lang"); Lang.uz = lang == "uz"
            if lang != oldValue { langPending = true; Task { await pushLang() } }
        }
    }
    /// Семья и ребёнок на сервере: нужны, чтобы сменить язык ребёнка. Пусто у тех, кто зарегистрировался до этой версии.
    @Published var familyId = Store.saved.string(forKey: "familyId") ?? "" { didSet { Self.saved.set(familyId, forKey: "familyId") } }
    @Published var childId = Store.saved.string(forKey: "childId") ?? "" { didSet { Self.saved.set(childId, forKey: "childId") } }
    /// Язык ещё не дошёл до сервера: отправим при следующей загрузке.
    private var langPending = Store.saved.bool(forKey: "langPending") { didSet { Self.saved.set(langPending, forKey: "langPending") } }
    /// Язык не удалось отправить: короткая строка под выбором языка.
    @Published var langMessage: String?
    @Published var birthYear = Store.saved.object(forKey: "birthYear") as? Int ?? (Calendar.current.component(.year, from: .now) - 3) { didSet { Self.saved.set(birthYear, forKey: "birthYear") } }

    // Вход. Настоящий — по почте с кодом и через Apple, если сервер их включил.
    // Если у сервера входа ещё нет, остаётся прежний экран без проверки: см. «Временный вход без сервера».
    @Published var signedIn = Store.saved.bool(forKey: "signedIn") { didSet { Self.saved.set(signedIn, forKey: "signedIn") } }
    @Published var provider = Store.saved.string(forKey: "provider") ?? "" { didSet { Self.saved.set(provider, forKey: "provider") } }
    @Published var email = Store.saved.string(forKey: "email") ?? "" { didSet { Self.saved.set(email, forKey: "email") } }
    /// Ключ входа. Лежит в связке ключей телефона; nil — входа через сервер не было.
    @Published private(set) var token: String? = Keychain.read("token")
    @Published var accountId = Store.saved.string(forKey: "accountId") ?? "" { didSet { Self.saved.set(accountId, forKey: "accountId") } }
    /// Что показывать на экране входа.
    enum LoginMode: Equatable {
        /// Сервер ещё не ответил, какие способы включены: показываем только почту.
        case loading
        case server(AuthProviders)
        /// У сервера нет входа или он недоступен: прежний экран без проверки.
        case legacy
    }
    @Published var loginMode = LoginMode.loading
    /// Короткая строка на экране входа: «вход устарел», «не получилось войти через Apple».
    @Published var loginMessage: String?
    /// PIN приложения задан (хеш в связке ключей, см. App/Lock.swift). Нет — после входа просим придумать.
    @Published var hasPin = PinVault.exists
    /// На экране замок: просим PIN, данные под ним не видны.
    @Published var locked = Store.lockedAtLaunch()

    /// Режим «Пусть Мишка решает»: ИИ сам меняет план и пишет итоги. По умолчанию выключен.
    @Published var aiMode = Store.saved.bool(forKey: "aiMode") { didSet { Self.saved.set(aiMode, forKey: "aiMode") } }
    /// Устройство ребёнка, к которому привязан Мишка.
    @Published var deviceName = Store.saved.string(forKey: "deviceName") ?? "" { didSet { Self.saved.set(deviceName, forKey: "deviceName") } }
    /// Выходил ли Мишка на связь в последние две минуты (говорит сервер).
    @Published var deviceOnline = false
    @Published var onboarded = Store.saved.bool(forKey: "onboarded") { didSet { Self.saved.set(onboarded, forKey: "onboarded") } }

    // Управление Мишкой. Главное значение хранит сервер: оттуда его забирает устройство ребёнка.
    // Менять только через setPaused, setVolume, setMusic и setSleep — они отправляют изменение на сервер.
    @Published var paused = false
    @Published var volume = Store.saved.object(forKey: "volume") as? Double ?? 0.7 { didSet { Self.saved.set(volume, forKey: "volume") } }
    @Published var music = Store.saved.object(forKey: "music") as? Bool ?? true { didSet { Self.saved.set(music, forKey: "music") } }
    /// «ЧЧ:мм» или пустая строка — время сна не задано.
    @Published var sleepAt = Store.saved.string(forKey: "sleepAt") ?? "20:30" { didSet { Self.saved.set(sleepAt, forKey: "sleepAt") } }
    /// Сервер старой версии про управление не знает: оно остаётся в телефоне, как раньше. Это не ошибка.
    @Published var controlLocal = false
    /// Сервер не принял изменение: короткая строка под управлением.
    @Published var controlMessage: String?
    /// Сообщение относится к громкости или музыке (они в другом разделе настроек).
    @Published var controlMessageSound = false
    /// Что о Мишке знает сервер (или телефон, если сервер ещё не отвечал); nil — пока ничего не меняли и не спрашивали.
    private var confirmed: BearControl?
    /// Изменения уходят по очереди, чтобы ответ на раннее не затёр более позднее.
    private var controlChain: Task<Void, Never>?
    /// Сколько изменений ещё в пути.
    private var controlBusy = 0
    /// Счётчик изменений родителя: по нему видно, что ответ сервера успел устареть.
    private var controlEdits = 0
    private var volumeTask: Task<Void, Never>?
    /// Палец ещё на ползунке громкости: значение на экране не трогаем.
    private var volumeMoving = false

    /// Демо или занятия по плану; nil — сервер не сказал (старая версия или пример).
    @Published var access: BearAccess?

    @Published var chat: [ChatLine] = []

    /// Тема: «light», «dark» или «system» (как на телефоне).
    @Published var appearance = Store.saved.string(forKey: "appearance") ?? "light" { didSet { Self.saved.set(appearance, forKey: "appearance") } }
    var colorScheme: ColorScheme? { appearance == "dark" ? .dark : appearance == "light" ? .light : nil }

    @Published var packs: [PackSummary] = []
    /// Плана на сервере ещё нет или в нём не выбран пакет: Мишке нечего вести, на «Сегодня» — «Выберите пакет».
    @Published var planMissing = false
    /// Новостей, которые родитель ещё не открывал (значок на колокольчике). Пока новости лежат в приложении.
    @Published var unreadNews = 2

    /// Пакеты в каталоге: по порядку, который задал сервер.
    var catalog: [PackSummary] {
        packs.enumerated().sorted { ($0.element.sortOrder ?? Int.max, $0.offset) < ($1.element.sortOrder ?? Int.max, $1.offset) }.map(\.element)
    }
    /// Пакет, по которому Мишка занимается сейчас; nil — плана ещё нет.
    var currentPackSlug: String? { planMissing || settings.packSlug.isEmpty ? nil : settings.packSlug }

    /// «Заниматься по этому пакету». Плана ещё не было — сохраняем его сразу с настройками по умолчанию
    /// (поменять их можно потом в «Плане»). true — сохранилось (или это пример).
    func choosePack(_ slug: String) async -> Bool {
        if planMissing {
            var fresh = Store.defaultSettings
            fresh.packSlug = slug
            settings = fresh
        } else {
            settings.packSlug = slug
            if settings.nextPackSlug == slug { settings.nextPackSlug = nil }
        }
        message = nil
        await saveSettings()
        return message == nil
    }

    /// «Поставить следующим» / убрать: пакет, который Мишка начнёт, когда закончится текущий.
    func setNextPack(_ slug: String?) async {
        settings.nextPackSlug = slug
        message = nil
        await saveSettings()
    }
    /// Каждое изменение родителя (не ответ сервера) отмечается: свежая загрузка тогда не затрёт его старым планом.
    /// План по умолчанию: 2 занятия в день по 20 минут, с понедельника по субботу.
    static let defaultSettings = PlanSettings(packSlug: "numbers", nextPackSlug: nil, sessionMinutes: 20, sessionsPerDay: 2, days: [1, 2, 3, 4, 5, 6], startTimes: nil)
    @Published var settings = Store.defaultSettings {
        didSet { if !settingsFromServer { planEdits += 1 } }
    }
    private var settingsFromServer = false
    /// Счётчик изменений плана родителем и сколько их ещё в пути: по ним видно, что загруженный план успел устареть.
    private var planEdits = 0
    private var planBusy = 0
    @Published var week: WeekView?
    @Published var report: PlanReport?
    /// Завтрашний день, когда он уже в следующей неделе (сегодня воскресенье).
    @Published var nextDay: WeekView.Day?
    /// Сервер не ответил: на экране пример, а не настоящие данные.
    @Published var demo = false
    @Published var busy = false
    @Published var message: String?

    // Свежие данные. Сервер меняет их сам (ребёнок прошёл занятие, Мишка вышел на связь),
    // поэтому приложение загружает их снова: при возвращении в приложение, при открытии вкладок и настроек,
    // раз в минуту на «Сегодня» и в настройках, и когда родитель тянет экран вниз.
    /// Загрузка, которая идёт сейчас: вторую одновременно не начинаем.
    private var loading: Task<Void, Never>?
    /// Когда данные последний раз пришли с сервера целиком.
    private var lastLoaded: Date?
    /// Первая загрузка после запуска закончилась: до неё тихо обновлять нечего.
    private var started = false
    /// Родитель сам открыл пример («Показать пример»): его не заменяем и в сеть за ним не ходим.
    private var exampleChosen = false

    /// Адрес сервера по умолчанию — Мак дома. Пустой или «localhost» (с телефона он недостижим) заменяем на него.
    nonisolated static func homeServer(_ saved: String?) -> String {
        let home = "http://MacBooks-MacBook-Pro.local:8080"
        guard let saved, !saved.isEmpty, !saved.contains("localhost") else { return home }
        return saved
    }

    var api: API { API(base: server, token: token) }
    var registered: Bool { !bearId.isEmpty }
    var sessionMinutes: Int { settings.sessionMinutes }

    func title(_ ru: String, _ uz: String) -> String { lang == "uz" ? uz : ru }

    /// Название задания; если сервер его не прислал — вид блока («Урок», «Игра»).
    func title(_ ru: String?, _ uz: String?, kind: String) -> String {
        let first = (lang == "uz" ? uz : ru) ?? "", second = (lang == "uz" ? ru : uz) ?? ""
        return !first.isEmpty ? first : !second.isEmpty ? second : Ink.kindName(kind)
    }

    /// День «ГГГГ-ММ-ДД» по календарю телефона — так же дни называет сервер.
    static func isoDay(_ date: Date) -> String {
        var calendar = Calendar(identifier: .gregorian)
        calendar.timeZone = .current
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    /// Регистрация, которая идёт сейчас: двойное нажатие не должно создать вторую семью.
    private var registering: Task<Void, Never>?

    /// Новая семья на сервере — только если в телефоне её ещё нет. Есть прежняя (до выхода) — берём её.
    func register(nickname: String, birthYear: Int?) async {
        if let running = registering { await running.value; return }
        if registered { return }
        if restorePrevious(anyAccount: token == nil) { await load(); return }
        let task = Task { await self.createFamily(nickname: nickname, birthYear: birthYear); self.registering = nil }
        registering = task
        await task.value
    }

    private func createFamily(nickname: String, birthYear: Int?) async {
        busy = true; defer { busy = false }
        do {
            let made = try await api.createFamily(nickname: nickname, birthYear: birthYear, lang: lang)
            self.nickname = nickname
            bearId = made.bearId
            familyId = made.familyId; childId = made.childId
            langPending = false
            Self.saved.removeObject(forKey: "previousFamily")
            await claimFamily()
            message = nil
            await load()
        } catch {
            message = L("Сервер не отвечает. Проверьте адрес: значок шестерёнки.", "Server javob bermayapti. Manzilni tekshiring: sozlamalar belgisi.")
        }
    }

    /// Пример без сервера — только посмотреть экраны.
    func enterDemo() {
        exampleChosen = true
        nickname = nickname.isEmpty ? "Амир" : nickname
        Demo.fill(self)
    }

    /// Всё, что показывают «Сегодня», «Неделя» и «Прогресс», приходит с сервера.
    /// Сервер не ответил или семьи на нём ещё нет — на экранах пример, и он подписан.
    /// Загрузка по просьбе (запуск, вход, новый адрес сервера): идёт всегда, но после той, что уже в пути.
    func load() async {
        exampleChosen = false
        while let running = loading { await running.value }
        await begin(quiet: false)
    }

    /// Тихое обновление: вернулись в приложение, открыли вкладку или настройки, прошла минута, потянули экран вниз.
    /// Пока идёт загрузка — ждём её, а не начинаем вторую; данные пришли меньше 5 секунд назад — ничего не делаем.
    /// В примере (семьи на сервере нет, родитель сам открыл пример, картинки для сборки) в сеть не ходим.
    func refresh() async {
        guard started, registered, !exampleChosen, Shots.requested == nil else { return }
        if let running = loading { await running.value; return }
        if let last = lastLoaded, Date.now.timeIntervalSince(last) < 5 { return }
        await begin(quiet: true)
    }

    private func begin(quiet: Bool) async {
        let task = Task {
            await self.fetchAll(quiet: quiet)
            self.loading = nil
        }
        loading = task
        await task.value
    }

    /// quiet — обновление само по себе: без «занято» на кнопках, и если сервер не ответил,
    /// на экране остаётся то, что уже было, а не пример.
    private func fetchAll(quiet: Bool) async {
        guard registered else {
            if signedIn && onboarded && week == nil { Demo.fill(self) }
            return
        }
        if !quiet { busy = true }
        defer { if !quiet { busy = false } }
        let edits = planEdits
        do {
            let freshPacks = try await api.packs()
            // Плана нет (404) или в нём нет пакета: сами его не создаём — родитель выбирает пакет на «Сегодня».
            var freshSettings: PlanSettings
            do { freshSettings = try await api.settings(bear: bearId) }
            catch APIError.notFound { freshSettings = Store.defaultSettings; freshSettings.packSlug = "" }
            let missing = freshSettings.packSlug.isEmpty
            let freshWeek: WeekView?, freshReport: PlanReport?
            if missing {
                freshWeek = try? await api.week(bear: bearId)
                freshReport = try? await api.report(bear: bearId)
            } else {
                freshWeek = try await api.week(bear: bearId)
                freshReport = try await api.report(bear: bearId)
            }
            var freshTomorrow: WeekView.Day? = nil
            if let freshWeek { freshTomorrow = await tomorrowDay(in: freshWeek) }
            packs = freshPacks
            // Пока шла загрузка, родитель поменял план: его изменение важнее, свежий план придёт вместе с ним.
            if edits == planEdits && planBusy == 0 {
                takeSettings(freshSettings)
                planMissing = missing
                week = freshWeek; report = freshReport; nextDay = freshTomorrow
            }
            demo = false
            await refreshBear()
            if langPending { await pushLang() }
            lastLoaded = .now
        } catch APIError.server(401) where token != nil {
            // Сервер требует вход, а наш ключ больше не действует. Семья остаётся в телефоне: войдёт тот же родитель.
            signOutHere(keepFamily: true)
            loginMessage = L("Вход устарел. Войдите ещё раз.", "Kirish muddati tugadi. Qaytadan kiring.")
        } catch {
            if !quiet || week == nil { Demo.fill(self) }
        }
    }

    /// Ответ сервера о настройках: это не изменение родителя.
    private func takeSettings(_ fresh: PlanSettings) {
        settingsFromServer = true
        settings = fresh
        settingsFromServer = false
    }

    /// В воскресенье «завтра» — уже следующая неделя: её первый день спрашиваем отдельно.
    private func tomorrowDay(in w: WeekView) async -> WeekView.Day? {
        guard let i = todayIndex(in: w), i == w.days.count - 1,
              let tomorrow = Calendar.current.date(byAdding: .day, value: 1, to: .now) else { return nil }
        return try? await api.week(bear: bearId, from: Store.isoDay(tomorrow)).days.first
    }

    private func loadTomorrow() async {
        guard let w = week else { nextDay = nil; return }
        nextDay = await tomorrowDay(in: w)
    }

    func saveSettings() async {
        if demo { return }
        // Пакет ещё не выбран: план сохраним целиком, когда родитель его выберет.
        if settings.packSlug.isEmpty { return }
        planBusy += 1; defer { planBusy -= 1 }
        do {
            takeSettings(try await api.save(settings, bear: bearId))
            planMissing = false
            message = nil
            week = try await api.week(bear: bearId)
            report = try await api.report(bear: bearId)
            await loadTomorrow()
        } catch { message = L("Не получилось сохранить: сервер не отвечает.", "Saqlab bo‘lmadi: server javob bermayapti.") }
    }

    func edit(block: BlockView, _ action: String) async {
        if demo { Demo.edit(self, block: block, action); return }
        planEdits += 1; planBusy += 1; defer { planBusy -= 1 }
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
        bearId = ""; familyId = ""; childId = ""; langPending = false; langMessage = nil; week = nil; report = nil; nextDay = nil; demo = false; onboarded = false; deviceName = ""; deviceOnline = false
        volumeTask?.cancel(); volumeMoving = false
        confirmed = nil; controlLocal = false; controlMessage = nil; paused = false; access = nil
        lastLoaded = nil; exampleChosen = false; planMissing = false
    }

    // MARK: Вход

    /// Первое, что делает приложение: проверяет вход и загружает данные.
    func start() async {
        await checkSession()
        await load()
        started = true
    }

    /// Ключ входа ещё действует? Если сервер его не узнал — выходим на экран входа и говорим почему.
    private func checkSession() async {
        guard token != nil else { return }
        do {
            let session = try await api.me()
            adopt(session, via: provider, email: "")
            await claimIfMissing(session)
        } catch AuthError.expired {
            signOutHere(keepFamily: true)
            loginMessage = L("Вход устарел. Войдите ещё раз.", "Kirish muddati tugadi. Qaytadan kiring.")
        } catch {}
    }

    /// Какие способы входа включены на сервере. Старый или недоступный сервер — прежний экран.
    func loadProviders() async {
        if Shots.requested != nil { return }
        do {
            loginMode = .server(try await api.providers())
        } catch AuthError.oldServer {
            loginMode = .legacy
        } catch AuthError.offline {
            loginMode = .legacy
        } catch {
            if loginMode == .loading { loginMode = .server(AuthProviders(email: true, apple: false, google: false, telegram: false)) }
        }
    }

    enum CodeSent { case sent, tooSoon, noServer, failed }

    /// Попросить код на почту.
    func emailStart(_ email: String) async -> CodeSent {
        if loginMode == .legacy { return .sent }
        do {
            try await api.emailStart(email: email, lang: lang)
            return .sent
        } catch AuthError.tooSoon {
            return .tooSoon
        } catch AuthError.offline {
            return .noServer
        } catch AuthError.oldServer {
            loginMode = .legacy
            return .sent
        } catch {
            return .failed
        }
    }

    enum CodeResult { case ok, wrongCode, tooMany, noServer, failed }

    /// Войти по коду из письма.
    func emailVerify(_ email: String, code: String) async -> CodeResult {
        if loginMode == .legacy { legacySignIn("email", email: email); return .ok }
        do {
            let session = try await api.emailVerify(email: email, code: code, familyId: familyId)
            adopt(session, via: "email", email: email)
            await claimIfMissing(session)
            await load()
            return .ok
        } catch AuthError.wrongCode {
            return .wrongCode
        } catch AuthError.tooMany {
            return .tooMany
        } catch AuthError.offline {
            return .noServer
        } catch {
            return .failed
        }
    }

    /// Вход через Apple: системное окно отдаёт identityToken, сервер его проверяет.
    func signInWithApple() async {
        loginMessage = nil
        if loginMode == .legacy { legacySignIn("apple"); return }
        do {
            let identity = try await AppleSignIn().identityToken()
            let session = try await api.apple(identityToken: identity, familyId: familyId)
            adopt(session, via: "apple", email: "")
            await claimIfMissing(session)
            await load()
        } catch AppleSignIn.Failure.cancelled {
            // Родитель сам закрыл окно — говорить не о чем.
        } catch AuthError.notConfigured {
            loginMessage = L("Вход через Apple на сервере пока не настроен. Войдите по почте.", "Apple orqali kirish serverda hali sozlanmagan. Pochta orqali kiring.")
        } catch AuthError.offline {
            loginMessage = L("Нет связи с сервером. Проверьте интернет и попробуйте ещё раз.", "Server bilan aloqa yo‘q. Internetni tekshirib, qayta urinib ko‘ring.")
        } catch {
            loginMessage = L("Не получилось войти через Apple. Попробуйте ещё раз или войдите по почте.", "Apple orqali kirib bo‘lmadi. Qayta urinib ko‘ring yoki pochta orqali kiring.")
        }
    }

    /// Семья создана уже после входа: просим сервер записать её за вошедшим родителем.
    /// Не получилось — попробуем при следующем запуске.
    private func claimFamily() async {
        guard token != nil, !familyId.isEmpty else { return }
        try? await api.claimFamily(familyId)
    }

    /// Семья в телефоне есть, а за родителем на сервере не записана (в прошлый раз не было связи) — записываем.
    private func claimIfMissing(_ session: Session) async {
        if !familyId.isEmpty && !session.families.contains(where: { $0.familyId == familyId }) { await claimFamily() }
    }

    /// Сервер узнал родителя: запоминаем ключ входа и берём семью. Семья, которая уже есть в телефоне, главнее:
    /// к ней привязано устройство ребёнка, и её мы не меняем на другую (сервер мог ещё не записать её за родителем —
    /// тогда её допишет claimIfMissing). Семьи в телефоне нет — берём прежнюю этого же родителя (до «Выйти»),
    /// а если и её нет — первую семью родителя на сервере. Нет ничего — дальше идёт знакомство, как обычно.
    private func adopt(_ session: Session, via: String, email: String) {
        // Новый вход (не проверка при запуске): старый PIN, если остался в связке ключей, не годится — зададут новый.
        if !signedIn { clearPin() }
        if let fresh = session.token, !fresh.isEmpty {
            token = fresh
            Keychain.save(fresh, as: "token")
        }
        accountId = session.accountId
        provider = via
        if !email.isEmpty { self.email = email }
        if !registered { _ = restorePrevious(anyAccount: false) }
        let families = session.families.filter { !$0.children.isEmpty }
        // Своя семья — по номеру семьи или по Мишке (у телефонов старых версий номера семьи нет).
        let mine = families.first { f in f.familyId == familyId || (registered && f.children.contains { $0.bearId == bearId }) }
        if registered && mine == nil {
            onboarded = true
        } else if let family = mine ?? families.first {
            let child = family.children.first { $0.bearId == bearId } ?? family.children[0]
            if child.bearId != bearId {
                // Другой Мишка, чем был в телефоне: прежние данные и пример убираем, имя и язык берём с сервера.
                week = nil; report = nil; nextDay = nil; demo = false; access = nil; confirmed = nil
                deviceName = ""; deviceOnline = false
                if let name = child.nickname, !name.isEmpty { nickname = name }
                if let year = child.birthYear { birthYear = year }
                if let spoken = child.lang, spoken == "ru" || spoken == "uz" { lang = spoken }
                bearId = child.bearId
            }
            familyId = family.familyId
            childId = child.childId
            langPending = false
            onboarded = true
        }
        loginMessage = nil
        signedIn = true
    }

    /// «Выйти»: сервер забывает ключ входа, телефон — ключ и данные семьи.
    func signOut() {
        let leaving = api
        if token != nil { Task { await leaving.logout() } }
        signOutHere()
    }

    /// «Забыли PIN?» на замке: выходим только в телефоне (семья запоминается, как при «Выйти»),
    /// родитель входит снова по почте и придумывает новый PIN.
    func forgotPin() {
        signOutHere()
        loginMessage = L("Войдите снова, чтобы задать новый PIN-код.", "Yangi PIN-kod o‘rnatish uchun qayta kiring.")
    }

    /// keepFamily — вход просто устарел: семья и Мишка остаются в телефоне, войдёт тот же родитель.
    /// «Выйти» данные семьи с экранов стирает, но запоминает, какая это была семья: если на этом телефоне снова
    /// войдёт тот же родитель (или вход без сервера), берём её же, а не создаём вторую с тем же ребёнком.
    private func signOutHere(keepFamily: Bool = false) {
        if !keepFamily && registered {
            Self.saved.set(["accountId": accountId, "familyId": familyId, "childId": childId, "bearId": bearId,
                            "nickname": nickname, "deviceName": deviceName], forKey: "previousFamily")
        }
        token = nil
        Keychain.delete("token")
        accountId = ""
        if !keepFamily { forget() }
        signedIn = false; provider = ""; email = ""; chat = []
        clearPin()
    }

    /// Вернуть семью, которая была в телефоне до «Выйти». anyAccount — без проверки родителя (вход без сервера);
    /// иначе только если это семья того же родителя или семья, созданная ещё без входа.
    @discardableResult
    private func restorePrevious(anyAccount: Bool) -> Bool {
        guard !registered, let prev = Self.saved.dictionary(forKey: "previousFamily") as? [String: String],
              let bear = prev["bearId"], !bear.isEmpty else { return false }
        let owner = prev["accountId"] ?? ""
        guard anyAccount || owner.isEmpty || owner == accountId else { return false }
        familyId = prev["familyId"] ?? ""; childId = prev["childId"] ?? ""
        if let name = prev["nickname"], !name.isEmpty { nickname = name }
        deviceName = prev["deviceName"] ?? ""
        bearId = bear
        onboarded = true
        Self.saved.removeObject(forKey: "previousFamily")
        return true
    }

    // MARK: Временный вход без сервера
    // Только пока у сервера нет входа (404 на /auth/providers) или он недоступен: любая кнопка просто пускает дальше,
    // как было раньше. Когда сервер с входом будет работать всегда, это место и LoginMode.legacy нужно убрать.

    func legacySignIn(_ via: String, email: String = "") {
        if !signedIn { clearPin() }
        provider = via
        if !email.isEmpty { self.email = email }
        // Без сервера входа родителя не проверить: семья, что была в телефоне до «Выйти», возвращается как есть.
        if restorePrevious(anyAccount: true) { Task { await load() } }
        signedIn = true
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

    /// Спросить сервер, на каком устройстве живёт Мишка и на связи ли он.
    func refreshDevice() async {
        guard registered, !demo else { return }
        // Ответ сервера заменяет то, что было: и «на связи», и «устройство отвязали» (nil).
        do { apply(try await api.device(bear: bearId)) } catch {}
    }

    /// Отправить язык ребёнка на сервер. Семьи на сервере нет — язык уйдёт вместе с регистрацией.
    func pushLang() async {
        guard registered, !demo, langPending else { return }
        guard !familyId.isEmpty, !childId.isEmpty else { langPending = false; return }
        let sending = lang
        do {
            try await api.updateChild(family: familyId, child: childId, lang: sending)
            if sending == lang { langPending = false }
            langMessage = nil
        } catch APIError.notFound {
            langPending = false
        } catch {
            langMessage = L("Язык сохранён в телефоне. Мишке он придёт, когда сервер ответит.", "Til telefonda saqlandi. Server javob berganda Ayiqchaga yetib boradi.")
        }
    }

    /// Всё про самого Мишку: устройство, что ему велено, демо или план.
    func refreshBear() async {
        await refreshDevice()
        await refreshControl()
        await refreshAccess()
    }

    /// Демо или занятия по плану. Сервер старой версии этого не знает — тогда ничего не показываем.
    func refreshAccess() async {
        guard registered, !demo else { return }
        do {
            access = try await api.access(bear: bearId)
        } catch let e as APIError where e.oldServer {
            access = nil
        } catch {}
    }

    // MARK: Управление Мишкой

    /// То, что сейчас на экране.
    private var shownControl: BearControl {
        BearControl(paused: paused, sleepAt: sleepAt.isEmpty ? nil : sleepAt, volume: Int((volume * 100).rounded()), music: music)
    }

    /// Что сейчас велено Мишке — с сервера.
    func refreshControl() async {
        guard registered, !demo else { return }
        let edits = controlEdits
        do {
            let known = try await api.control(bear: bearId)
            controlLocal = false
            // Пока шёл запрос, родитель что-то поменял: этот ответ уже устарел, свежий придёт на само изменение.
            if edits == controlEdits && controlBusy == 0 && !volumeMoving {
                confirmed = known
                settle()
            }
        } catch let e as APIError where e.oldServer {
            controlLocal = true
        } catch {}
    }

    func setPaused(_ on: Bool) {
        rememberShown()
        paused = on
        send(.paused(on), sound: false)
    }

    func setMusic(_ on: Bool) {
        rememberShown()
        music = on
        send(.music(on), sound: true)
    }

    /// time — «ЧЧ:мм» или пустая строка: времени сна нет.
    func setSleep(_ time: String) {
        rememberShown()
        sleepAt = time
        send(.sleep(time.isEmpty ? nil : time), sound: false)
    }

    /// Ползунок шлёт десятки значений подряд: ждём, пока палец остановится, и отправляем одно.
    func setVolume(_ level: Double) {
        rememberShown()
        volume = level
        volumeMoving = true
        controlEdits += 1
        volumeTask?.cancel()
        volumeTask = Task {
            try? await Task.sleep(nanoseconds: 400_000_000)
            if Task.isCancelled { return }
            self.volumeMoving = false
            self.send(.volume(Int((level * 100).rounded())), sound: true)
        }
    }

    /// Перед первым изменением запоминаем, что было: к этому вернёмся, если сервер откажет.
    private func rememberShown() {
        if confirmed == nil { confirmed = shownControl }
    }

    /// Изменение уже на экране; отправляем его на сервер после тех, что ушли раньше.
    private func send(_ change: ControlChange, sound: Bool) {
        controlMessage = nil
        controlEdits += 1
        guard registered, !demo else { confirmed = shownControl; return }
        let previous = controlChain
        controlBusy += 1
        controlChain = Task {
            if let previous { await previous.value }
            await self.push(change, sound: sound)
        }
    }

    private func push(_ change: ControlChange, sound: Bool) async {
        defer { controlBusy -= 1; settle() }
        guard registered, !demo else { return }
        do {
            confirmed = try await api.save(change, bear: bearId)
            controlLocal = false
        } catch let e as APIError where e.oldServer {
            // Сервер старой версии: управление остаётся в телефоне, ошибки не показываем.
            controlLocal = true
            confirmed = (confirmed ?? shownControl).with(change)
        } catch {
            controlMessage = controlProblem(error)
            controlMessageSound = sound
        }
    }

    /// Когда все изменения дошли или не дошли, на экране остаётся то, что на самом деле знает сервер:
    /// принятое сохраняется, отвергнутое возвращается назад.
    private func settle() {
        guard controlBusy == 0, !volumeMoving, let known = confirmed else { return }
        if paused != known.paused { paused = known.paused }
        if music != known.music { music = known.music }
        if sleepAt != (known.sleepAt ?? "") { sleepAt = known.sleepAt ?? "" }
        let level = Double(known.volume) / 100
        if abs(level - volume) > 0.004 { volume = level }
    }

    private func controlProblem(_ error: Error) -> String {
        if let e = error as? APIError, case .offline = e {
            return L("Не получилось: сервер не отвечает.", "Bo‘lmadi: server javob bermayapti.")
        }
        return L("Сервер не принял изменение.", "Server o‘zgarishni qabul qilmadi.")
    }

    enum StartResult { case example, started, oldServer, failed }

    /// «Начать уроки сейчас»: Мишка сразу начинает следующее занятие дня. Отправляем один раз, без повторов.
    func startNow() async -> StartResult {
        guard registered, !demo else { return .example }
        do {
            try await api.startNow(bear: bearId)
            return .started
        } catch let e as APIError where e.oldServer {
            return .oldServer
        } catch {
            return .failed
        }
    }

    /// «Ещё одно занятие сегодня»: сервер добавляет занятие, Мишка сразу его начинает, план обновляется.
    func extraSession() async -> StartResult {
        guard registered, !demo else { return .example }
        do {
            try await api.extraSession(bear: bearId)
            try await api.startNow(bear: bearId)
            await refresh()
            return .started
        } catch let e as APIError where e.oldServer {
            return .oldServer
        } catch {
            return .failed
        }
    }

    enum EndResult { case example, sent, local, failed }

    /// «Закончить занятие». Отправляем сразу и один раз: запоздавшая команда оборвала бы уже другое занятие.
    func endSession() async -> EndResult {
        controlMessage = nil
        guard registered, !demo else { return .example }
        do {
            try await api.endSession(bear: bearId)
            return .sent
        } catch let e as APIError where e.oldServer {
            controlLocal = true
            return .local
        } catch {
            controlMessage = controlProblem(error)
            controlMessageSound = false
            return .failed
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
    static func fill(_ s: Store) {
        s.demo = true
        s.planMissing = false
        // В примере нет ни завтрашнего дня из следующей недели, ни сведений о подписке: их знает только сервер.
        s.nextDay = nil
        s.access = nil
        s.controlMessage = nil
        if s.chat.isEmpty {
            s.chat = [
                ChatLine(fromParent: false, text: hello.0, textUz: hello.1),
                ChatLine(fromParent: true, text: "Мишка не слышит ребёнка", textUz: "Ayiqcha bolani eshitmayapti"),
                ChatLine(fromParent: false, text: "Проверьте, что AiQcha на планшете разрешён микрофон: Настройки → AiQcha → Микрофон. Если включён, напишите модель планшета, посмотрим.",
                         textUz: "Planshetda AiQcha’ga mikrofon ruxsati berilganini tekshiring: Sozlamalar → AiQcha → Mikrofon. Yoqilgan bo‘lsa, planshet modelini yozing, ko‘rib chiqamiz."),
            ]
        }
        s.packs = [
            PackSummary(slug: "numbers", titleRu: "Цифры", titleUz: "Raqamlar", unitCount: 10, comingSoon: false,
                        descriptionRu: "Считаем от одного до десяти: с прыжками, яблоками, рыбками и сказками. Мишка не спешит — новая цифра приходит, когда прошлая уже своя.",
                        descriptionUz: "Birdan o‘ngacha sanaymiz: sakrab, olmalar, baliqchalar va ertaklar bilan. Ayiqcha shoshilmaydi — oldingi raqam o‘zlashtirilgach, yangisi keladi.",
                        ageMin: 2, ageMax: 5, color: "#F0B44C",
                        units: (1...10).map { PackUnit(position: $0, titleRu: "Цифра \($0)", titleUz: "\($0) raqami") }, sortOrder: 1),
            PackSummary(slug: "colors", titleRu: "Цвета", titleUz: "Ranglar", unitCount: 8, comingSoon: true,
                        descriptionRu: "Красный, жёлтый, синий и другие: ищем цвета вокруг и смешиваем краски вместе с Мишкой.",
                        descriptionUz: "Qizil, sariq, ko‘k va boshqalar: atrofdan ranglarni qidiramiz va Ayiqcha bilan bo‘yoqlarni aralashtiramiz.",
                        ageMin: 2, ageMax: 4, color: "#7FAEDB", isNew: true, sortOrder: 2),
            PackSummary(slug: "letters", titleRu: "Буквы", titleUz: "Harflar", unitCount: 0, comingSoon: true, ageMin: 3, ageMax: 6, color: "#62BE6B", sortOrder: 3),
            PackSummary(slug: "habits", titleRu: "Полезные привычки", titleUz: "Foydali odatlar", unitCount: 0, comingSoon: true, ageMin: 2, ageMax: 6, color: "#D9503F", sortOrder: 4),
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
