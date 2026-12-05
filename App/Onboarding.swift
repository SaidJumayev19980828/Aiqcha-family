import SwiftUI

// MARK: Вход

struct LoginScreen: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let _ = store.lang
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                Ink.sky
                VStack(alignment: .leading, spacing: 0) {
                    Text("AiQcha").font(.golos(30, .heavy)).foregroundStyle(Ink.ink)
                    Text(L("для мам и пап", "ota-onalar uchun")).font(.golos(19, .medium)).foregroundStyle(Ink.blue)
                }
                .padding(.leading, 24).padding(.top, 24)
                Picture(name: "bear_full").scaledToFit()
                    .frame(width: 200)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 18)
                    .accessibilityLabel(L("Мишка AiQcha", "AiQcha Ayiqchasi"))
            }
            .frame(height: 380)
            .clipped()

            Text(L("Здесь видно, чему Мишка учит вашего ребёнка и как у него получается.", "Bu yerda Ayiqcha farzandingizga nimani o‘rgatayotgani va natijalari ko‘rinadi."))
                .font(.golos(17)).foregroundStyle(Ink.muted).lineSpacing(3)
                .padding(.horizontal, 24).padding(.top, 22)

            Spacer(minLength: 16)

            VStack(spacing: 10) {
                if let message = store.loginMessage {
                    Text(message).font(.golos(14, .medium)).foregroundStyle(Ink.red)
                        .fixedSize(horizontal: false, vertical: true).frame(maxWidth: .infinity, alignment: .leading)
                }
                if showApple {
                    Button { Task { await store.signInWithApple() } } label: {
                        Label(L("Войти через Apple", "Apple orqali kirish"), systemImage: "apple.logo").font(.golos(16, .semibold))
                            .foregroundStyle(Ink.paper).frame(maxWidth: .infinity, minHeight: 54)
                            .background(Capsule().fill(Ink.ink))
                    }
                    .buttonStyle(.plain)
                }
                if legacy {
                    HStack(spacing: 10) {
                        OutlineButton(title: "Google") { store.legacySignIn("google") }
                        OutlineButton(title: "Telegram") { store.legacySignIn("telegram") }
                    }
                }
                if showEmail {
                    NavigationLink { EmailLoginScreen() } label: {
                        if showApple {
                            Text(L("Войти по почте", "Pochta orqali kirish")).font(.golos(16, .semibold)).foregroundStyle(Ink.ink)
                                .underline(true, color: Ink.honey)
                                .frame(maxWidth: .infinity, minHeight: 44)
                        } else {
                            // Почта — единственный способ: она и есть главная кнопка.
                            Text(L("Войти по почте", "Pochta orqali kirish")).font(.golos(16, .semibold)).foregroundStyle(Ink.paper)
                                .frame(maxWidth: .infinity, minHeight: 54)
                                .background(Capsule().fill(Ink.ink))
                        }
                    }
                    .buttonStyle(.plain)
                }
                if !showApple && !showEmail {
                    Text(L("Вход сейчас недоступен. Попробуйте позже.", "Kirish hozircha ishlamayapti. Keyinroq urinib ko‘ring."))
                        .font(.golos(15)).foregroundStyle(Ink.muted).frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 20)
        }
        .background(Ink.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .task { await store.loadProviders() }
    }

    /// Прежний экран без проверки: у сервера нет входа или он недоступен.
    private var legacy: Bool { store.loginMode == .legacy }
    /// Способы, которые включил сервер; nil — он ещё не ответил или входа у него нет.
    private var providers: AuthProviders? {
        if case .server(let found) = store.loginMode { return found }
        return nil
    }
    /// Google и Telegram в приложении пока не сделаны: даже если сервер их включит, кнопок не будет.
    private var showApple: Bool { legacy || providers?.apple == true }
    /// Пока сервер не ответил, показываем только почту.
    private var showEmail: Bool { legacy || store.loginMode == .loading || providers?.email == true }
}

/// Вход по почте: адрес → код из письма. Пароля нет.
struct EmailLoginScreen: View {
    @EnvironmentObject var store: Store
    @State private var email: String
    @State private var code = ""
    @State private var sent: Bool
    @State private var busy = false
    @State private var problem: String?
    /// Сколько секунд осталось до «Отправить ещё раз».
    @State private var wait: Int
    /// Номер отправки: с каждой новой отсчёт начинается заново.
    @State private var round = 0
    /// Код, который уже проверяли: тот же самый второй раз сам не уходит.
    @State private var tried = ""

    /// Для картинок в сборке можно открыть сразу второй шаг.
    init(email: String = "", sent: Bool = false) {
        _email = State(initialValue: email)
        _sent = State(initialValue: sent)
        _wait = State(initialValue: sent ? 60 : 0)
    }

