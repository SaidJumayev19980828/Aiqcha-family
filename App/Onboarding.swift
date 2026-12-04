import SwiftUI

// MARK: Вход

struct LoginScreen: View {
    @EnvironmentObject var store: Store
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ZStack(alignment: .topLeading) {
                Ink.sky
                VStack(alignment: .leading, spacing: 0) {
                    Text("AiQcha").font(.golos(30, .heavy)).foregroundStyle(Ink.ink)
                    Text("для мам и пап").font(.golos(19, .medium)).foregroundStyle(Ink.blue)
                }
                .padding(.leading, 24).padding(.top, 24)
                Picture(name: "bear_full").scaledToFit()
                    .frame(width: 200)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottomTrailing)
                    .padding(.trailing, 18)
                    .accessibilityLabel("Мишка AiQcha")
            }
            .frame(height: 380)
            .clipped()

            Text("Здесь видно, чему Мишка учит вашего ребёнка и как у него получается.")
                .font(.golos(17)).foregroundStyle(Ink.muted).lineSpacing(3)
                .padding(.horizontal, 24).padding(.top, 22)

            Spacer(minLength: 16)

            VStack(spacing: 10) {
                Button { store.signIn("apple") } label: {
                    Label("Войти через Apple", systemImage: "apple.logo").font(.golos(16, .semibold))
                        .foregroundStyle(Ink.paper).frame(maxWidth: .infinity, minHeight: 54)
                        .background(Capsule().fill(Ink.ink))
                }
                .buttonStyle(.plain)
                HStack(spacing: 10) {
                    OutlineButton(title: "Google") { store.signIn("google") }
                    OutlineButton(title: "Telegram") { store.signIn("telegram") }
                }
                NavigationLink { EmailLoginScreen() } label: {
                    Text("Войти по почте").font(.golos(16, .semibold)).foregroundStyle(Ink.ink)
                        .underline(true, color: Ink.honey)
                        .frame(maxWidth: .infinity, minHeight: 44)
                }
            }
            .padding(.horizontal, 24).padding(.bottom, 20)
        }
        .background(Ink.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

struct EmailLoginScreen: View {
    @EnvironmentObject var store: Store
    @State private var email = ""
    @State private var code = ""
    @State private var sent = false
    private var emailOK: Bool { email.contains("@") && email.contains(".") }

    var body: some View {
        Screen(back: true) {
            Text("Вход по почте").font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
            Text("Пароль не нужен: каждый раз пришлём новый код.").font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 6)
            LineField(label: "Почта", placeholder: "name@gmail.com", text: $email, keyboard: .emailAddress).padding(.top, 26)
            if sent {
                LineField(label: "Код из письма", placeholder: "6 цифр", text: $code, keyboard: .numberPad).padding(.top, 22)
                Text("Письма нет? Проверьте «Спам».").font(.golos(14)).foregroundStyle(Ink.muted).padding(.top, 8)
                InkButton(title: "Войти", enabled: code.filter(\.isNumber).count == 6) {
                    store.signIn("email", email: email.trimmingCharacters(in: .whitespaces))
                }
                .padding(.top, 28)
            } else {
                InkButton(title: "Получить код", enabled: emailOK) { sent = true }.padding(.top, 28)
            }
        }
    }
}

// MARK: Знакомство: ребёнок → как вести занятия → подключить Мишку

struct StepLabel: View {
    let n: Int
    var body: some View { Text("Шаг \(n) из 3").font(.golos(14)).foregroundStyle(Ink.muted) }
}

struct IntroduceScreen: View {
    @EnvironmentObject var store: Store
    @State private var name = ""
    private var thisYear: Int { Calendar.current.component(.year, from: .now) }

