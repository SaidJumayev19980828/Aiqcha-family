import Foundation

// Ответы сервера Aiqcha-backend (модуль plan). Перечисления приходят строками — так приложение
// не ломается, если на сервере появится новое значение.

struct FamilyCreated: Codable { let familyId: String; let childId: String; let bearId: String }

struct PackSummary: Codable, Identifiable {
    let slug: String, titleRu: String, titleUz: String
    let unitCount: Int, comingSoon: Bool
    // Каталог пакетов. Сервер старой версии этого не присылает — всё необязательно.
    var descriptionRu: String? = nil, descriptionUz: String? = nil
    var ageMin: Int? = nil, ageMax: Int? = nil
    /// Обложка: путь на сервере («/media/…») или полный адрес.
    var cover: String? = nil
    /// Цвет карточки, «#RRGGBB».
    var color: String? = nil
    var units: [PackUnit]? = nil
    var isNew: Bool? = nil
    var sortOrder: Int? = nil
    var id: String { slug }
}

/// Тема пакета, по порядку.
struct PackUnit: Codable, Identifiable {
    let position: Int
    let titleRu: String, titleUz: String
    var id: Int { position }
}

struct PlanSettings: Codable {
    var packSlug: String
    var nextPackSlug: String?
    /// Длина одного занятия: 15, 30 или 45 минут.
    var sessionMinutes: Int
    var sessionsPerDay: Int
    var days: [Int]
    var startTimes: [String]?

    /// Всего минут за день — все занятия вместе.
    var dailyMinutes: Int { sessionMinutes * sessionsPerDay }
}

extension PlanSettings {
    enum CodingKeys: String, CodingKey { case packSlug, nextPackSlug, sessionMinutes, dailyMinutes, sessionsPerDay, days, startTimes }

    /// Пакет может не прийти (план без пакета): тогда пустая строка — «пакет ещё не выбран».
    /// Старый сервер присылает только dailyMinutes (минуты на весь день) — тогда длина занятия считается как раньше.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        packSlug = try c.decodeIfPresent(String.self, forKey: .packSlug) ?? ""
        nextPackSlug = try c.decodeIfPresent(String.self, forKey: .nextPackSlug)
        sessionsPerDay = try c.decode(Int.self, forKey: .sessionsPerDay)
        if let minutes = try c.decodeIfPresent(Int.self, forKey: .sessionMinutes) {
            sessionMinutes = minutes
        } else {
            let daily = try c.decode(Int.self, forKey: .dailyMinutes)
            let split = max(15, daily / max(1, sessionsPerDay))
            sessionMinutes = min(45, Int((Double(split) / 15).rounded()) * 15)
        }
        days = try c.decode([Int].self, forKey: .days)
        startTimes = try c.decodeIfPresent([String].self, forKey: .startTimes)
    }

    /// Шлём sessionMinutes; dailyMinutes — для сервера, который ещё не знает sessionMinutes (новый его не читает).
    func encode(to encoder: Encoder) throws {
        var c = encoder.container(keyedBy: CodingKeys.self)
        try c.encode(packSlug, forKey: .packSlug)
        try c.encodeIfPresent(nextPackSlug, forKey: .nextPackSlug)
        try c.encode(sessionMinutes, forKey: .sessionMinutes)
        try c.encode(dailyMinutes, forKey: .dailyMinutes)
        try c.encode(sessionsPerDay, forKey: .sessionsPerDay)
        try c.encode(days, forKey: .days)
        try c.encodeIfPresent(startTimes, forKey: .startTimes)
    }
}

struct UnitRef: Codable { let position: Int; let titleRu: String; let titleUz: String }

struct BlockView: Codable, Identifiable {
    let id: String
    let position: Int
    let kind: String
    var status: String
    let editedByParent: Bool
    let returning: Bool
    let unit: UnitRef?
    /// Названия может не быть, если задание на сервере не нашлось: тогда показываем вид блока.
    var titleRu: String?
    var titleUz: String?
    let alternatives: Int
}

struct SessionView: Codable, Identifiable {
    let id: String
    let date: String
    let slot: Int
    let startTime: String?
    let plannedMinutes: Int
    var status: String
    let unit: UnitRef?
    var blocks: [BlockView]
}

