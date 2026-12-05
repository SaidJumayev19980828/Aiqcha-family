import SwiftUI
import UIKit
import Security
import CommonCrypto
import LocalAuthentication

// PIN приложения: четыре цифры, которые родитель задаёт после входа. Если приложение не открывали 15 минут и дольше,
// перед любым экраном спрашиваем PIN (или Face ID / Touch ID). PIN живёт только в этом телефоне:
// в связке ключей лежит соль и хеш (PBKDF2), самих цифр нет нигде, на сервер ничего не уходит.
// Это не семейный PIN и не PIN на сервере — с ними этот код никак не связан.

/// Хранилище PIN: отдельная запись в связке ключей, не та, где ключ входа.
enum PinVault {
    private static let service = "com.aiqcha.parents.applock"
    private static let account = "pin"
    private static let rounds: UInt32 = 120_000

    private static var query: [String: Any] {
        [kSecClass as String: kSecClassGenericPassword, kSecAttrService as String: service, kSecAttrAccount as String: account]
    }

    /// Задан ли PIN. Если связка ключей ещё закрыта (телефон не разблокирован после включения), считаем, что задан.
    static var exists: Bool {
        var q = query
        q[kSecReturnAttributes as String] = true
        let status = SecItemCopyMatching(q as CFDictionary, nil)
        return status == errSecSuccess || status == errSecInteractionNotAllowed
    }

    /// Сохранить новый PIN: «1:раунды:соль:хеш». false — связка ключей не приняла запись.
    static func save(_ pin: String) -> Bool {
        var salt = [UInt8](repeating: 0, count: 16)
        guard SecRandomCopyBytes(kSecRandomDefault, salt.count, &salt) == errSecSuccess,
              let hash = derive(pin, salt: salt, rounds: rounds) else { return false }
        let record = "1:\(rounds):\(Data(salt).base64EncodedString()):\(Data(hash).base64EncodedString())"
        SecItemDelete(query as CFDictionary)
        var q = query
        q[kSecValueData as String] = Data(record.utf8)
        q[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        return SecItemAdd(q as CFDictionary, nil) == errSecSuccess
    }

    static func matches(_ pin: String) -> Bool {
        var q = query
        q[kSecReturnData as String] = true
        q[kSecMatchLimit as String] = kSecMatchLimitOne
        var found: CFTypeRef?
        guard SecItemCopyMatching(q as CFDictionary, &found) == errSecSuccess, let data = found as? Data,
              let record = String(data: data, encoding: .utf8) else { return false }
        let parts = record.split(separator: ":").map(String.init)
        guard parts.count == 4, parts[0] == "1", let n = UInt32(parts[1]),
              let salt = Data(base64Encoded: parts[2]), let stored = Data(base64Encoded: parts[3]),
              let hash = derive(pin, salt: [UInt8](salt), rounds: n), hash.count == stored.count else { return false }
        // Сравнение без раннего выхода.
        var diff: UInt8 = 0
        for (a, b) in zip(hash, stored) { diff |= a ^ b }
        return diff == 0
    }

    static func clear() {
        SecItemDelete(query as CFDictionary)
    }

    private static func derive(_ pin: String, salt: [UInt8], rounds: UInt32) -> [UInt8]? {
        var key = [UInt8](repeating: 0, count: 32)
        // Строка Swift сама передаётся как указатель на байты UTF-8.
        let status = CCKeyDerivationPBKDF(CCPBKDFAlgorithm(kCCPBKDF2), pin, pin.utf8.count, salt, salt.count,
                                          CCPseudoRandomAlgorithm(kCCPRFHmacAlgSHA256), rounds, &key, key.count)
        return status == Int32(kCCSuccess) ? key : nil
    }
}

/// Face ID или Touch ID, если они есть и настроены на телефоне.
enum Biometry {
    case faceID, touchID

    static var available: Biometry? {
        let context = LAContext()
        var error: NSError?
        guard context.canEvaluatePolicy(.deviceOwnerAuthenticationWithBiometrics, error: &error) else { return nil }
        switch context.biometryType {
        case .faceID: return .faceID
        case .touchID: return .touchID
        default: return nil
        }
    }

    var icon: String { self == .faceID ? "faceid" : "touchid" }
    var title: String { self == .faceID ? L("Войти по Face ID", "Face ID orqali kirish") : L("Войти по Touch ID", "Touch ID orqali kirish") }

