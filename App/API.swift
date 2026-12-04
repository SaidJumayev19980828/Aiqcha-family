import Foundation

// Ответы сервера Aiqcha-backend (модуль plan). Перечисления приходят строками — так приложение
// не ломается, если на сервере появится новое значение.

struct FamilyCreated: Codable { let familyId: String; let childId: String; let bearId: String }

struct PackSummary: Codable, Identifiable {
    let slug: String, titleRu: String, titleUz: String
    let unitCount: Int, comingSoon: Bool
    var id: String { slug }
}

struct PlanSettings: Codable {
    var packSlug: String
    var nextPackSlug: String?
    var dailyMinutes: Int
    var sessionsPerDay: Int
    var days: [Int]
    var startTimes: [String]?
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

/// Как сейчас работает Мишка: DEMO — бесплатные комнаты на устройстве ребёнка,
/// PLAN — занятия по плану (подписка), until — до какого дня («ГГГГ-ММ-ДД»).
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

    private func request(_ method: String, _ path: String, body: Data? = nil) async throws -> Data {
        guard let url = URL(string: base.trimmingCharacters(in: .whitespaces) + "/api/v1" + path) else { throw APIError.offline }
        var r = URLRequest(url: url, timeoutInterval: 6)
        r.httpMethod = method
        r.setValue(key, forHTTPHeaderField: "X-Aiqcha-Key")
        if let body { r.httpBody = body; r.setValue("application/json", forHTTPHeaderField: "Content-Type") }
        let data: Data, response: URLResponse
        do { (data, response) = try await URLSession.shared.data(for: r) } catch { throw APIError.offline }
        let code = (response as? HTTPURLResponse)?.statusCode ?? 0
        if code == 404 { throw APIError.notFound }
        guard (200..<300).contains(code) else { throw APIError.server(code) }
        return data
    }

    private func get<T: Decodable>(_ path: String) async throws -> T {
        try JSONDecoder().decode(T.self, from: try await request("GET", path))
    }

    func createFamily(nickname: String, birthYear: Int?, lang: String) async throws -> FamilyCreated {
        var child: [String: Any] = ["nickname": nickname]
        if let birthYear { child["birthYear"] = birthYear }
        let body = try JSONSerialization.data(withJSONObject: ["locale": lang, "child": child])
        return try JSONDecoder().decode(FamilyCreated.self, from: try await request("POST", "/families", body: body))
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

    /// Как сказать серверу «времени сна больше нет». Договорённость с сервером ещё уточняется —
    /// если она изменится, поправить нужно только эту строку.
    private static var sleepCleared: Any { "" }

    /// Пауза, громкость и музыка уходят всегда, все вместе: так запрос годится и серверу, который меняет
    /// только присланное, и серверу, который ждёт все поля. Время сна — значение, знак «убрать»
    /// или ничего, если его не было и нет.
    func save(_ c: BearControl, clearSleep: Bool, bear: String) async throws -> BearControl {
        var body: [String: Any] = ["paused": c.paused, "volume": c.volume, "music": c.music]
        if let sleepAt = c.sleepAt {
            body["sleepAt"] = sleepAt
        } else if clearSleep {
            body["sleepAt"] = API.sleepCleared
        }
        let data = try await request("PUT", "/bears/\(bear)/control", body: try JSONSerialization.data(withJSONObject: body))
        return try JSONDecoder().decode(BearControl.self, from: data)
    }

    /// «Закончить занятие»: Мишка прощается с ребёнком.
    func endSession(bear: String) async throws {
        _ = try await request("POST", "/bears/\(bear)/control/end-session")
    }

    /// Демо или занятия по плану.
    func access(bear: String) async throws -> BearAccess { try await get("/bears/\(bear)/access") }

    /// action: swap | remove | restore
    func block(_ id: String, _ action: String) async throws -> BlockView {
        try JSONDecoder().decode(BlockView.self, from: try await request("POST", "/plan/blocks/\(id)/\(action)"))
    }
}
