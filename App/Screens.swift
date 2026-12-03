import SwiftUI

struct RootView: View {
    @EnvironmentObject var store: Store
    var body: some View {
        NavigationStack {
            Group {
                if store.registered || store.demo { BuildScreen() } else { WelcomeScreen() }
            }
        }
        .tint(Ink.ink)
        .task { await store.load() }
    }
}

/// Общая подложка экрана: крафт, заголовок, полоска «это пример».
struct Page<Content: View>: View {
    @EnvironmentObject var store: Store
    let title: String
    var lead: String? = nil
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 14) {
                if store.demo {
                    Text("Сервер не отвечает — это пример, изменения не сохраняются.")
                        .font(.text(13, .semibold)).foregroundStyle(Ink.ink)
                        .padding(10).frame(maxWidth: .infinity, alignment: .leading).background(Ink.tape)
                }
                Text(title).font(.hand(32)).foregroundStyle(Ink.ink)
                if let lead { Text(lead).font(.text(15)).foregroundStyle(Ink.ink) }
                content
            }
            .padding(.horizontal, 20).padding(.bottom, 30)
        }
        .background(Ink.kraft.ignoresSafeArea())
        .toolbarBackground(Ink.kraft, for: .navigationBar)
    }
}

struct WelcomeScreen: View {
    @EnvironmentObject var store: Store
    @State private var name = ""
    @State private var year = Calendar.current.component(.year, from: .now) - 3
    @State private var showServer = false
    var body: some View {
        Page(title: "Тетрадь Мишки", lead: "Расскажите Мишке, с кем он будет заниматься.") {
            VStack(alignment: .leading, spacing: 12) {
                Text("Как Мишке звать ребёнка").font(.text(13, .semibold))
                TextField("Имя или прозвище", text: $name)
                    .font(.hand(22)).padding(12).background(.white).overlay(Rectangle().stroke(Ink.ink, lineWidth: 2))
                Text("Год рождения").font(.text(13, .semibold))
                Stepper(value: $year, in: (Calendar.current.component(.year, from: .now) - 7)...Calendar.current.component(.year, from: .now)) {
                    Text(String(year)).font(.hand(22))
                }
                Text("Язык занятий").font(.text(13, .semibold))
                HStack(spacing: 10) {
                    Sticker(text: "Русский", on: store.lang == "ru", fill: Ink.honey) { store.lang = "ru" }
                    Sticker(text: "O‘zbekcha", on: store.lang == "uz", fill: Ink.honey) { store.lang = "uz" }
                }
            }
            .foregroundStyle(Ink.ink).padding(16).paper(tilt: -0.6, tape: true)

            if let message = store.message { Text(message).font(.text(14, .semibold)).foregroundStyle(Ink.red) }

            Button {
                Task { await store.register(nickname: name.trimmingCharacters(in: .whitespaces), birthYear: year) }
            } label: {
                Text(store.busy ? "Мишка знакомится…" : "Познакомить с Мишкой").font(.hand(18)).foregroundStyle(.white)
                    .frame(maxWidth: .infinity, minHeight: 54).background(Ink.green)
            }
            .disabled(name.trimmingCharacters(in: .whitespaces).isEmpty || store.busy)
            .opacity(name.trimmingCharacters(in: .whitespaces).isEmpty ? 0.5 : 1)

            Button("Посмотреть пример без сервера") { store.enterDemo() }
                .font(.text(14, .bold)).underline().frame(minHeight: 44)
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { showServer = true } label: { Image(systemName: "gearshape").accessibilityLabel("Адрес сервера") } } }
        .sheet(isPresented: $showServer) { ServerSheet() }
    }
}

struct ServerSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Text("Адрес сервера").font(.hand(26))
            Text("Пока сервер работает на Маке. Впишите адрес Мака в домашней сети, например http://192.168.1.20:8080. Телефон и Мак должны быть в одной сети Wi‑Fi.").font(.text(14))
            TextField("http://…:8080", text: $store.server)
                .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                .font(.text(17, .semibold)).padding(12).background(.white).overlay(Rectangle().stroke(Ink.ink, lineWidth: 2))
            Button { dismiss(); Task { await store.load() } } label: {
                Text("Готово").font(.hand(18)).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 50).background(Ink.green)
            }
            if store.registered {
                Button("Начать заново с другим ребёнком") { store.forget(); dismiss() }
                    .font(.text(14, .bold)).underline().frame(minHeight: 44)
            }
            Spacer()
        }
        .foregroundStyle(Ink.ink).padding(20).background(Ink.kraft.ignoresSafeArea())
        .presentationDetents([.medium])
    }
}

