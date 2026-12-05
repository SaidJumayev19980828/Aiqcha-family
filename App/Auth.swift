import SwiftUI
import UIKit
import Security
import AuthenticationServices

// Вход родителя: почта с кодом и Apple. Сервер — Aiqcha-backend, раздел «Вход для родителей».

/// Какие способы входа включены на сервере.
struct AuthProviders: Codable, Equatable {
    var email: Bool
    var apple: Bool
    var google: Bool
    var telegram: Bool
}

extension AuthProviders {
    /// Способ, о котором сервер промолчал, считаем выключенным.
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        email = try c.decodeIfPresent(Bool.self, forKey: .email) ?? false
        apple = try c.decodeIfPresent(Bool.self, forKey: .apple) ?? false
        google = try c.decodeIfPresent(Bool.self, forKey: .google) ?? false
        telegram = try c.decodeIfPresent(Bool.self, forKey: .telegram) ?? false
    }
}

/// Ответ сервера на вход: ключ входа и семьи этого родителя.
struct Session: Codable {
    struct Child: Codable {
        let childId: String
        let bearId: String
        let nickname: String?
        let birthYear: Int?
        let lang: String?
    }
    struct Family: Codable {
        let familyId: String
        let children: [Child]
    }
    /// Есть только в ответе на сам вход; /auth/me его не повторяет.
    let token: String?
    let accountId: String
    let families: [Family]
}

enum AuthError: Error {
    /// Сервер не ответил.
    case offline
    /// У сервера ещё нет входа (старая версия).
    case oldServer
    case wrongCode
    /// Слишком много попыток ввести код.
    case tooMany
    /// Код просили меньше минуты назад.
    case tooSoon
    /// Способ входа на сервере не настроен.
    case notConfigured
    case badToken
    /// Ключ входа больше не действует.
    case expired
    case other
}

extension API {
    private func auth(_ method: String, _ path: String, _ json: [String: Any]? = nil) async throws -> (code: Int, data: Data) {
        let body: Data? = try json.map { try JSONSerialization.data(withJSONObject: $0) }
        do {
            return try await raw(method, "/auth" + path, body: body)
        } catch {
            throw AuthError.offline
        }
    }

    private func session(_ data: Data) throws -> Session {
        do { return try JSONDecoder().decode(Session.self, from: data) } catch { throw AuthError.other }
    }

    func providers() async throws -> AuthProviders {
        let answer = try await auth("GET", "/providers")
        if answer.code == 404 || answer.code == 405 { throw AuthError.oldServer }
        guard answer.code == 200, let found = try? JSONDecoder().decode(AuthProviders.self, from: answer.data) else { throw AuthError.other }
        return found
    }

    /// Попросить код на почту.
    func emailStart(email: String, lang: String) async throws {
        let answer = try await auth("POST", "/email/start", ["email": email, "lang": lang])
        switch answer.code {
        case 200..<300: return
        case 429: throw AuthError.tooSoon
        case 404, 405: throw AuthError.oldServer
        default: throw AuthError.other
        }
    }

    /// Войти по коду из письма. familyId — семья, которую этот телефон создал без входа: сервер привяжет её к родителю.
    func emailVerify(email: String, code: String, familyId: String?) async throws -> Session {
        var json: [String: Any] = ["email": email, "code": code]
        if let familyId, !familyId.isEmpty { json["familyId"] = familyId }
        let answer = try await auth("POST", "/email/verify", json)
        switch answer.code {
        case 200: return try session(answer.data)
        case 400: throw AuthError.wrongCode
        case 429: throw AuthError.tooMany
        case 404, 405: throw AuthError.oldServer
        default: throw AuthError.other
        }
    }