    /// Системное окно Face ID / Touch ID. Кнопку «Ввести пароль» убираем: запасной путь — наш PIN.
    static func ask() async -> Bool {
        let context = LAContext()
        context.localizedFallbackTitle = ""
        do {
            return try await context.evaluatePolicy(.deviceOwnerAuthenticationWithBiometrics,
                                                    localizedReason: L("Открыть AiQcha Family", "AiQcha Family’ni ochish"))
        } catch {
            return false
        }
    }
}

// MARK: Состояние замка

/// Через сколько секунд вне приложения спрашиваем PIN.
private let pinLockAfter: TimeInterval = 15 * 60
/// Сколько неверных попыток подряд — и пауза.
private let pinTries = 5
private let pinPause: TimeInterval = 30

extension Store {
    private static var defaults: UserDefaults { .standard }

    /// При запуске: PIN задан, родитель вошёл, а приложение закрыли 15 минут назад и раньше
    /// (или неизвестно когда — например, оно упало) — сразу замок, до первого кадра.
    nonisolated static func lockedAtLaunch() -> Bool {
        if ProcessInfo.processInfo.arguments.contains("-screen") { return false }
        let d = UserDefaults.standard
        guard d.bool(forKey: "signedIn"), PinVault.exists else { return false }
        guard let left = d.object(forKey: "pinLeftAt") as? Date else { return true }
        return expired(since: left)
    }

    /// Прошло 15 минут и больше. Часы перевели назад — тоже спрашиваем.
    nonisolated static func expired(since left: Date) -> Bool {
        let passed = Date.now.timeIntervalSince(left)
        return passed >= pinLockAfter || passed < 0
    }

    /// Приложение ушло в фон или вернулось.
    func sceneChanged(_ phase: ScenePhase) {
        switch phase {
        case .background:
            if Self.defaults.object(forKey: "pinLeftAt") == nil { Self.defaults.set(Date.now, forKey: "pinLeftAt") }
        case .active:
            if let left = Self.defaults.object(forKey: "pinLeftAt") as? Date, signedIn, hasPin, Self.expired(since: left) {
                locked = true
            }
            Self.defaults.removeObject(forKey: "pinLeftAt")
        default:
            break
        }
    }

    enum PinCheck: Equatable {
        case ok
        case wrong(left: Int)
        /// Слишком много неверных попыток: ждать до этого времени.
        case paused(until: Date)
    }

    /// До какого времени ввод PIN на паузе; nil — паузы нет.
    var pinPausedUntil: Date? {
        let until = Self.defaults.double(forKey: "pinPauseUntil")
        guard until > 0 else { return nil }
        var date = Date(timeIntervalSince1970: until)
        // Часы на телефоне перевели назад: пауза всё равно не дольше 30 секунд от сейчас.
        if date.timeIntervalSinceNow > pinPause {
            date = Date.now.addingTimeInterval(pinPause)
            Self.defaults.set(date.timeIntervalSince1970, forKey: "pinPauseUntil")
        }
        return date > .now ? date : nil
    }

    /// Проверить PIN. Пятая неверная попытка подряд — пауза 30 секунд, потом снова пять попыток.
    func checkPin(_ pin: String) -> PinCheck {
        if let until = pinPausedUntil { return .paused(until: until) }
        if PinVault.matches(pin) {
            resetPinTries()
            return .ok
        }
        let fails = Self.defaults.integer(forKey: "pinFails") + 1
        if fails >= pinTries {
            let until = Date.now.addingTimeInterval(pinPause)
            Self.defaults.set(0, forKey: "pinFails")
            Self.defaults.set(until.timeIntervalSince1970, forKey: "pinPauseUntil")
            return .paused(until: until)
        }
        Self.defaults.set(fails, forKey: "pinFails")
        return .wrong(left: pinTries - fails)
    }

    /// Новый PIN (первый или вместо старого). false — не получилось сохранить.
    func setPin(_ pin: String) -> Bool {
        guard PinVault.save(pin) else { return false }
        resetPinTries()
        hasPin = true
        return true
    }

    /// Верный PIN или Face ID.
    func unlock() {
        resetPinTries()
        Self.defaults.removeObject(forKey: "pinLeftAt")
        locked = false
    }

    /// Выход или вход заново: PIN, попытки и время ухода стираются.
    func clearPin() {
        PinVault.clear()
        resetPinTries()
        Self.defaults.removeObject(forKey: "pinLeftAt")
        hasPin = false
        locked = false
    }