// MARK: Конструктор 1 — чему учим

struct BuildScreen: View {
    @EnvironmentObject var store: Store
    @State private var showServer = false
    private let dayNames = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
    private let dayFull = ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]

    var currentPack: PackSummary? { store.packs.first { $0.slug == store.settings.packSlug } }
    var learning: String {
        guard let units = store.report?.units else { return "" }
        let known = units.filter { $0.state == "KNOWN" }.count
        let now = units.first { $0.state == "LEARNING" }
        let nowText = now.map { "учит: " + store.title($0.titleRu, $0.titleUz).lowercased() } ?? ""
        return known == 0 ? nowText : "знает тем: \(known)" + (nowText.isEmpty ? "" : ", " + nowText)
    }

    var body: some View {
        Page(title: "Конструктор Мишки", lead: "Вы выбираете, чему учить. Занятия Мишка строит сам.") {
            NavigationLink { PacksScreen() } label: {
                HStack(spacing: 14) {
                    PackGlyph(slug: store.settings.packSlug, size: 30)
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Сейчас учим").font(.text(13, .semibold))
                        Text(currentPack.map { store.title($0.titleRu, $0.titleUz) } ?? "Цифры").font(.hand(24))
                        if !learning.isEmpty { Text(learning).font(.text(13, .semibold)) }
                    }
                    Spacer()
                    Text("другой пакет").font(.text(13, .bold)).underline()
                }
                .foregroundStyle(Ink.ink).padding(16).paper(tilt: -0.8, tape: true)
            }
            .padding(.top, 6)

            Text("Сколько в день").font(.hand(20)).foregroundStyle(Ink.ink)
            HStack(spacing: 10) {
                ForEach([15, 30, 45], id: \.self) { m in
                    let on = store.settings.dailyMinutes == m
                    Button { change { $0.dailyMinutes = m } } label: {
                        VStack(spacing: 6) { Jar(fill: Double(m) / 45); Text("\(m) мин").font(.hand(17)) }
                            .foregroundStyle(Ink.ink).frame(maxWidth: .infinity, minHeight: 88)
                            .background(on ? Ink.paper : Ink.card, in: Cut())
                            .overlay(Cut().stroke(on ? Ink.ink : .clear, lineWidth: 2.5))
                    }
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }

            HStack(alignment: .firstTextBaseline) {
                Text("Делим на занятия").font(.hand(20))
                Spacer()
                Text("по \(store.sessionMinutes) мин").font(.text(14, .bold))
            }
            .foregroundStyle(Ink.ink)
            HStack(spacing: 10) {
                ForEach(Array(["одно", "два", "три"].enumerated()), id: \.offset) { i, name in
                    Sticker(text: name, on: store.settings.sessionsPerDay == i + 1, fill: Ink.honey) { change { $0.sessionsPerDay = i + 1; $0.startTimes = nil } }
                }
            }

            Text("В какие дни").font(.hand(20)).foregroundStyle(Ink.ink)
            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { d in
                    let on = store.settings.days.contains(d)
                    Button {
                        change { s in
                            if on { if s.days.count > 1 { s.days.removeAll { $0 == d } } } else { s.days = (s.days + [d]).sorted() }
                        }
                    } label: {
                        Text(dayNames[d - 1]).font(.hand(15)).foregroundStyle(Ink.ink)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(on ? Ink.paper : Ink.card, in: Circle())
                            .overlay(Circle().stroke(on ? Ink.ink : .clear, lineWidth: 2.5))
                    }
                    .accessibilityLabel(dayFull[d - 1]).accessibilityAddTraits(on ? .isSelected : [])
                }
            }

            if let message = store.message { Text(message).font(.text(14, .semibold)).foregroundStyle(Ink.red) }

            HStack(spacing: 10) {
                NavigationLink { WeekScreen() } label: {
                    Text("План на неделю").font(.hand(17)).foregroundStyle(.white).frame(maxWidth: .infinity, minHeight: 54).background(Ink.green)
                }
                NavigationLink { ReportScreen() } label: {
                    Text("Что выучили").font(.hand(17)).foregroundStyle(Ink.ink).frame(maxWidth: .infinity, minHeight: 54).background(Ink.paper)
                }
            }
            .padding(.top, 8)
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { showServer = true } label: { Image(systemName: "gearshape").accessibilityLabel("Адрес сервера") } } }
        .sheet(isPresented: $showServer) { ServerSheet() }
        .refreshable { await store.load() }
    }

    private func change(_ edit: (inout PlanSettings) -> Void) {
        edit(&store.settings)
        Task { await store.saveSettings() }
    }
}