    func apple(identityToken: String, familyId: String?) async throws -> Session {
        var json: [String: Any] = ["identityToken": identityToken]
        if let familyId, !familyId.isEmpty { json["familyId"] = familyId }
        let answer = try await auth("POST", "/apple", json)
        switch answer.code {
        case 200: return try session(answer.data)
        case 401: throw AuthError.badToken
        case 503:
            // 503 бывает двух видов: способ не настроен или сервер не достал ключи Apple — второе временно.
            struct Problem: Decodable { let error: String? }
            let reason = (try? JSONDecoder().decode(Problem.self, from: answer.data))?.error
            throw reason == "keys_unavailable" ? AuthError.other : AuthError.notConfigured
        case 404, 405: throw AuthError.oldServer
        default: throw AuthError.other
        }
    }

    /// Кто вошёл и какие у него семьи. expired — ключ входа больше не действует.
    func me() async throws -> Session {
        let answer = try await auth("GET", "/me")
        switch answer.code {
        case 200: return try session(answer.data)
        case 401: throw AuthError.expired
        case 404, 405: throw AuthError.oldServer
        default: throw AuthError.other
        }
    }

    /// Семью, созданную уже после входа, сервер записывает за вошедшим родителем.
    func claimFamily(_ familyId: String) async throws {
        let answer = try await auth("POST", "/families", ["familyId": familyId])
        switch answer.code {
        case 200..<300: return
        case 401: throw AuthError.expired
        case 404, 405: throw AuthError.oldServer
        default: throw AuthError.other
        }
    }

    func logout() async {
        _ = try? await auth("POST", "/logout")
    }
}

/// Ключ входа лежит в связке ключей телефона, а не в настройках приложения.
enum Keychain {
    private static let service = "com.aiqcha.parents.session"

    private static func query(_ name: String) -> [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: name]
    }

    static func read(_ name: String) -> String? {
        var q = query(name)
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var found: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &found) == errSecSuccess, let data = found as? Data else { return nil }
        return String(data: data, encoding: .utf8)
    }

    /// false — связка ключей не приняла запись: вход проживёт только до закрытия приложения.
    @discardableResult
    static func save(_ value: String, as name: String) -> Bool {
        SecItemDelete(query(name) as CFDictionary)
        var q = query(name)
        q[kSecValueData as String] = Data(value.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlock
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    static func delete(_ name: String) {
        SecItemDelete(query(name) as CFDictionary)
    }
}

/// Вход через Apple: системное окно, из которого нужен только identityToken — его проверяет сервер.
@MainActor
final class AppleSignIn: NSObject, ASAuthorizationControllerDelegate, ASAuthorizationControllerPresentationContextProviding {
    enum Failure: Error { case cancelled, failed }

    private var waiting: CheckedContinuation<String, Error>?
    private var controller: ASAuthorizationController?

    func identityToken() async throws -> String {
        try await withCheckedThrowingContinuation { (continuation: CheckedContinuation<String, Error>) in
            waiting = continuation
            let request = ASAuthorizationAppleIDProvider().createRequest()
            request.requestedScopes = [.email]
            let made = ASAuthorizationController(authorizationRequests: [request])
            made.delegate = self
            made.presentationContextProvider = self
            controller = made
            made.performRequests()
        }
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithAuthorization authorization: ASAuthorization) {
        if let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
           let data = credential.identityToken, let token = String(data: data, encoding: .utf8) {
            finish(.success(token))
        } else {
            finish(.failure(Failure.failed))
        }
    }

    func authorizationController(controller: ASAuthorizationController, didCompleteWithError error: Error) {
        let code = (error as NSError).code
        finish(.failure(code == ASAuthorizationError.Code.canceled.rawValue ? Failure.cancelled : Failure.failed))
    }

    func presentationAnchor(for controller: ASAuthorizationController) -> ASPresentationAnchor {
        let scenes: [UIWindowScene] = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
        let windows: [UIWindow] = scenes.flatMap { $0.windows }
        return windows.first { $0.isKeyWindow } ?? windows.first ?? ASPresentationAnchor()
    }

    private func finish(_ result: Result<String, Error>) {
        waiting?.resume(with: result)
        waiting = nil
        controller = nil
    }
}