struct WeekView: Codable {
    struct Day: Codable, Identifiable {
        let date: String
        let weekday: Int
        let studyDay: Bool
        var sessions: [SessionView]
        var id: String { date }
    }
    let from: String
    let to: String
    var days: [Day]
}

struct PlanReport: Codable {
    struct Unit: Codable, Identifiable {
        let position: Int
        let titleRu: String, titleUz: String
        let state: String
        let correctStreak: Int
        let inPlan: Bool
        var id: Int { position }
    }
    struct Week: Codable { let total: Int; let done: Int; let planned: Int; let missed: Int }
    struct Returning: Codable, Identifiable {
        let kind: String
        let titleRu: String?, titleUz: String?
        let outcome: String
        let skippedOn: String?
        let returnsOn: String?
        var id: String { kind + (titleRu ?? "") + (skippedOn ?? "") }
    }
    let packSlug: String?
    let units: [Unit]
    let week: Week
    let returning: [Returning]
}

/// Устройство ребёнка, на котором живёт Мишка.
struct BearDevice: Codable {
    let platform: String
    let deviceKind: String?
    let online: Bool
}

/// Что родитель велел Мишке. Хранит сервер, устройство ребёнка забирает это оттуда.
struct BearControl: Codable, Equatable {
    var paused: Bool
    /// «ЧЧ:мм» или nil — время сна не задано.
    var sleepAt: String?
    /// 0…100
    var volume: Int
    var music: Bool
}

/// Одно изменение управления, которое родитель сделал на экране.
enum ControlChange {
    case paused(Bool), volume(Int), music(Bool)
    /// «ЧЧ:мм» или nil — убрать время сна.
    case sleep(String?)
}

extension BearControl {
    /// То же управление с одним изменением.
    func with(_ change: ControlChange) -> BearControl {
        var c = self
        switch change {
        case .paused(let on): c.paused = on
        case .volume(let level): c.volume = level
        case .music(let on): c.music = on
        case .sleep(let time): c.sleepAt = time
        }
        return c
    }
}

/// Как сейчас работает Мишка: DEMO — бесплатные комнаты на устройстве ребёнка,
/// PLAN — занятия по плану (подписка), until — последний день подписки («ГГГГ-ММ-ДД»), nil — без срока.
struct BearAccess: Codable, Equatable {
    let access: String
    let until: String?
    var byPlan: Bool { access == "PLAN" }
    var free: Bool { access == "DEMO" }
}

enum APIError: Error { case offline, notFound, server(Int) }

extension APIError {
    /// Сервер старой версии: такого адреса у него ещё нет.
    var oldServer: Bool {
        switch self {
        case .notFound, .server(405), .server(501): return true
        default: return false
        }
    }
}

/// Клиент сервера. Ключ приложения первого этапа — тот же, что стоит на сервере по умолчанию для локальной проверки.
struct API {
    var base: String
    var key = "dev-app-key"
    /// Вход родителя: если он есть, уходит с каждым запросом.
    var token: String? = nil

