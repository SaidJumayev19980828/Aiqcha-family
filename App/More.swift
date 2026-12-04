import SwiftUI

// MARK: Чат с Мишкой

struct ChatScreen: View {
    @EnvironmentObject var store: Store
    @State private var text = ""
    @FocusState private var typing: Bool
    private let quick = ["Сделай выходной", "Больше игр", "Повтори цифру 2"]

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Header(title: "Чат с Мишкой")
                HStack(spacing: 6) {
                    Text("Пишите как обычно, Мишка поменяет план").font(.golos(14)).foregroundStyle(Ink.muted)
                    AITag()
                }
            }
            .padding(.horizontal, 24).padding(.top, 8)

            if !store.aiMode {
                VStack(alignment: .leading, spacing: 14) {
                    Picture(name: "bear_head").scaledToFit().frame(width: 120).accessibilityHidden(true)
                    Text("Чат работает, когда включено «Пусть Мишка решает»").font(.hand(28)).foregroundStyle(Ink.ink)
                    Text("Тогда Мишка сам меняет план по вашим словам и вечером пишет итог дня.").font(.golos(15)).foregroundStyle(Ink.muted)
                    InkButton(title: "Включить") { store.aiMode = true }.padding(.top, 6)
                }
                .padding(24)
                Spacer()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 12) {
                            ForEach(store.chat) { line in bubble(line).id(line.id) }
                        }
                        .padding(.horizontal, 24).padding(.vertical, 18)
                    }
                    .scrollIndicators(.hidden)
                    .onChange(of: store.chat) { _, lines in
                        if let last = lines.last { withAnimation { proxy.scrollTo(last.id, anchor: .bottom) } }
                    }
                }

                VStack(spacing: 10) {
                    ScrollView(.horizontal) {
                        HStack(spacing: 8) {
                            ForEach(quick, id: \.self) { q in
                                Button { store.send(q) } label: {
                                    Text(q).font(.golos(14, .medium)).foregroundStyle(Ink.ink)
                                        .padding(.horizontal, 14).frame(height: 36)
                                        .overlay(Capsule().stroke(Ink.line, lineWidth: 1.5))
                                }
                                .buttonStyle(.plain)
                            }
                        }
                        .padding(.horizontal, 24)
                    }
                    .scrollIndicators(.hidden)

                    HStack(spacing: 8) {
                        TextField("Написать Мишке…", text: $text, axis: .vertical)
                            .font(.golos(16)).foregroundStyle(Ink.ink)
                            .lineLimit(1...4)
                            .focused($typing)
                            .submitLabel(.send)
                            .onSubmit(send)
                        Button(action: send) {
                            Image(systemName: "arrow.up").font(.system(size: 16, weight: .bold)).foregroundStyle(Ink.paper)
                                .frame(width: 40, height: 40)
                                .background(Circle().fill(text.trimmingCharacters(in: .whitespaces).isEmpty ? Ink.ink.opacity(0.25) : Ink.ink))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("Отправить")
                    }
                    .padding(.leading, 18).padding(.trailing, 6).padding(.vertical, 6)
                    .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(.white))
                    .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Ink.line, lineWidth: 1.5))
                    .padding(.horizontal, 16)
                }
                .padding(.bottom, 10)
            }
        }
        .background(Ink.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if store.chat.isEmpty { store.chat = [ChatLine(fromParent: false, text: "Привет! Напишите, что поменять в занятиях, и я подстрою план.")] } }
    }

    func send() {
        store.send(text)
        text = ""
    }

    @ViewBuilder
    func bubble(_ line: ChatLine) -> some View {
        if line.fromParent {
            HStack {
                Spacer(minLength: 60)
                Text(line.text).font(.golos(16)).foregroundStyle(Ink.paper)
                    .padding(.horizontal, 15).padding(.vertical, 12)
                    .background(UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 6, topTrailingRadius: 20).fill(Ink.ink))
            }
        } else {
            VStack(alignment: .leading, spacing: 4) {
                HStack(alignment: .bottom, spacing: 8) {
                    BearAvatar()
                    Text(line.text).font(.golos(16)).foregroundStyle(Ink.ink)
                        .padding(.horizontal, 15).padding(.vertical, 12)
                        .background(UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 6, bottomTrailingRadius: 20, topTrailingRadius: 20).fill(Ink.sky))
                    Spacer(minLength: 30)
                }
                if let note = line.note {
                    Text(note).font(.hand(21)).foregroundStyle(Ink.green).padding(.leading, 42)
                }
            }
        }
    }
}