    private func resetPinTries() {
        Self.defaults.removeObject(forKey: "pinFails")
        Self.defaults.removeObject(forKey: "pinPauseUntil")
    }
}

// MARK: Окно поверх всего

/// Замок и шторка для переключателя приложений живут в отдельном окне над приложением:
/// так они закрывают и открытые окна-вопросы (alert), а не только экраны.
@MainActor
final class LockWindow {
    static let shared = LockWindow()
    private var window: UIWindow?

    /// true — окно показано (или прятать нечего); false — окна сделать не удалось, замок рисует сам экран.
    @discardableResult
    func update(store: Store, cover: Bool) -> Bool {
        let needed = store.locked || cover
        if !needed {
            window?.isHidden = true
            return true
        }
        if window == nil {
            let scenes = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
            guard let scene = scenes.first(where: { $0.activationState == .foregroundActive }) ?? scenes.first else { return false }
            let made = UIWindow(windowScene: scene)
            made.windowLevel = .alert + 1
            let host = UIHostingController(rootView: AnyView(LockLayer().environmentObject(store)))
            host.view.backgroundColor = UIColor(Ink.paper)
            made.rootViewController = host
            window = made
        }
        window?.isHidden = false
        return true
    }
}

/// Что видно поверх приложения: замок или шторка с Мишкой.
struct LockLayer: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Group {
            if store.locked { PinLockScreen() } else { PrivacyCover() }
        }
        .tint(Ink.ink)
        .preferredColorScheme(store.colorScheme)
    }
}

/// Шторка: в переключателе приложений вместо данных ребёнка — только Мишка.
struct PrivacyCover: View {
    var body: some View {
        ZStack {
            Ink.paper.ignoresSafeArea()
            BearAvatar(size: 96)
        }
        .accessibilityHidden(true)
    }
}

// MARK: Экраны

/// Замок: вход по PIN после 15 минут вне приложения.
struct PinLockScreen: View {
    @EnvironmentObject var store: Store
    /// Для картинки в сборке: кнопка Face ID видна и без Face ID в симуляторе.
    var previewBiometry: Biometry? = nil
    @State private var code = ""
    @State private var shakes = 0
    @State private var problem: String?
    @State private var forgetAsked = false
    @State private var biometry: Biometry?

    var body: some View {
        let _ = store.lang
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let wait = store.pinPausedUntil.map { max(1, Int(ceil($0.timeIntervalSince(context.date)))) }
            PinLayout(
                title: L("Введите PIN-код", "PIN-kodni kiriting"),
                subtitle: L("Вы не заходили больше 15 минут.", "Siz 15 daqiqadan ko‘proq kirmadingiz."),
                problem: wait.map { L("Слишком много попыток. Подождите \($0) с.", "Urinishlar juda ko‘p. \($0) soniya kuting.") } ?? problem,
                code: $code, shakes: shakes, disabled: wait != nil,
                biometry: biometry, onBiometry: { Task { await askBiometry() } },
                onFull: check
            ) {
                Button(L("Забыли PIN?", "PIN-kodni unutdingizmi?")) { forgetAsked = true }
                    .font(.golos(16, .semibold)).foregroundStyle(Ink.blue)
                    .frame(minHeight: 44)
            }
        }
        .onAppear { biometry = previewBiometry ?? Biometry.available }
        .alert(L("Выйти из аккаунта?", "Hisobdan chiqasizmi?"), isPresented: $forgetAsked) {
            Button(L("Выйти", "Chiqish"), role: .destructive) { store.forgotPin() }
            Button(L("Отмена", "Bekor qilish"), role: .cancel) {}
        } message: {
            Text(L("Войдите снова по почте и придумайте новый PIN-код.", "Pochta orqali qayta kiring va yangi PIN-kod o‘ylab toping."))
        }
    }

    private func check(_ pin: String) {
        switch store.checkPin(pin) {
        case .ok:
            problem = nil
            store.unlock()
        case .wrong(let left):
            problem = L("Неверный PIN-код. Осталось попыток: \(left).", "PIN-kod noto‘g‘ri. Qolgan urinishlar: \(left).")
            fail()
        case .paused:
            problem = nil
            fail()
        }
    }

    private func fail() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        withAnimation(.linear(duration: 0.4)) { shakes += 1 }
        code = ""
    }

    private func askBiometry() async {
        if previewBiometry != nil { return }
        if await Biometry.ask() { store.unlock() }
    }
}