    private var address: String { email.trimmingCharacters(in: .whitespaces) }
    private var emailOK: Bool { address.contains("@") && address.contains(".") }
    private var digits: String { code.filter(\.isNumber) }

    var body: some View {
        let _ = store.lang
        Screen(back: true) {
            if sent { codeStep } else { emailStep }
        }
    }

    @ViewBuilder
    private var emailStep: some View {
        Text(L("Вход по почте", "Pochta orqali kirish")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
        Text(L("Пароль не нужен: каждый раз пришлём новый код.", "Parol kerak emas: har safar yangi kod yuboramiz.")).font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 6)
        LineField(label: L("Почта", "Pochta"), placeholder: "name@gmail.com", text: $email, keyboard: .emailAddress).padding(.top, 26)
        problemLine
        InkButton(title: busy ? L("Отправляем…", "Yuborilmoqda…") : L("Получить код", "Kod olish"), enabled: emailOK && !busy) { requestCode() }
            .padding(.top, 28)
    }

    @ViewBuilder
    private var codeStep: some View {
        Text(L("Мы отправили код", "Kod yubordik")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
        Text(L("На \(address). Введите 6 цифр из письма.", "\(address) manziliga. Xatdagi 6 ta raqamni kiriting."))
            .font(.golos(16)).foregroundStyle(Ink.muted).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
        LineField(label: L("Код из письма", "Xatdagi kod"), placeholder: L("6 цифр", "6 ta raqam"), text: $code, keyboard: .numberPad).padding(.top, 26)
            .onChange(of: code) { _, _ in
                // Шестая цифра — сразу проверяем, кнопку нажимать не нужно.
                if digits.count == 6 && digits != tried && !busy { checkCode() }
            }
        problemLine
        InkButton(title: busy ? L("Проверяем…", "Tekshirilmoqda…") : L("Войти", "Kirish"), enabled: digits.count == 6 && !busy) { checkCode() }
            .padding(.top, 28)
        Group {
            if wait > 0 {
                Text(L("Отправить ещё раз можно через \(wait) с", "\(wait) soniyadan keyin qayta yuborish mumkin"))
                    .font(.golos(15)).foregroundStyle(Ink.muted)
            } else {
                Button(L("Отправить код ещё раз", "Kodni qayta yuborish")) { requestCode() }
                    .font(.golos(15, .semibold)).foregroundStyle(Ink.blue).disabled(busy)
            }
        }
        .frame(maxWidth: .infinity, minHeight: 44).padding(.top, 8)
        Text(L("Письма нет? Проверьте «Спам».", "Xat kelmadimi? «Spam»ni tekshiring.")).font(.golos(14)).foregroundStyle(Ink.muted)
            .frame(maxWidth: .infinity)
            .task(id: round) {
                // Отсчёт до повторной отправки: раз в секунду, пока экран открыт.
                while wait > 0 {
                    try? await Task.sleep(nanoseconds: 1_000_000_000)
                    if Task.isCancelled { return }
                    wait -= 1
                }
            }
    }

    @ViewBuilder
    private var problemLine: some View {
        if let problem {
            Text(problem).font(.golos(14, .medium)).foregroundStyle(Ink.red).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
        }
    }

    private var noServer: String {
        L("Нет связи с сервером. Проверьте интернет и попробуйте ещё раз.", "Server bilan aloqa yo‘q. Internetni tekshirib, qayta urinib ko‘ring.")
    }
    private var failed: String { L("Не получилось. Попробуйте ещё раз.", "Bo‘lmadi. Qayta urinib ko‘ring.") }

    private func requestCode() {
        busy = true; problem = nil
        Task {
            let result = await store.emailStart(address)
            busy = false
            switch result {
            case .sent:
                sent = true; code = ""; tried = ""; wait = 60; round += 1
            case .tooSoon:
                // Код уже ушёл меньше минуты назад: он действует, новый пока не нужен.
                sent = true
                if wait == 0 { wait = 60; round += 1 }
                problem = L("Код уже отправлен. Новый можно запросить через минуту.", "Kod allaqachon yuborilgan. Yangisini bir daqiqadan keyin so‘rash mumkin.")
            case .noServer: problem = noServer
            case .failed: problem = failed
            }
        }
    }

    private func checkCode() {
        let entered = digits
        busy = true; problem = nil; tried = entered
        Task {
            let result = await store.emailVerify(address, code: entered)
            busy = false
            switch result {
            case .ok: break
            case .wrongCode:
                problem = L("Код не подошёл. Проверьте цифры или запросите новый.", "Kod to‘g‘ri kelmadi. Raqamlarni tekshiring yoki yangisini so‘rang.")
            case .tooMany:
                problem = L("Слишком много попыток. Запросите новый код.", "Urinishlar juda ko‘p. Yangi kod so‘rang.")
            case .noServer: problem = noServer; tried = ""
            case .failed: problem = failed; tried = ""
            }
        }
    }
}

// MARK: Знакомство: ребёнок → как вести занятия → подключить Мишку

struct StepLabel: View {
    @EnvironmentObject var store: Store
    let n: Int
    var body: some View { let _ = store.lang; Text(L("Шаг \(n) из 3", "3 qadamdan \(n)-qadam")).font(.golos(14)).foregroundStyle(Ink.muted) }
}

struct IntroduceScreen: View {
    @EnvironmentObject var store: Store
    @State private var name = ""
    private var thisYear: Int { Calendar.current.component(.year, from: .now) }