    var body: some View {
        Screen {
            StepLabel(n: 1).padding(.top, 12)
            Text("Знакомство").font(.golos(32, .heavy)).foregroundStyle(Ink.ink).padding(.top, 4)
            Text("Расскажите Мишке, с кем он будет заниматься.").font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 6)

            LineField(label: "Как Мишке звать ребёнка", placeholder: "Имя или прозвище", text: $name).padding(.top, 28)

            SectionTitle(text: "Год рождения")
            HStack {
                Text(String(store.birthYear)).font(.golos(30, .heavy)).foregroundStyle(Ink.ink)
                Spacer()
                Stepper("", value: $store.birthYear, in: (thisYear - 7)...thisYear).labelsHidden()
            }
            .padding(.top, 6)

            SectionTitle(text: "Язык Мишки")
            Chips(items: [("ru", "Русский"), ("uz", "O‘zbekcha")], selected: store.lang) { store.lang = $0 }

            NavigationLink { ModeScreen() } label: {
                Text("Дальше").font(.golos(16, .semibold)).foregroundStyle(Ink.paper)
                    .frame(maxWidth: .infinity, minHeight: 54)
                    .background(Capsule().fill(Ink.ink.opacity(name.trimmingCharacters(in: .whitespaces).isEmpty ? 0.25 : 1)))
            }
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty)
            .simultaneousGesture(TapGesture().onEnded { store.nickname = name.trimmingCharacters(in: .whitespaces) })
            .padding(.top, 36)

            Button("Посмотреть пример") { store.nickname = "Амир"; store.enterDemo(); store.onboarded = true }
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
            Text("Как вести занятия").font(.golos(32, .heavy)).foregroundStyle(Ink.ink).padding(.top, 4)
            Text("Это можно поменять в любой момент во вкладке «План».").font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 6)

            option(on: !store.aiMode, title: "Сам настрою", ai: false,
                   text: "Вы выбираете пакет, минуты и дни. Мишка проводит занятия по вашему плану.") { store.aiMode = false }
                .padding(.top, 26)
            option(on: store.aiMode, title: "Пусть Мишка решает", ai: true,
                   text: "Мишка сам подстраивает план под ребёнка и вечером пишет итог дня.") { store.aiMode = true }
                .padding(.top, 12)

            NavigationLink { PairScreen() } label: {
                Text("Дальше").font(.golos(16, .semibold)).foregroundStyle(Ink.paper)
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
    @State private var wrong = false
    @Environment(\.dismiss) private var dismiss
    var settingsMode = false

    var body: some View {
        Screen(back: true) {
            if !settingsMode { StepLabel(n: 3) }
            Text("Подключите Мишку").font(.golos(32, .heavy)).foregroundStyle(Ink.ink).padding(.top, 4)
            Text("Мишка живёт в приложении AiQcha на планшете или телефоне ребёнка.").font(.golos(16)).foregroundStyle(Ink.muted).lineSpacing(2).padding(.top, 6)

            HStack(alignment: .bottom, spacing: 0) {
                VStack(alignment: .leading, spacing: 14) {
                    step(1, "Скачайте AiQcha на устройство ребёнка")
                    step(2, "Откройте: Мишка покажет 6 цифр")
                    step(3, "Введите их здесь")
                }
                .padding(.bottom, 18)
                Spacer(minLength: 8)
                Picture(name: "bear_head").scaledToFit().frame(width: 92).accessibilityHidden(true)
            }
            .padding(.leading, 18).padding(.trailing, 8).padding(.top, 18)
            .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Ink.sky))
            .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
            .padding(.top, 22)

            LineField(label: "6 цифр с экрана Мишки", placeholder: "000 000", text: $code, keyboard: .numberPad).padding(.top, 24)
            if wrong { Text("Нужно ровно 6 цифр.").font(.golos(14, .medium)).foregroundStyle(Ink.red).padding(.top, 6) }

            InkButton(title: "Подключить", enabled: !code.isEmpty) {
                if store.pair(code: code) { finish() } else { wrong = true }
            }
            .padding(.top, 26)
            if !settingsMode {
                Button("Подключу позже") { finish() }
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