// MARK: Новости и обновления

struct NewsItem: Identifiable {
    let id = UUID()
    let picture: String?
    let tag: String
    let date: String
    let title: String
    let text: String
}

struct NewsScreen: View {
    /// Пока новости лежат в приложении; потом будут приходить с сервера (админ-панель).
    let items: [NewsItem] = [
        NewsItem(picture: "news2.jpg", tag: "Новое", date: "Мультики", title: "4‑я серия «Цифр»: праздник на ферме", text: "Мишка и друзья считают до пяти. Серия появится в занятиях, когда ребёнок дойдёт до пятёрки."),
        NewsItem(picture: "news1.jpg", tag: "", date: "Мультики", title: "3‑я серия: утята у пруда", text: ""),
        NewsItem(picture: nil, tag: "", date: "Скоро", title: "Пакет «Цвета» готовится", text: ""),
        NewsItem(picture: nil, tag: "", date: "Обновление приложения", title: "Новый светлый дизайн и чат с Мишкой", text: ""),
    ]

    var body: some View {
        Screen {
            Header(title: "Новости")
            if let top = items.first {
                VStack(alignment: .leading, spacing: 0) {
                    if let pic = top.picture {
                        Picture(name: pic).scaledToFill().frame(height: 180).frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .accessibilityLabel("Кадр из мультика")
                    }
                    HStack(spacing: 8) {
                        if !top.tag.isEmpty { Text(top.tag).font(.golos(13, .bold)).foregroundStyle(Ink.honeyDeep) }
                        Text(top.date).font(.golos(13)).foregroundStyle(Ink.muted)
                    }
                    .padding(.top, 12)
                    Text(top.title).font(.golos(20, .bold)).foregroundStyle(Ink.ink).padding(.top, 4)
                    if !top.text.isEmpty { Text(top.text).font(.golos(15)).foregroundStyle(Ink.muted).lineSpacing(2).padding(.top, 6) }
                }
                .padding(.top, 14)
            }
            VStack(spacing: 0) {
                ForEach(items.dropFirst()) { n in
                    HStack(spacing: 14) {
                        thumb(n)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(n.date).font(.golos(13)).foregroundStyle(Ink.muted)
                            Text(n.title).font(.golos(16, .semibold)).foregroundStyle(Ink.ink)
                        }
                        Spacer(minLength: 0)
                    }
                    .padding(.vertical, 14)
                    .overlay(alignment: .top) { Hairline() }
                }
                Hairline()
            }
            .padding(.top, 18)
        }
    }

    @ViewBuilder
    func thumb(_ n: NewsItem) -> some View {
        Group {
            if let pic = n.picture {
                Picture(name: pic).scaledToFill()
            } else if n.title.contains("Цвета") {
                ZStack {
                    Ink.honeySoft
                    HStack(spacing: 4) { ForEach([Ink.red, Ink.honey, Ink.green], id: \.self) { Circle().fill($0).frame(width: 12, height: 12) } }
                }
            } else {
                ZStack { Ink.sky; Image(systemName: "sparkles").foregroundStyle(Ink.blue) }
            }
        }
        .frame(width: 76, height: 56)
        .clipShape(RoundedRectangle(cornerRadius: 12, style: .continuous))
        .accessibilityHidden(true)
    }
}

// MARK: Настройки

struct SettingsScreen: View {
    @EnvironmentObject var store: Store
    @State private var ended = false
    private let sleepTimes = ["19:30", "20:00", "20:30", "21:00", "21:30"]