    var body: some View {
        Screen {
            StepLabel(n: 1).padding(.top, 12)
            Text(L("Знакомство", "Tanishuv")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink).padding(.top, 4)
            Text(L("Расскажите Мишке, с кем он будет заниматься.", "Ayiqchaga kim bilan shug‘ullanishini ayting.")).font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 6)

            LineField(label: L("Как Мишке звать ребёнка", "Ayiqcha bolani nima deb chaqirsin"), placeholder: L("Имя или прозвище", "Ism yoki erkalash nomi"), text: $name).padding(.top, 28)

            SectionTitle(text: L("Год рождения", "Tug‘ilgan yili"))
            HStack {
                Text(String(store.birthYear)).font(.golos(30, .heavy)).foregroundStyle(Ink.ink)
                Spacer()
                Stepper("", value: $store.birthYear, in: (thisYear - 7)...thisYear).labelsHidden()
            }
            .padding(.top, 6)

            SectionTitle(text: L("Язык приложения и Мишки", "Ilova va Ayiqcha tili"))
            Chips(items: [("ru", "Русский"), ("uz", "O‘zbekcha")], selected: store.lang) { store.lang = $0 }

            NavigationLink { ModeScreen() } label: {
                Text(L("Дальше", "Keyingi")).font(.golos(16, .semibold)).foregroundStyle(Ink.paper)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Capsule().fill(Ink.ink.opacity(name.trimmingCharacters(in: .whitespaces).isEmpty ? 0.25 : 1)))
            }
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            .simultaneousGesture(TapGesture().onEnded { store.nickname = name.trimmingCharacters(in: .whitespaces) })
            .padding(.top, 36)

            Button(L("Посмотреть пример", "Namunani ko‘rish")) { store.nickname = "Амир"; store.enterDemo(); store.onboarded = true }
                .font(.golos(15, .semibold)).foregroundStyle(Ink.muted)
                .frame(maxWidth: .infinity, minHeight: 44).padding(.top, 4)
        }
        .onAppear { name = store.nickname }
    }
}