/// Придумать PIN (после входа) или сменить его (из настроек: сначала текущий).
struct PinSetupScreen: View {
    enum Step { case current, first, repeatPin }
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var change = false
    @State private var step: Step
    @State private var code = ""
    @State private var first = ""
    @State private var shakes = 0
    @State private var problem: String?

    init(change: Bool = false) {
        self.change = change
        _step = State(initialValue: change ? .current : .first)
    }

    var body: some View {
        let _ = store.lang
        TimelineView(.periodic(from: .now, by: 1)) { context in
            let wait = step == .current ? store.pinPausedUntil.map { max(1, Int(ceil($0.timeIntervalSince(context.date)))) } : nil
            PinLayout(
                back: change, title: title, subtitle: subtitle,
                problem: wait.map { L("Слишком много попыток. Подождите \($0) с.", "Urinishlar juda ko‘p. \($0) soniya kuting.") } ?? problem,
                code: $code, shakes: shakes, disabled: wait != nil,
                onFull: entered
            ) {
                if step == .repeatPin {
                    Button(L("Ввести заново", "Qaytadan kiritish")) { restart(nil) }
                        .font(.golos(16, .semibold)).foregroundStyle(Ink.blue)
                        .frame(minHeight: 44)
                }
            }
        }
        .toolbar(.hidden, for: .navigationBar)
    }

    private var title: String {
        switch step {
        case .current: L("Текущий PIN-код", "Joriy PIN-kod")
        case .first: change ? L("Новый PIN-код", "Yangi PIN-kod") : L("Придумайте PIN-код", "PIN-kod o‘ylab toping")
        case .repeatPin: L("Повторите PIN-код", "PIN-kodni takrorlang")
        }
    }

    private var subtitle: String {
        switch step {
        case .current: L("Введите PIN-код, который вы задали раньше.", "Avval o‘rnatgan PIN-kodingizni kiriting.")
        case .first: L("4 цифры. Спросим их, если вы не заходили в приложение 15 минут и больше.", "4 ta raqam. Ilovaga 15 daqiqa va undan ko‘proq kirmasangiz, uni so‘raymiz.")
        case .repeatPin: L("Введите те же 4 цифры ещё раз.", "Xuddi shu 4 ta raqamni yana kiriting.")
        }
    }

    private func entered(_ pin: String) {
        switch step {
        case .current:
            switch store.checkPin(pin) {
            case .ok:
                problem = nil; code = ""; step = .first
            case .wrong(let left):
                problem = L("Неверный PIN-код. Осталось попыток: \(left).", "PIN-kod noto‘g‘ri. Qolgan urinishlar: \(left).")
                fail()
            case .paused:
                problem = nil; fail()
            }
        case .first:
            first = pin; code = ""; problem = nil; step = .repeatPin
        case .repeatPin:
            guard pin == first else {
                restart(L("PIN-коды не совпали. Придумайте ещё раз.", "PIN-kodlar mos kelmadi. Qaytadan o‘ylab toping."))
                fail()
                return
            }
            if store.setPin(pin) {
                first = ""; code = ""
                if change { dismiss() }
            } else {
                restart(L("Не получилось сохранить PIN-код. Попробуйте ещё раз.", "PIN-kodni saqlab bo‘lmadi. Qayta urinib ko‘ring."))
            }
        }
    }

    private func restart(_ message: String?) {
        first = ""; code = ""; problem = message; step = .first
    }

    private func fail() {
        UINotificationFeedbackGenerator().notificationOccurred(.error)
        withAnimation(.linear(duration: 0.4)) { shakes += 1 }
        code = ""
    }
}

/// Общий вид экранов с PIN: Мишка, заголовок, четыре точки, большие цифры.
struct PinLayout<Footer: View>: View {
    var back = false
    let title: String
    let subtitle: String
    let problem: String?
    @Binding var code: String
    let shakes: Int
    var disabled = false
    var biometry: Biometry? = nil
    var onBiometry: () -> Void = {}
    let onFull: (String) -> Void
    @ViewBuilder var footer: Footer