    var body: some View {
        Screen(back: true) {
            Text("Настройки").font(.golos(32, .heavy)).foregroundStyle(Ink.ink)

            // Мишка
            HStack(spacing: 14) {
                BearAvatar(size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.nickname.isEmpty ? "Мишка" : "Мишка \(possessive(store.nickname))").font(.golos(17, .bold)).foregroundStyle(Ink.ink)
                    Text(store.deviceName.isEmpty ? "Устройство не подключено" : "\(store.deviceName), на связи").font(.golos(13)).foregroundStyle(Ink.muted)
                }
                Spacer()
                if store.deviceName.isEmpty {
                    NavigationLink { PairScreen(settingsMode: true) } label: {
                        Text("Подключить").font(.golos(14, .semibold)).foregroundStyle(Ink.blue).frame(minHeight: 44)
                    }
                } else {
                    Circle().fill(store.paused ? Ink.honey : Ink.green).frame(width: 10, height: 10).accessibilityLabel(store.paused ? "На паузе" : "На связи")
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Ink.sky))
            .padding(.top, 14)

            group("Управление Мишкой") {
                HStack(spacing: 8) {
                    Button { store.paused.toggle() } label: {
                        Text(store.paused ? "Продолжить" : "Пауза").font(.golos(15, .semibold)).foregroundStyle(Ink.paper)
                            .frame(maxWidth: .infinity, minHeight: 48).background(Capsule().fill(Ink.ink))
                    }
                    .buttonStyle(.plain)
                    Button { ended = true } label: {
                        Text("Закончить занятие").font(.golos(15, .semibold)).foregroundStyle(Ink.ink)
                            .frame(maxWidth: .infinity, minHeight: 48).overlay(Capsule().stroke(Ink.line, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                }
                .padding(.vertical, 12)
                .overlay(alignment: .bottom) { Hairline() }
                row("Время сна") {
                    Menu {
                        ForEach(sleepTimes, id: \.self) { t in Button("с \(t)") { store.sleepAt = t } }
                    } label: {
                        Text("с \(store.sleepAt)").font(.golos(15)).foregroundStyle(Ink.muted)
                    }
                }
            }

            group("Звук и язык") {
                row("Громкость") {
                    Slider(value: $store.volume, in: 0...1).tint(Ink.ink).frame(width: 140)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text("Язык Мишки").font(.golos(16)).foregroundStyle(Ink.ink).padding(.top, 14)
                    Chips(items: [("ru", "Русский"), ("uz", "O‘zbekcha")], selected: store.lang) { store.lang = $0 }
                        .padding(.bottom, 12)
                }
                .overlay(alignment: .bottom) { Hairline() }
                Toggle(isOn: $store.music) { Text("Музыка в занятиях").font(.golos(16)).foregroundStyle(Ink.ink) }
                    .toggleStyle(InkToggleStyle())
                    .frame(minHeight: 54)
            }

            group("Аккаунт") {
                row("Вход") { Text(providerName).font(.golos(15)).foregroundStyle(Ink.muted) }
                if !store.email.isEmpty { row("Почта") { Text(store.email).font(.golos(15)).foregroundStyle(Ink.muted) } }
                VStack(alignment: .leading, spacing: 6) {
                    Text("Адрес сервера").font(.golos(16)).foregroundStyle(Ink.ink)
                    TextField("http://192.168.1.20:8080", text: $store.server)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .font(.golos(15)).foregroundStyle(Ink.muted)
                        .onSubmit { Task { await store.load() } }
                }
                .padding(.vertical, 12)
                .overlay(alignment: .bottom) { Hairline() }
                Button { store.signOut() } label: {
                    Text("Выйти").font(.golos(16, .semibold)).foregroundStyle(Ink.red).frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                }
                .buttonStyle(.plain)
            }

            Text("Пауза, конец занятия и время сна пока работают только в этом приложении: Мишка начнёт их слушаться, когда появится связь через сервер.")
                .font(.golos(12)).foregroundStyle(Ink.muted).padding(.top, 14)
        }
        .alert("Занятие закончено", isPresented: $ended) { Button("Хорошо", role: .cancel) {} } message: {
            Text("Мишка попрощается с ребёнком. Незаконченные блоки вернутся в другой день.")
        }
    }

    var providerName: String {
        switch store.provider {
        case "apple": "Apple"
        case "google": "Google"
        case "telegram": "Telegram"
        case "email": "Почта"
        default: "Пример"
        }
    }

    /// «Амир» → «Амира». Простое правило для мужских имён на согласную; остальное оставляем как есть.
    func possessive(_ name: String) -> String {
        guard let last = name.last else { return name }
        return "бвгджзклмнпрстфхцчшщ".contains(last.lowercased()) ? name + "а" : name
    }

    func group<C: View>(_ title: String, @ViewBuilder _ content: () -> C) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(title).font(.golos(14, .semibold)).foregroundStyle(Ink.muted).padding(.top, 24).padding(.bottom, 4)
            Hairline()
            content()
        }
    }

    func row<T: View>(_ title: String, @ViewBuilder trailing: () -> T) -> some View {
        HStack {
            Text(title).font(.golos(16)).foregroundStyle(Ink.ink)
            Spacer()
            trailing()
        }
        .frame(minHeight: 54)
        .overlay(alignment: .bottom) { Hairline() }
    }
}