/// Значок пакета: буквы и цифры вместо картинок.
struct PackGlyph: View {
    let slug: String
    var size: CGFloat = 30
    var body: some View {
        Group {
            switch slug {
            case "numbers": HStack(spacing: 2) { Text("1").foregroundStyle(Ink.red); Text("2").foregroundStyle(Ink.green); Text("3").foregroundStyle(Ink.ink) }
            case "colors": HStack(spacing: 3) { ForEach([Ink.red, Ink.honey, Ink.green], id: \.self) { Circle().fill($0).frame(width: size * 0.6, height: size * 0.6) } }
            case "letters": Text("А Б В").foregroundStyle(Ink.green)
            default: Text("сам!").foregroundStyle(Ink.ink)
            }
        }
        .font(.hand(size)).frame(width: 84, alignment: .leading).accessibilityHidden(true)
    }
}

// MARK: Конструктор 2 — пакеты

struct PacksScreen: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Page(title: "Пакеты", lead: "Один пакет Мишка учит с ребёнком, остальные ждут своей очереди.") {
            ForEach(store.packs.filter { !$0.comingSoon }) { pack in
                let on = pack.slug == store.settings.packSlug
                Button { if !on { store.settings.packSlug = pack.slug; Task { await store.saveSettings() } } } label: {
                    VStack(alignment: .leading, spacing: 10) {
                        HStack(spacing: 14) {
                            PackGlyph(slug: pack.slug, size: 32)
                            VStack(alignment: .leading) {
                                Text(store.title(pack.titleRu, pack.titleUz)).font(.hand(26))
                                Text("тем: \(pack.unitCount)").font(.text(13, .semibold))
                            }
                            Spacer()
                            if on { Text("учим").font(.hand(14)).foregroundStyle(.white).padding(.horizontal, 10).frame(height: 30).background(Ink.green) }
                        }
                        if on, let units = store.report?.units {
                            HStack(spacing: 5) {
                                ForEach(units) { u in
                                    Text("\(u.position)").font(.hand(13))
                                        .frame(maxWidth: .infinity, minHeight: 28)
                                        .background(u.state == "KNOWN" ? Ink.honey : u.state == "LEARNING" ? .white : Ink.card, in: RoundedRectangle(cornerRadius: 8))
                                        .overlay(RoundedRectangle(cornerRadius: 8).stroke(Ink.ink, lineWidth: 2))
                                        .opacity(u.inPlan ? 1 : 0.4)
                                }
                            }
                            .accessibilityElement().accessibilityLabel("Выучено тем: \(units.filter { $0.state == "KNOWN" }.count) из \(units.count)")
                        }
                    }
                    .foregroundStyle(Ink.ink).padding(16).paper(tilt: -0.6, tape: true)
                    .overlay(Rectangle().stroke(on ? Ink.ink : .clear, lineWidth: 2.5).rotationEffect(.degrees(-0.6)))
                }
                .padding(.top, 8)
            }

            Text("Ждут очереди").font(.hand(20)).foregroundStyle(Ink.ink).padding(.top, 6)
            ForEach(store.packs.filter { $0.comingSoon }) { pack in
                let next = store.settings.nextPackSlug == pack.slug
                Button {
                    store.settings.nextPackSlug = next ? nil : pack.slug
                    Task { await store.saveSettings() }
                } label: {
                    HStack(spacing: 14) {
                        PackGlyph(slug: pack.slug, size: 26)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.title(pack.titleRu, pack.titleUz)).font(.hand(22))
                            Text("готовится").font(.text(13, .semibold))
                        }
                        Spacer()
                        if next { Text("следующий").font(.text(13, .bold)) }
                    }
                    .foregroundStyle(Ink.ink).padding(14).frame(minHeight: 76)
                    .background(Ink.card).overlay(Rectangle().stroke(next ? Ink.ink : .clear, lineWidth: 2.5))
                }
                .accessibilityAddTraits(next ? .isSelected : [])
            }
            Text("Отметьте, что учить дальше. Мишка начнёт, когда пакет будет готов и текущий закончится.")
                .font(.text(13, .semibold)).foregroundStyle(Ink.ink)
        }
    }
}

