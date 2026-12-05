import SwiftUI

// MARK: Чат с поддержкой

struct ChatScreen: View {
    @EnvironmentObject var store: Store
    @State private var text = ""
    private var quick: [String] {
        [L("Мишка не слышит ребёнка", "Ayiqcha bolani eshitmayapti"), L("Не подключается планшет", "Planshet ulanmayapti"), L("Вопрос по подписке", "Obuna bo‘yicha savol")]
    }

    var body: some View {
        VStack(spacing: 0) {
            VStack(alignment: .leading, spacing: 2) {
                Header(title: L("Поддержка", "Yordam"))
                Text(L("Пишите, если что-то не работает или есть вопрос", "Biror narsa ishlamasa yoki savol bo‘lsa, yozing")).font(.golos(14)).foregroundStyle(Ink.muted)
            }
            .padding(.horizontal, 24).padding(.top, 8)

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
                    TextField(L("Написать в поддержку…", "Yordamga yozish…"), text: $text, axis: .vertical)
                        .font(.golos(16)).foregroundStyle(Ink.ink)
                        .lineLimit(1...4)
                        .submitLabel(.send)
                        .onSubmit(send)
                    Button(action: send) {
                        Image(systemName: "arrow.up").font(.system(size: 16, weight: .bold)).foregroundStyle(Ink.paper)
                            .frame(width: 40, height: 40)
                            .background(Circle().fill(text.trimmingCharacters(in: .whitespaces).isEmpty ? Ink.ink.opacity(0.25) : Ink.ink))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(L("Отправить", "Yuborish"))
                }
                .padding(.leading, 18).padding(.trailing, 6).padding(.vertical, 6)
                .background(RoundedRectangle(cornerRadius: 26, style: .continuous).fill(Ink.field))
                .overlay(RoundedRectangle(cornerRadius: 26, style: .continuous).stroke(Ink.line, lineWidth: 1.5))
                .padding(.horizontal, 16)
            }
            .padding(.bottom, 10)
        }
        .background(Ink.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
        .onAppear { if store.chat.isEmpty { store.chat = [ChatLine(fromParent: false, text: Demo.hello.0, textUz: Demo.hello.1)] } }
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
                Text(line.shown).font(.golos(16)).foregroundStyle(Ink.paper)
                    .padding(.horizontal, 15).padding(.vertical, 12)
                    .background(UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 20, bottomTrailingRadius: 6, topTrailingRadius: 20).fill(Ink.ink))
            }
        } else {
            HStack(alignment: .bottom, spacing: 8) {
                SupportAvatar()
                Text(line.shown).font(.golos(16)).foregroundStyle(Ink.ink)
                    .padding(.horizontal, 15).padding(.vertical, 12)
                    .background(UnevenRoundedRectangle(topLeadingRadius: 20, bottomLeadingRadius: 6, bottomTrailingRadius: 20, topTrailingRadius: 20).fill(Ink.sky))
                Spacer(minLength: 30)
            }
        }
    }
}

/// Значок поддержки: буква A в мёдовом круге.
struct SupportAvatar: View {
    var body: some View {
        Text("A").font(.golos(15, .heavy)).foregroundStyle(Color(hex: 0x24303D))
            .frame(width: 34, height: 34)
            .background(Circle().fill(Ink.honey))
            .accessibilityLabel(L("Поддержка AiQcha", "AiQcha yordam xizmati"))
    }
}

// MARK: Новости и обновления

struct NewsItem: Identifiable {
    let picture: String?
    let tag: String
    let date: String
    let title: String
    let text: String
    var colors = false
    var id: String { title }
}

struct NewsScreen: View {
    @EnvironmentObject var store: Store
    /// Открыт с колокольчика в заголовке: со ссылкой «Назад».
    var pushed = false
    /// Пока новости лежат в приложении; потом будут приходить с сервера (админ-панель).
    var items: [NewsItem] {
        [
            NewsItem(picture: "news2.jpg", tag: L("Новое", "Yangi"), date: L("Мультики", "Multfilmlar"),
                     title: L("4‑я серия «Цифр»: праздник на ферме", "«Raqamlar»ning 4-qismi: fermada bayram"),
                     text: L("Мишка и друзья считают до пяти. Серия появится в занятиях, когда ребёнок дойдёт до пятёрки.",
                             "Ayiqcha va do‘stlari beshgacha sanaydi. Bola besh raqamiga yetganda, qism mashg‘ulotlarda paydo bo‘ladi.")),
            NewsItem(picture: "news1.jpg", tag: "", date: L("Мультики", "Multfilmlar"), title: L("3‑я серия: утята у пруда", "3-qism: hovuz bo‘yidagi o‘rdakchalar"), text: ""),
            NewsItem(picture: nil, tag: "", date: L("Скоро", "Tez orada"), title: L("Пакет «Цвета» готовится", "«Ranglar» paketi tayyorlanmoqda"), text: "", colors: true),
            NewsItem(picture: nil, tag: "", date: L("Обновление приложения", "Ilova yangilanishi"), title: L("Тёмная тема, узбекский язык и чат с поддержкой", "Tungi mavzu, o‘zbek tili va yordam chati"), text: ""),
        ]
    }