    var body: some View {
        VStack(spacing: 0) {
            if back {
                BackLink().frame(maxWidth: .infinity, alignment: .leading).padding(.horizontal, 24)
            }
            Spacer(minLength: 12)
            BearAvatar(size: 64)
            Text(title).font(.golos(26, .heavy)).foregroundStyle(Ink.ink).multilineTextAlignment(.center)
                .padding(.top, 16)
            Text(subtitle).font(.golos(15)).foregroundStyle(Ink.muted).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).padding(.top, 6).padding(.horizontal, 32)
            PinDots(filled: code.count)
                .modifier(Shake(animatableData: CGFloat(shakes)))
                .padding(.top, 28)
            Text(problem ?? " ").font(.golos(14, .medium)).foregroundStyle(Ink.red).multilineTextAlignment(.center)
                .fixedSize(horizontal: false, vertical: true).frame(minHeight: 40).padding(.top, 12).padding(.horizontal, 32)
                .accessibilityHidden(problem == nil)
            Spacer(minLength: 12)
            PinPad(code: $code, disabled: disabled, biometry: biometry, onBiometry: onBiometry, onFull: onFull)
            footer.padding(.top, 10)
            Spacer(minLength: 16)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Ink.paper.ignoresSafeArea())
    }
}

/// Четыре точки: сколько цифр уже введено.
struct PinDots: View {
    let filled: Int
    var body: some View {
        HStack(spacing: 22) {
            ForEach(0..<4, id: \.self) { i in
                Circle()
                    .fill(i < filled ? Ink.ink : Color.clear)
                    .overlay(Circle().stroke(i < filled ? Ink.ink : Ink.muted, lineWidth: 2))
                    .frame(width: 16, height: 16)
            }
        }
        .animation(.easeOut(duration: 0.1), value: filled)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(L("Введено цифр: \(filled) из 4", "Kiritilgan raqamlar: 4 tadan \(filled)"))
    }
}

/// Цифровая клавиатура: 1–9, Face ID / Touch ID, 0, стереть. Системная клавиатура не нужна.
struct PinPad: View {
    @Binding var code: String
    var disabled = false
    var biometry: Biometry? = nil
    var onBiometry: () -> Void = {}
    let onFull: (String) -> Void

    private let rows = [["1", "2", "3"], ["4", "5", "6"], ["7", "8", "9"]]

    var body: some View {
        VStack(spacing: 14) {
            ForEach(rows, id: \.self) { row in
                HStack(spacing: 26) { ForEach(row, id: \.self) { digitKey($0) } }
            }
            HStack(spacing: 26) {
                if let biometry {
                    Button(action: onBiometry) {
                        Image(systemName: biometry.icon).font(.system(size: 30, weight: .regular)).foregroundStyle(Ink.ink)
                            .frame(width: 78, height: 78).contentShape(Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(biometry.title)
                } else {
                    Color.clear.frame(width: 78, height: 78)
                }
                digitKey("0")
                Button { if !code.isEmpty { code.removeLast() } } label: {
                    Image(systemName: "delete.left").font(.system(size: 26, weight: .regular)).foregroundStyle(Ink.ink)
                        .frame(width: 78, height: 78).contentShape(Circle())
                }
                .buttonStyle(.plain)
                .disabled(code.isEmpty || disabled)
                .opacity(code.isEmpty ? 0.35 : 1)
                .accessibilityLabel(L("Стереть", "O‘chirish"))
            }
        }
    }

    private func digitKey(_ digit: String) -> some View {
        Button { press(digit) } label: {
            Text(digit).font(.golos(32, .medium)).foregroundStyle(Ink.ink)
                .frame(width: 78, height: 78)
                .background(Circle().fill(Ink.field))
                .overlay(Circle().stroke(Ink.line, lineWidth: 1.5))
                .contentShape(Circle())
        }
        .buttonStyle(PinKeyStyle())
        .disabled(disabled)
        .opacity(disabled ? 0.4 : 1)
    }

    private func press(_ digit: String) {
        guard code.count < 4 else { return }
        code += digit
        guard code.count == 4 else { return }
        let pin = code
        // Четвёртая точка успевает закраситься, потом проверка.
        Task {
            try? await Task.sleep(nanoseconds: 120_000_000)
            onFull(pin)
        }
    }
}

/// Нажатая цифра чуть темнеет.
struct PinKeyStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .overlay(Circle().fill(Ink.ink.opacity(configuration.isPressed ? 0.12 : 0)))
            .scaleEffect(configuration.isPressed ? 0.96 : 1)
    }
}

/// Покачивание точек при неверном PIN.
struct Shake: GeometryEffect {
    var animatableData: CGFloat
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: 10 * sin(animatableData * .pi * 4), y: 0))
    }
}