// MARK: Конструктор 3 — план на неделю

struct WeekScreen: View {
    @EnvironmentObject var store: Store
    @State private var picked = 0
    private let dayNames = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    var body: some View {
        Page(title: "Неделя: " + store.nickname) {
            if let week = store.week {
                HStack(spacing: 6) {
                    ForEach(Array(week.days.enumerated()), id: \.offset) { i, day in
                        Button { picked = i } label: {
                            VStack(spacing: 2) {
                                Text(dayNames[(day.weekday - 1) % 7]).font(.hand(15))
                                Text(day.sessions.first?.unit.map { "\($0.position)" } ?? "–").font(.hand(15))
                            }
                            .foregroundStyle(Ink.ink).frame(maxWidth: .infinity, minHeight: 52)
                            .background(i == picked ? Ink.paper : Ink.card, in: Cut())
                            .overlay(Cut().stroke(i == picked ? Ink.ink : .clear, lineWidth: 2.5))
                        }
                        .accessibilityAddTraits(i == picked ? .isSelected : [])
                    }
                }
                let day = week.days[min(picked, week.days.count - 1)]
                if day.sessions.isEmpty {
                    VStack(alignment: .leading, spacing: 6) {
                        Text("Выходной").font(.hand(24))
                        Text("В этот день занятий нет. Мишка отдыхает.").font(.text(15))
                    }
                    .foregroundStyle(Ink.ink).padding(18).frame(maxWidth: .infinity, alignment: .leading).paper(tilt: -0.6)
                    .padding(.top, 8)
                }
                ForEach(day.sessions) { session in SessionCard(session: session) }
                Text("План Мишка собрал сам. «Другое» меняет блок на похожий, крестик убирает его из этого дня.")
                    .font(.text(13, .semibold)).foregroundStyle(Ink.ink)
            } else {
                Text("Мишка ещё собирает план…").font(.text(15)).foregroundStyle(Ink.ink)
            }
        }
        .refreshable { await store.load() }
    }
}

struct SessionCard: View {
    @EnvironmentObject var store: Store
    let session: SessionView
    var name: String { session.slot == 1 ? "Первое занятие" : session.slot == 2 ? "Второе занятие" : "Третье занятие" }
    var locked: Bool { session.status == "DONE" || session.status == "MISSED" || session.status == "STARTED" }
    var statusText: String {
        switch session.status {
        case "DONE": "прошло"
        case "MISSED": "пропущено"
        case "STARTED": "идёт"
        default: [session.startTime, "\(session.plannedMinutes) мин"].compactMap { $0 }.joined(separator: ", ")
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack { Text(name).font(.hand(20)); Spacer(); Text(statusText).font(.text(14, .semibold)) }
                .frame(minHeight: 40)
            ForEach(session.blocks) { block in
                let gone = block.status == "REMOVED"
                HStack(spacing: 8) {
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Ink.kindName(block.kind) + (block.returning ? " · возвращается" : "")).font(.text(12, .semibold))
                        Text(store.title(block.titleRu, block.titleUz)).font(.hand(16)).strikethrough(gone)
                    }
                    .opacity(gone ? 0.55 : 1)
                    Spacer(minLength: 0)
                    if !locked {
                        if !gone && block.alternatives > 1 {
                            Button("другое") { Task { await store.edit(block: block, "swap") } }
                                .font(.text(13, .bold)).underline().frame(minHeight: 44)
                        }
                        Button { Task { await store.edit(block: block, gone ? "restore" : "remove") } } label: {
                            Image(systemName: gone ? "plus" : "xmark").font(.system(size: 15, weight: .heavy)).frame(width: 44, height: 44)
                        }
                        .accessibilityLabel(gone ? "Вернуть блок" : "Убрать блок")
                    }
                }
                .padding(.leading, 10).frame(minHeight: 52)
                .background(gone ? Color.clear : .white)
                .overlay(alignment: .leading) { Rectangle().fill(gone ? Ink.card : Ink.kind(block.kind)).frame(width: 8) }
            }
        }
        .foregroundStyle(Ink.ink).padding(12).paper(tilt: session.slot % 2 == 1 ? -0.5 : 0.5)
        .padding(.top, 6)
    }
}