    /// Запрос как есть: код ответа и тело. Бросает только offline — когда сервер не ответил вовсе.
    func raw(_ method: String, _ path: String, body: Data? = nil) async throws -> (code: Int, data: Data) {
        guard let url = URL(string: base.trimmingCharacters(in: .whitespaces) + "/api/v1" + path) else { throw APIError.offline }
        var r = URLRequest(url: url, timeoutInterval: 6)
        r.httpMethod = method
        r.setValue(key, forHTTPHeaderField: "X-Aiqcha-Key")
        if let token, !token.isEmpty { r.setValue("Bearer " + token, forHTTPHeaderField: "Authorization") }
        if let body { r.httpBody = body; r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: r) } catch { throw APIError.offline }
        return ((response as? HTTPURLResponse)?.statusCode ?? 0, data)
    }

    private func request(_ method: String, _ path: String, body: Data? = nil) async throws -> Data {
        let answer = try await raw(method, path, body: body)
        if answer.code == 404 { throw APIError.notFound }
        guard (200..<300).contains(answer.code) else { throw APIError.server(answer.code) }
        return answer.data
    }

    private func get<T: Decodable>(_ path: String) async throws -> T {
        try JSONDecoder().decode(T.self, from: try await request("GET", path))
    }

    func createFamily(nickname: String, birthYear: Int?, lang: String) async throws -> FamilyCreated {
        var child: [String: Any] = ["nickname": nickname, "lang": lang]
        if let birthYear { child["birthYear"] = birthYear }
        let body = try JSONSerialization.data(withJSONObject: ["locale": lang, "child": child])
        return try JSONDecoder().decode(FamilyCreated.self, from: try await request("POST", "/families", body: body))
    }

    /// Язык ребёнка — на нём говорит Мишка; устройство ребёнка берёт его с сервера.
    func updateChild(family: String, child: String, lang: String) async throws {
        let body = try JSONSerialization.data(withJSONObject: ["lang": lang])
        _ = try await request("PATCH", "/families/\(family)/children/\(child)", body: body)
    }

    func packs() async throws -> [PackSummary] { try await get("/plan/packs") }
    func settings(bear: String) async throws -> PlanSettings { try await get("/bears/\(bear)/plan") }
    /// Семь дней плана; без from — с понедельника этой недели, from — «ГГГГ-ММ-ДД».
    func week(bear: String, from: String? = nil) async throws -> WeekView {
        try await get("/bears/\(bear)/plan/week" + (from.map { "?from=" + $0 } ?? ""))
    }
    func report(bear: String) async throws -> PlanReport { try await get("/bears/\(bear)/plan/report") }

    func save(_ s: PlanSettings, bear: String) async throws -> PlanSettings {
        let data = try await request("PUT", "/bears/\(bear)/plan", body: try JSONEncoder().encode(s))
        return try JSONDecoder().decode(PlanSettings.self, from: data)
    }

    /// Родитель ввёл 6 цифр с экрана Мишки. Неверный или устаревший код — notFound.
    func pair(bear: String, code: String) async throws -> BearDevice {
        let body = try JSONSerialization.data(withJSONObject: ["code": code])
        return try JSONDecoder().decode(BearDevice.self, from: try await request("POST", "/bears/\(bear)/pairing", body: body))
    }

    /// Устройство Мишки; nil — Мишка ни к чему не привязан.
    func device(bear: String) async throws -> BearDevice? {
        let data = try await request("GET", "/bears/\(bear)/device")
        return data.isEmpty ? nil : try JSONDecoder().decode(BearDevice.self, from: data)
    }

    func unpair(bear: String) async throws {
        _ = try await request("DELETE", "/bears/\(bear)/device")
    }

    // MARK: Управление Мишкой и доступ

    func control(bear: String) async throws -> BearControl { try await get("/bears/\(bear)/control") }

    /// Как сказать серверу про время сна: «ЧЧ:мм», а «времени сна больше нет» — пустой строкой.
    /// Если договорённость с сервером изменится, поправить нужно только эту строку.
    private static func sleepField(_ time: String?) -> Any { time ?? "" }

    /// Сервер меняет только то поле, которое прислали; остальное не трогает. В ответ — всё управление целиком.
    func save(_ change: ControlChange, bear: String) async throws -> BearControl {
        let body: [String: Any]
        switch change {
        case .paused(let on): body = ["paused": on]
        case .volume(let level): body = ["volume": level]
        case .music(let on): body = ["music": on]
        case .sleep(let time): body = ["sleepAt": API.sleepField(time)]
        }
        let data = try await request("PUT", "/bears/\(bear)/control", body: try JSONSerialization.data(withJSONObject: body))
        return try JSONDecoder().decode(BearControl.self, from: data)
    }

    /// «Закончить занятие»: Мишка прощается с ребёнком.
    func endSession(bear: String) async throws {
        _ = try await request("POST", "/bears/\(bear)/control/end-session")
    }

    /// «Начать уроки сейчас»: Мишка сразу начинает следующее занятие дня.
    func startNow(bear: String) async throws {
        _ = try await request("POST", "/bears/\(bear)/control/start-now")
    }

    /// «Ещё одно занятие сегодня»: сервер добавляет занятие сверх плана дня.
    func extraSession(bear: String) async throws {
        _ = try await request("POST", "/bears/\(bear)/plan/extra-session")
    }

    /// Демо или занятия по плану.
    func access(bear: String) async throws -> BearAccess { try await get("/bears/\(bear)/access") }

    /// action: swap | remove | restore
    func block(_ id: String, _ action: String) async throws -> BlockView {
        try JSONDecoder().decode(BlockView.self, from: try await request("POST", "/plan/blocks/\(id)/\(action)"))
    }
}