    var body: some View {
        let _ = store.lang
        Screen(back: pushed) {
            Header(title: L("Новости", "Yangiliklar"), gear: !pushed)
            if let top = items.first {
                VStack(alignment: .leading, spacing: 0) {
                    if let pic = top.picture {
                        Picture(name: pic).scaledToFill().frame(height: 180).frame(maxWidth: .infinity)
                            .clipShape(RoundedRectangle(cornerRadius: 22, style: .continuous))
                            .accessibilityLabel(L("Кадр из мультика", "Multfilmdan kadr"))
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
        .onAppear { store.unreadNews = 0 }
    }

    @ViewBuilder
    func thumb(_ n: NewsItem) -> some View {
        Group {
            if let pic = n.picture {
                Picture(name: pic).scaledToFill()
            } else if n.colors {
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
    @State private var ended: Store.EndResult = .example
    @State private var endShown = false
    @State private var ending = false
    private let sleepTimes = ["19:30", "20:00", "20:30", "21:00", "21:30"]

    var body: some View {
        Screen(back: true, live: true) {
            Text(L("Настройки", "Sozlamalar")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink)

            // Мишка
            HStack(spacing: 14) {
                BearAvatar(size: 56)
                VStack(alignment: .leading, spacing: 2) {
                    Text(store.nickname.isEmpty ? L("Мишка", "Ayiqcha") : L("Мишка \(possessive(store.nickname))", "\(store.nickname)ning Ayiqchasi")).font(.golos(17, .bold)).foregroundStyle(Ink.ink)
                    // Начало номера Мишки: то же показывает устройство ребёнка — так видно, что это один и тот же Мишка.
                    if store.registered && !store.demo {
                        Text("ID " + String(store.bearId.prefix(8))).font(.golos(12)).monospacedDigit().foregroundStyle(Ink.muted)
                            .textSelection(.enabled)
                    }
                    Text(deviceLine).font(.golos(13)).foregroundStyle(Ink.muted)
                }
                Spacer()
                if store.deviceName.isEmpty {
                    NavigationLink { PairScreen(settingsMode: true) } label: {
                        Text(L("Подключить", "Ulash")).font(.golos(14, .semibold)).foregroundStyle(Ink.blue).frame(minHeight: 44)
                    }
                } else {
                    Circle().fill(!store.deviceOnline ? Ink.line : store.paused ? Ink.honey : Ink.green).frame(width: 10, height: 10).accessibilityHidden(true)
                }
            }
            .padding(14)
            .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Ink.sky))
            .padding(.top, 14)

            group(L("Управление Мишкой", "Ayiqchani boshqarish")) {
                HStack(spacing: 8) {
                    Button { store.setPaused(!store.paused) } label: {
                        Text(store.paused ? L("Продолжить", "Davom etish") : L("Пауза", "Pauza")).font(.golos(15, .semibold)).foregroundStyle(Ink.paper)
                            .frame(maxWidth: .infinity, minHeight: 48).background(Capsule().fill(Ink.ink))
                    }
                    .buttonStyle(.plain)
                    Button {
                        ending = true
                        Task {
                            let result = await store.endSession()
                            ending = false
                            ended = result
                            endShown = result != .failed
                        }
                    } label: {
                        Text(L("Закончить занятие", "Tugatish")).font(.golos(15, .semibold)).foregroundStyle(ending ? Ink.muted : Ink.ink)
                            .frame(maxWidth: .infinity, minHeight: 48).overlay(Capsule().stroke(Ink.line, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .disabled(ending)
                }
                .padding(.vertical, 12)
                .overlay(alignment: .bottom) { Hairline() }
                StartNowBlock().padding(.vertical, 12)
                row(L("Время сна", "Uyqu vaqti")) {
                    Menu {
                        ForEach(sleepTimes, id: \.self) { t in Button(L("с \(t)", "\(t) dan")) { store.setSleep(t) } }
                        Button(L("Не задано", "Belgilanmagan")) { store.setSleep("") }
                    } label: {
                        Text(sleepText).font(.golos(15)).foregroundStyle(Ink.muted)
                    }
                }
                // Честно о том, дойдёт ли команда до Мишки прямо сейчас.
                if let note = reachNote {
                    Text(note).font(.golos(13)).foregroundStyle(Ink.muted).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
                }
                if let problem = store.controlMessage, !store.controlMessageSound {
                    Text(problem).font(.golos(14, .medium)).foregroundStyle(Ink.red).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
                }
            }

            if !store.deviceName.isEmpty {
                Button { Task { await store.unpair() } } label: {
                    Text(L("Отвязать устройство", "Qurilmani uzish")).font(.golos(15, .semibold)).foregroundStyle(Ink.blue)
                        .frame(maxWidth: .infinity, minHeight: 48, alignment: .leading)
                }
                .buttonStyle(.plain)
            }

            group(L("Звук и язык", "Ovoz va til")) {
                row(L("Громкость", "Ovoz balandligi")) {
                    Slider(value: volumeBinding, in: 0...1).tint(Ink.ink).frame(width: 140)
                }
                VStack(alignment: .leading, spacing: 0) {
                    Text(L("Язык приложения и Мишки", "Ilova va Ayiqcha tili")).font(.golos(16)).foregroundStyle(Ink.ink).padding(.top, 14)
                    Chips(items: [("ru", "Русский"), ("uz", "O‘zbekcha")], selected: store.lang) { store.lang = $0 }
                        .padding(.bottom, 12)
                    if let problem = store.langMessage {
                        Text(problem).font(.golos(13)).foregroundStyle(Ink.honeyDeep).fixedSize(horizontal: false, vertical: true).padding(.bottom, 12)
                    }
                }
                .overlay(alignment: .bottom) { Hairline() }
                Toggle(isOn: musicBinding) { Text(L("Музыка в занятиях", "Mashg‘ulotlarda musiqa")).font(.golos(16)).foregroundStyle(Ink.ink) }
                    .toggleStyle(InkToggleStyle())
                    .frame(minHeight: 54)
                if let problem = store.controlMessage, store.controlMessageSound {
                    Text(problem).font(.golos(14, .medium)).foregroundStyle(Ink.red).fixedSize(horizontal: false, vertical: true).padding(.bottom, 8)
                }
            }

            group(L("Оформление", "Ko‘rinish")) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(L("Тема", "Mavzu")).font(.golos(16)).foregroundStyle(Ink.ink).padding(.top, 14)
                    Chips(items: [("light", L("Светлая", "Yorug‘")), ("dark", L("Тёмная", "Tungi")), ("system", L("Авто", "Avto"))], selected: store.appearance) { store.appearance = $0 }
                        .padding(.bottom, 12)
                }
                .overlay(alignment: .bottom) { Hairline() }
            }

            group(L("Аккаунт", "Hisob")) {
                row(L("Вход", "Kirish")) { Text(providerName).font(.golos(15)).foregroundStyle(Ink.muted) }
                if let access = accessLine { row(L("Подписка", "Obuna")) { Text(access).font(.golos(15)).foregroundStyle(Ink.muted) } }
                if !store.email.isEmpty { row(L("Почта", "Pochta")) { Text(store.email).font(.golos(15)).foregroundStyle(Ink.muted) } }
                if store.hasPin {
                    NavigationLink { PinSetupScreen(change: true) } label: {
                        row(L("Сменить PIN-код", "PIN-kodni almashtirish")) {
                            Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.muted)
                        }
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                }
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("Адрес сервера", "Server manzili")).font(.golos(16)).foregroundStyle(Ink.ink)
                    TextField("http://192.168.1.20:8080", text: $store.server)
                        .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                        .font(.golos(15)).foregroundStyle(Ink.muted)
                        .onSubmit { Task { await store.load() } }
                }
                .padding(.vertical, 12)
                .overlay(alignment: .bottom) { Hairline() }
                Button { store.signOut() } label: {
                    Text(L("Выйти", "Chiqish")).font(.golos(16, .semibold)).foregroundStyle(Ink.red).frame(maxWidth: .infinity, minHeight: 54, alignment: .leading)
                }
                .buttonStyle(.plain)
            }

            // Сервер старой версии про управление не знает: оно пока живёт только в телефоне, и мы это говорим.
            if store.controlLocal && !store.demo {
                Text(L("Пауза, конец занятия и время сна пока работают только в этом приложении: Мишка начнёт их слушаться, когда появится связь через сервер.", "Pauza, mashg‘ulotni tugatish va uyqu vaqti hozircha faqat shu ilovada ishlaydi: server orqali aloqa paydo bo‘lgach, Ayiqcha ularga amal qiladi."))
                    .font(.golos(12)).foregroundStyle(Ink.muted).padding(.top, 14)
            }
        }
        .alert(endTitle, isPresented: $endShown) { Button(L("Хорошо", "Yaxshi"), role: .cancel) {} } message: {
            Text(endText)
        }
    }

    /// Громкость и музыка меняются через Store: он отправляет изменение на сервер.
    private var volumeBinding: Binding<Double> {
        Binding<Double>(get: { store.volume }, set: { store.setVolume($0) })
    }
    private var musicBinding: Binding<Bool> {
        Binding<Bool>(get: { store.music }, set: { store.setMusic($0) })
    }

    private var sleepText: String {
        if store.sleepAt.isEmpty { return L("не задано", "belgilanmagan") }
        return L("с \(store.sleepAt)", "\(store.sleepAt) dan")
    }

    /// Мишка привязан к устройству и сейчас на связи: команда дойдёт сразу.
    private var reachable: Bool { !store.deviceName.isEmpty && store.deviceOnline }

    /// Что сказать рядом с управлением, когда команда не дойдёт до Мишки сразу.
    var reachNote: String? {
        if store.demo {
            return store.registered
                ? L("Сервер не отвечает: сейчас Мишке ничего не отправляется.", "Server javob bermayapti: hozir Ayiqchaga hech narsa yuborilmaydi.")
                : L("Это пример: Мишке ничего не отправляется.", "Bu namuna: Ayiqchaga hech narsa yuborilmaydi.")
        }
        if store.controlLocal { return nil }
        if store.deviceName.isEmpty {
            return L("Мишка ещё не подключён к устройству ребёнка. Пауза, громкость и остальное сохранятся и начнут действовать, когда вы его подключите.",
                     "Ayiqcha hali bola qurilmasiga ulanmagan. Pauza, ovoz va boshqa sozlamalar saqlanadi va uni ulaganingizdan keyin ishlay boshlaydi.")
        }
        if !store.deviceOnline {
            return L("Мишка сейчас не на связи. Пауза, громкость и остальное дойдут до него, как только он выйдет на связь.",
                     "Ayiqcha hozir aloqada emas. Pauza, ovoz va boshqa sozlamalar u aloqaga chiqishi bilan yetib boradi.")
        }
        return nil
    }

    var endTitle: String {
        switch ended {
        case .local: return L("Пока только в приложении", "Hozircha faqat ilovada")
        case .sent where !reachable: return L("Команда отправлена", "Buyruq yuborildi")
        default: return L("Занятие закончено", "Mashg‘ulot tugadi")
        }
    }

    var endText: String {
        switch ended {
        case .local:
            return L("Сервер ещё не передаёт эту команду Мишке.", "Server bu buyruqni hali Ayiqchaga yetkazmaydi.")
        case .sent where store.deviceName.isEmpty:
            return L("Мишка ещё не подключён к устройству ребёнка, поэтому заканчивать пока нечего.", "Ayiqcha hali bola qurilmasiga ulanmagan, shuning uchun hozircha tugatadigan mashg‘ulot yo‘q.")
        case .sent where !store.deviceOnline:
            return L("Мишка сейчас не на связи. Он получит команду, как только выйдет на связь.", "Ayiqcha hozir aloqada emas. Aloqaga chiqishi bilan buyruqni oladi.")
        default:
            return L("Мишка попрощается с ребёнком. Незаконченные блоки вернутся в другой день.", "Ayiqcha bola bilan xayrlashadi. Tugallanmagan qismlar boshqa kuni qaytadi.")
        }
    }

    /// Демо или подписка — одной строкой; nil, если сервер этого не сказал.
    var accessLine: String? {
        guard let access = store.access else { return nil }
        if access.byPlan {
            guard let day = access.until, let until = store.untilText(day) else { return L("Активна", "Faol") }
            return L("Активна \(until)", "\(until) faol")
        }
        return access.free ? L("Нет, сейчас демо", "Yo‘q, hozir demo") : nil
    }

    var deviceLine: String {
        if store.deviceName.isEmpty { return L("Устройство не подключено", "Qurilma ulanmagan") }
        if !store.deviceOnline { return L("\(store.deviceTitle), сейчас не на связи", "\(store.deviceTitle), hozir aloqada emas") }
        return store.paused ? L("\(store.deviceTitle), на паузе", "\(store.deviceTitle), pauzada") : L("\(store.deviceTitle), на связи", "\(store.deviceTitle), aloqada")
    }

    var providerName: String {
        switch store.provider {
        case "apple": "Apple"
        case "google": "Google"
        case "telegram": "Telegram"
        case "email": L("Почта", "Pochta")
        default: L("Пример", "Namuna")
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