// MARK: Конструктор 4 — что выучили

struct ReportScreen: View {
    @EnvironmentObject var store: Store
    @State private var picked: Int?

    func stateName(_ s: String) -> String { s == "KNOWN" ? "знает" : s == "LEARNING" ? "учит" : "впереди" }

    var body: some View {
        Page(title: "Что выучили: " + store.nickname) {
            if let report = store.report {
                let units = report.units.filter { $0.inPlan }
                let current = picked ?? units.first { $0.state == "LEARNING" }?.position ?? units.first?.position
                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 8), count: 5), spacing: 8) {
                    ForEach(units) { u in
                        let on = u.position == current
                        let fill = u.state == "KNOWN" ? Ink.honey : u.state == "LEARNING" ? Ink.paper : Ink.card
                        Button { picked = u.position } label: {
                            VStack(spacing: 4) {
                                Text("\(u.position)").font(.hand(30))
                                Text(stateName(u.state)).font(.text(11, .bold))
                            }
                            .foregroundStyle(Ink.ink).frame(maxWidth: .infinity, minHeight: 76)
                            .background(fill, in: Cut()).overlay(Cut().stroke(on ? Ink.ink : .clear, lineWidth: 2.5))
                        }
                        .accessibilityLabel(store.title(u.titleRu, u.titleUz) + ", " + stateName(u.state))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                if let u = units.first(where: { $0.position == current }) {
                    VStack(alignment: .leading, spacing: 8) {
                        Text(store.title(u.titleRu, u.titleUz) + ": " + stateName(u.state)).font(.hand(24))
                        Text(detail(u)).font(.text(15))
                    }
                    .foregroundStyle(Ink.ink).padding(16).frame(maxWidth: .infinity, alignment: .leading).paper(tilt: -0.6, tape: true)
                    .padding(.top, 8)
                }
                HStack(alignment: .firstTextBaseline) {
                    Text("За неделю").font(.hand(20)); Spacer()
                    Text("занятий: \(report.week.done) из \(report.week.total)").font(.text(13, .semibold))
                }
                .foregroundStyle(Ink.ink).padding(.top, 6)
                if report.week.missed > 0 {
                    Text("пропущено занятий: \(report.week.missed)").font(.text(14, .semibold)).foregroundStyle(Ink.ink)
                }
                if !report.returning.isEmpty {
                    Text("Пропустил").font(.hand(20)).foregroundStyle(Ink.ink)
                    ForEach(report.returning) { r in
                        HStack {
                            Text(Ink.kindName(r.kind) + ": " + store.title(r.titleRu, r.titleUz)).font(.text(14, .semibold))
                            Spacer()
                            Text(r.returnsOn.map { "вернётся " + shortDate($0) } ?? "вернётся позже").font(.text(13, .bold))
                        }
                        .foregroundStyle(Ink.ink).padding(.horizontal, 12).frame(minHeight: 44).background(Ink.card)
                    }
                }
            } else {
                Text("Пока нечего показать: занятий ещё не было.").font(.text(15)).foregroundStyle(Ink.ink)
            }
        }
        .refreshable { await store.load() }
    }

    func detail(_ u: PlanReport.Unit) -> String {
        switch u.state {
        case "KNOWN": "Три проверки подряд прошли верно. Мишка иногда повторяет эту тему в игре."
        case "LEARNING": "Верных проверок подряд: \(u.correctStreak) из 3. Когда будет три, Мишка перейдёт к следующей теме."
        default: "Начнём, когда предыдущая тема станет увереннее."
        }
    }

    func shortDate(_ iso: String) -> String {
        let parts = iso.split(separator: "-")
        return parts.count == 3 ? "\(parts[2]).\(parts[1])" : iso
    }
}