struct ModeScreen: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Screen(back: true) {
            StepLabel(n: 2)
            Text(L("Как вести занятия", "Mashg‘ulotlarni qanday yuritamiz")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink).padding(.top, 4)
            Text(L("Это можно поменять в любой момент во вкладке «План».", "Buni istalgan payt «Reja» bo‘limida o‘zgartirish mumkin.")).font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 6)

            option(on: !store.aiMode, title: L("Сам настрою", "O‘zim sozlayman"), ai: false,
                   text: L("Вы выбираете пакет, минуты и дни. Мишка проводит занятия по вашему плану.", "Paket, daqiqalar va kunlarni o‘zingiz tanlaysiz. Ayiqcha mashg‘ulotlarni sizning rejangiz bo‘yicha o‘tkazadi.")) { store.aiMode = false }
                .padding(.top, 26)
            option(on: store.aiMode, title: L("Пусть Мишка решает", "Ayiqcha o‘zi hal qilsin"), ai: true,
                   text: L("Мишка сам подстраивает план под ребёнка и вечером пишет итог дня.", "Ayiqcha rejani bolaga o‘zi moslaydi va kechqurun kun xulosasini yozadi.")) { store.aiMode = true }
                .padding(.top, 12)

            NavigationLink { PairScreen() } label: {
                Text(L("Дальше", "Keyingi")).font(.golos(16, .semibold)).foregroundStyle(Ink.paper)
                    .frame(maxWidth: .infinity, minHeight: 54).background(Capsule().fill(Ink.ink))
            }
            .padding(.top, 36)
        }
    }

    func option(on: Bool, title: String, ai: Bool, text: String, pick: @escaping () -> Void) -> some View {
        Button(action: pick) {
            VStack(alignment: .leading, spacing: 8) {
                HStack(spacing: 8) {
                    Text(title).font(.golos(19, .bold)).foregroundStyle(Ink.ink)
                    if ai { AITag() }
                    Spacer()
                    Image(systemName: on ? "checkmark.circle.fill" : "circle")
                        .font(.system(size: 24)).foregroundStyle(on ? Ink.ink : Ink.line)
                }
                Text(text).font(.golos(15)).foregroundStyle(Ink.muted).lineSpacing(2).multilineTextAlignment(.leading)
            }
            .padding(18)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(on ? Ink.sky : Color.clear))
            .overlay(RoundedRectangle(cornerRadius: 22, style: .continuous).stroke(on ? Ink.sky : Ink.line, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

struct PairScreen: View {
    @EnvironmentObject var store: Store
    @State private var code = ""
    @State private var problem: Store.PairResult?
    @Environment(\.dismiss) private var dismiss
    var settingsMode = false

    var body: some View {
        let _ = store.lang
        Screen(back: true) {
            if !settingsMode { StepLabel(n: 3) }
            Text(L("Подключите Мишку", "Ayiqchani ulang")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink).padding(.top, 4)
            Text(L("Мишка живёт в приложении AiQcha на планшете или телефоне ребёнка.", "Ayiqcha bolaning planshetidagi yoki telefonidagi AiQcha ilovasida yashaydi.")).font(.golos(16)).foregroundStyle(Ink.muted).lineSpacing(2).padding(.top, 6)

            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    step(1, L("Скачайте AiQcha на устройство ребёнка", "Bola qurilmasiga AiQcha’ni yuklab oling"))
                    step(2, L("Откройте AiQcha на устройстве ребёнка и выберите „Подключить приложение родителей“", "Bolaning qurilmasida AiQcha’ni oching va „Ota-onalar ilovasini ulash“ni tanlang"))
                    step(3, L("Введите здесь 6 цифр, которые покажет Мишка", "Ayiqcha ko‘rsatgan 6 ta raqamni shu yerga kiriting"))
                }
                .padding(.bottom, 18)
                Spacer(minLength: 8)
                Picture(name: "bear_head").scaledToFit().frame(width: 92).accessibilityHidden(true)
            }
            .padding(.leading, 18).padding(.trailing, 8).padding(.top, 18)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Ink.sky))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.top, 22)

            LineField(label: L("6 цифр с экрана Мишки", "Ayiqcha ekranidagi 6 ta raqam"), placeholder: "000 000", text: $code, keyboard: .numberPad).padding(.top, 24)
            if problem == .wrongCode {
                Text(L("Код не подошёл или устарел. Посмотрите новый на экране Мишки.", "Kod to‘g‘ri kelmadi yoki eskirgan. Ayiqcha ekranidagi yangisini kiriting."))
                    .font(.golos(14, .medium)).foregroundStyle(Ink.red).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
            }
            if problem == .noServer {
                Text(L("Сервер не отвечает. Проверьте адрес и что телефон в той же сети Wi‑Fi.", "Server javob bermayapti. Manzilni va telefon shu Wi‑Fi tarmog‘ida ekanini tekshiring."))
                    .font(.golos(14, .medium)).foregroundStyle(Ink.red).fixedSize(horizontal: false, vertical: true).padding(.top, 6)
                LineField(label: L("Адрес сервера", "Server manzili"), placeholder: "http://192.168.1.20:8080", text: $store.server, keyboard: .URL).padding(.top, 14)
            }

            InkButton(title: store.busy ? L("Подключаем…", "Ulanmoqda…") : L("Подключить", "Ulash"), enabled: !code.isEmpty && !store.busy) {
                Task {
                    let result = await store.pair(code: code)
                    if result == .paired { problem = nil; finish() } else { problem = result }
                }
            }
            .padding(.top, 26)
            if !settingsMode {
                Button(L("Подключу позже", "Keyinroq ulayman")) { finish() }
                    .font(.golos(15, .semibold)).foregroundStyle(Ink.muted)
                    .frame(maxWidth: .infinity, minHeight: 44).padding(.top, 4)
            }
        }
    }

    func step(_ n: Int, _ text: String) -> some View {
        HStack(alignment: .firstTextBaseline, spacing: 10) {
            Text("\(n)").font(.golos(16, .bold)).foregroundStyle(Ink.blue)
            Text(text).font(.golos(15, .medium)).foregroundStyle(Ink.ink)
        }
    }

    func finish() {
        if settingsMode { dismiss(); return }
        Task {
            if !store.registered { await store.register(nickname: store.nickname, birthYear: store.birthYear) }
            if !store.registered { store.enterDemo() }
            store.onboarded = true
        }
    }
}
