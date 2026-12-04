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

/// Общая подложка экрана: белый фон, крупный заголовок, тихая строка «это пример».
struct Page<Content: View>: View {
    @EnvironmentObject var store: Store
    let title: String
    var lead: String? = nil
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 10) {
                if store.demo {
                    Label("Пример без сервера, изменения не сохраняются", systemImage: "wifi.slash")
                        .font(.text(13, .medium)).foregroundStyle(Ink.quiet)
                }
                Text(title).font(.heading()).foregroundStyle(Ink.ink).padding(.top, 4)
                if let lead { Text(lead).font(.text(16)).foregroundStyle(Ink.quiet) }
                content
            }
            .padding(.horizontal, 24).padding(.bottom, 40)
        }
        .scrollIndicators(.hidden)
        .background(Ink.bg.ignoresSafeArea())
        .toolbarBackground(Ink.bg, for: .navigationBar)
    }
}

struct WelcomeScreen: View {
    @EnvironmentObject var store: Store
    @State private var name = ""
    @State private var year = Calendar.current.component(.year, from: .now) - 3
    @State private var showServer = false
    private var thisYear: Int { Calendar.current.component(.year, from: .now) }
    private var ready: Bool { !name.trimmingCharacters(in: .whitespaces).isEmpty && !store.busy }

    var body: some View {
        Page(title: "Знакомство", lead: "Расскажите Мишке, с кем он будет заниматься.") {
            Caption(text: "Как Мишке звать ребёнка")
            LineField(placeholder: "Имя или прозвище", text: $name)

            Caption(text: "Год рождения")
            HStack {
                Text(String(year)).font(.digit(28)).foregroundStyle(Ink.ink)
                Spacer()
                Stepper("", value: $year, in: (thisYear - 7)...thisYear).labelsHidden()
            }

            Caption(text: "Язык занятий")
            Segments(items: [("ru", "Русский"), ("uz", "O‘zbekcha")], selected: store.lang) { store.lang = $0 }

            if let message = store.message { Text(message).font(.text(14, .medium)).foregroundStyle(Ink.red).padding(.top, 8) }

            PrimaryButton(title: store.busy ? "Мишка знакомится…" : "Познакомить с Мишкой", enabled: ready) {
                Task { await store.register(nickname: name.trimmingCharacters(in: .whitespaces), birthYear: year) }
            }
            .padding(.top, 32)

            Button("Посмотреть пример") { store.enterDemo() }
                .font(.text(15, .medium)).foregroundStyle(Ink.quiet)
                .frame(maxWidth: .infinity, minHeight: 44)
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { showServer = true } label: { Image(systemName: "gearshape").foregroundStyle(Ink.quiet).accessibilityLabel("Адрес сервера") } } }
        .sheet(isPresented: $showServer) { ServerSheet() }
    }
}

struct ServerSheet: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) var dismiss
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Адрес сервера").font(.heading(26)).foregroundStyle(Ink.ink)
            Text("Адрес Мака в домашней сети, например http://192.168.1.20:8080. Телефон и Мак должны быть в одной сети Wi‑Fi.")
                .font(.text(15)).foregroundStyle(Ink.quiet)
            TextField("http://…:8080", text: $store.server)
                .keyboardType(.URL).textInputAutocapitalization(.never).autocorrectionDisabled()
                .font(.text(18, .medium)).padding(.vertical, 10)
                .overlay(alignment: .bottom) { Rectangle().fill(Ink.line).frame(height: 1) }
            PrimaryButton(title: "Готово") { dismiss(); Task { await store.load() } }.padding(.top, 12)
            if store.registered {
                Button("Начать заново с другим ребёнком") { store.forget(); dismiss() }
                    .font(.text(15, .medium)).foregroundStyle(Ink.red).frame(maxWidth: .infinity, minHeight: 44)
            }
            Spacer()
        }
        .padding(24).background(Ink.bg.ignoresSafeArea())
        .presentationDetents([.medium])
    }
}

// MARK: Главный — чему и сколько учим

struct BuildScreen: View {
    @EnvironmentObject var store: Store
    @State private var showServer = false
    private let dayNames = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
    private let dayFull = ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]

    var currentPack: PackSummary? { store.packs.first { $0.slug == store.settings.packSlug } }
    var units: [PlanReport.Unit] { store.report?.units.filter { $0.inPlan } ?? [] }
    var known: Int { units.filter { $0.state == "KNOWN" }.count }
    var learningNow: String? {
        units.first { $0.state == "LEARNING" }.map { "Сейчас: " + store.title($0.titleRu, $0.titleUz).lowercased() }
    }

    var body: some View {
        Page(title: store.nickname.isEmpty ? "Мишка" : store.nickname) {
            NavigationLink { PacksScreen() } label: {
                VStack(alignment: .leading, spacing: 12) {
                    HStack(spacing: 14) {
                        PackGlyph(slug: store.settings.packSlug)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(currentPack.map { store.title($0.titleRu, $0.titleUz) } ?? "Цифры").font(.text(22, .semibold)).foregroundStyle(Ink.ink)
                            Text(learningNow ?? "Пакет, который учим").font(.text(14)).foregroundStyle(Ink.quiet)
                        }
                        Spacer()
                        Chevron()
                    }
                    if !units.isEmpty {
                        Progress(value: Double(known) / Double(units.count))
                        Text("Знает \(known) из \(units.count) тем").font(.text(13)).foregroundStyle(Ink.quiet)
                    }
                }
                .padding(18)
                .background(Ink.fill, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
            }
            .buttonStyle(.plain)
            .padding(.top, 14)

            Caption(text: "В день")
            Segments(items: [15, 30, 45].map { ($0, "\($0) мин") }, selected: store.settings.dailyMinutes) { m in
                change { $0.dailyMinutes = m }
            }

            Caption(text: "Занятий в день", trailing: "по \(store.sessionMinutes) мин")
            Segments(items: [(1, "1"), (2, "2"), (3, "3")], selected: store.settings.sessionsPerDay) { n in
                change { $0.sessionsPerDay = n; $0.startTimes = nil }
            }

            Caption(text: "Дни")
            HStack(spacing: 6) {
                ForEach(1...7, id: \.self) { d in
                    let on = store.settings.days.contains(d)
                    Button {
                        change { s in
                            if on { if s.days.count > 1 { s.days.removeAll { $0 == d } } } else { s.days = (s.days + [d]).sorted() }
                        }
                    } label: {
                        Text(dayNames[d - 1]).font(.text(14, .semibold))
                            .foregroundStyle(on ? .white : Ink.quiet)
                            .frame(maxWidth: .infinity).frame(height: 44)
                            .background(on ? Ink.ink : Ink.fill, in: Circle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(dayFull[d - 1]).accessibilityAddTraits(on ? .isSelected : [])
                }
            }

            if let message = store.message { Text(message).font(.text(14, .medium)).foregroundStyle(Ink.red).padding(.top, 8) }

            VStack(spacing: 0) {
                NavigationLink { WeekScreen() } label: { Row(title: "План на неделю", subtitle: weekLine) { Chevron() } }
                NavigationLink { ReportScreen() } label: { Row(title: "Что выучили", subtitle: reportLine) { Chevron() } }
            }
            .buttonStyle(.plain)
            .padding(.top, 22)
        }
        .toolbar { ToolbarItem(placement: .topBarTrailing) { Button { showServer = true } label: { Image(systemName: "gearshape").foregroundStyle(Ink.quiet).accessibilityLabel("Адрес сервера") } } }
        .sheet(isPresented: $showServer) { ServerSheet() }
        .refreshable { await store.load() }
    }

    var weekLine: String? {
        guard let w = store.report?.week else { return nil }
        return "Занятий: \(w.done) из \(w.total)"
    }
    var reportLine: String? { units.isEmpty ? nil : "Знает \(known) из \(units.count)" }

    private func change(_ edit: (inout PlanSettings) -> Void) {
        edit(&store.settings)
        Task { await store.saveSettings() }
    }
}

/// Значок пакета: буквы и цифры вместо картинок.
struct PackGlyph: View {
    let slug: String
    var size: CGFloat = 52
    var body: some View {
        Group {
            switch slug {
            case "numbers": Text("123")
            case "colors": HStack(spacing: 3) { ForEach([Ink.red, Ink.honey, Ink.green], id: \.self) { Circle().fill($0).frame(width: 9, height: 9) } }
            case "letters": Text("АБВ")
            default: Image(systemName: "sparkles")
            }
        }
        .font(.digit(16)).foregroundStyle(Ink.ink)
        .frame(width: size, height: size)
        .background(Ink.bg, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 14, style: .continuous).stroke(Ink.line, lineWidth: 1))
        .accessibilityHidden(true)
    }
}

// MARK: Пакеты

struct PacksScreen: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Page(title: "Пакеты", lead: "Мишка учит один пакет за раз.") {
            Caption(text: "Учим сейчас")
            ForEach(store.packs.filter { !$0.comingSoon }) { pack in
                let on = pack.slug == store.settings.packSlug
                Button { if !on { store.settings.packSlug = pack.slug; Task { await store.saveSettings() } } } label: {
                    HStack(spacing: 14) {
                        PackGlyph(slug: pack.slug)
                        VStack(alignment: .leading, spacing: 8) {
                            Text(store.title(pack.titleRu, pack.titleUz)).font(.text(18, .semibold)).foregroundStyle(Ink.ink)
                            if on, let units = store.report?.units.filter({ $0.inPlan }), !units.isEmpty {
                                let known = units.filter { $0.state == "KNOWN" }.count
                                Progress(value: Double(known) / Double(units.count))
                                Text("Знает \(known) из \(units.count) тем").font(.text(13)).foregroundStyle(Ink.quiet)
                            } else {
                                Text("Тем: \(pack.unitCount)").font(.text(14)).foregroundStyle(Ink.quiet)
                            }
                        }
                        Spacer(minLength: 8)
                        Image(systemName: on ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 22)).foregroundStyle(on ? Ink.ink : Ink.line)
                    }
                    .padding(.vertical, 14)
                    .overlay(alignment: .bottom) { Rectangle().fill(Ink.line).frame(height: 1) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }

            Caption(text: "Скоро")
            ForEach(store.packs.filter { $0.comingSoon }) { pack in
                let next = store.settings.nextPackSlug == pack.slug
                Button {
                    store.settings.nextPackSlug = next ? nil : pack.slug
                    Task { await store.saveSettings() }
                } label: {
                    HStack(spacing: 14) {
                        PackGlyph(slug: pack.slug).opacity(0.6)
                        VStack(alignment: .leading, spacing: 2) {
                            Text(store.title(pack.titleRu, pack.titleUz)).font(.text(18, .semibold)).foregroundStyle(Ink.ink)
                            Text(next ? "Следующий" : "Готовится").font(.text(14)).foregroundStyle(next ? Ink.ink : Ink.quiet)
                        }
                        Spacer(minLength: 8)
                        Image(systemName: next ? "bookmark.fill" : "bookmark")
                            .font(.system(size: 18)).foregroundStyle(next ? Ink.ink : Ink.line)
                    }
                    .padding(.vertical, 14)
                    .overlay(alignment: .bottom) { Rectangle().fill(Ink.line).frame(height: 1) }
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(next ? .isSelected : [])
            }
            Text("Отметьте, что учить дальше. Мишка начнёт, когда пакет будет готов.")
                .font(.text(13)).foregroundStyle(Ink.quiet).padding(.top, 6)
        }
    }
}

// MARK: План на неделю

struct WeekScreen: View {
    @EnvironmentObject var store: Store
    @State private var picked = 0
    private let dayNames = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]

    var body: some View {
        Page(title: "Неделя") {
            if let week = store.week {
                HStack(spacing: 4) {
                    ForEach(Array(week.days.enumerated()), id: \.offset) { i, day in
                        let on = i == picked
                        let rest = day.sessions.isEmpty
                        Button { picked = i } label: {
                            VStack(spacing: 6) {
                                Text(dayNames[(day.weekday - 1) % 7]).font(.text(13, .medium)).foregroundStyle(Ink.quiet)
                                Text(day.sessions.first?.unit.map { "\($0.position)" } ?? "–")
                                    .font(.digit(17)).foregroundStyle(on ? .white : rest ? Ink.quiet : Ink.ink)
                                    .frame(width: 40, height: 40)
                                    .background(on ? Ink.ink : .clear, in: Circle())
                            }
                            .frame(maxWidth: .infinity, minHeight: 64)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.top, 10)

                let day = week.days[min(picked, week.days.count - 1)]
                if day.sessions.isEmpty {
                    VStack(spacing: 6) {
                        Text("Выходной").font(.text(20, .semibold)).foregroundStyle(Ink.ink)
                        Text("Мишка отдыхает").font(.text(15)).foregroundStyle(Ink.quiet)
                    }
                    .frame(maxWidth: .infinity, minHeight: 160)
                }
                ForEach(day.sessions) { session in SessionCard(session: session) }
                if !day.sessions.isEmpty {
                    HStack(spacing: 14) {
                        Label("заменить", systemImage: "arrow.triangle.2.circlepath")
                        Label("убрать", systemImage: "xmark")
                    }
                    .font(.text(13)).foregroundStyle(Ink.quiet).padding(.top, 10)
                }
            } else {
                Text("Мишка собирает план…").font(.text(15)).foregroundStyle(Ink.quiet).padding(.top, 20)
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
        VStack(alignment: .leading, spacing: 0) {
            Caption(text: name, trailing: statusText)
            ForEach(session.blocks) { block in
                let gone = block.status == "REMOVED"
                HStack(spacing: 12) {
                    Circle().fill(gone ? Ink.line : Ink.kind(block.kind)).frame(width: 8, height: 8)
                        .accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Ink.kindName(block.kind) + (block.returning ? ", возвращается" : ""))
                            .font(.text(12, .medium)).foregroundStyle(Ink.quiet)
                        Text(store.title(block.titleRu, block.titleUz)).font(.text(16, .medium))
                            .foregroundStyle(gone ? Ink.quiet : Ink.ink).strikethrough(gone)
                    }
                    Spacer(minLength: 0)
                    if !locked {
                        if !gone && block.alternatives > 1 {
                            Button { Task { await store.edit(block: block, "swap") } } label: {
                                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 15, weight: .medium))
                                    .foregroundStyle(Ink.ink).frame(width: 40, height: 44)
                            }
                            .buttonStyle(.plain).accessibilityLabel("Заменить на похожее")
                        }
                        Button { Task { await store.edit(block: block, gone ? "restore" : "remove") } } label: {
                            Image(systemName: gone ? "arrow.uturn.backward" : "xmark").font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Ink.quiet).frame(width: 40, height: 44)
                        }
                        .buttonStyle(.plain).accessibilityLabel(gone ? "Вернуть блок" : "Убрать блок")
                    }
                }
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) { Rectangle().fill(Ink.line).frame(height: 1) }
            }
        }
    }
}

// MARK: Что выучили

struct ReportScreen: View {
    @EnvironmentObject var store: Store
    @State private var picked: Int?

    func stateName(_ s: String) -> String { s == "KNOWN" ? "знает" : s == "LEARNING" ? "учит" : "впереди" }

    var body: some View {
        Page(title: "Что выучили") {
            if let report = store.report {
                let units = report.units.filter { $0.inPlan }
                let known = units.filter { $0.state == "KNOWN" }.count
                let current = picked ?? units.first { $0.state == "LEARNING" }?.position ?? units.first?.position

                HStack(alignment: .firstTextBaseline, spacing: 6) {
                    Text("\(known)").font(.digit(56)).foregroundStyle(Ink.ink)
                    Text("из \(units.count) тем").font(.text(17)).foregroundStyle(Ink.quiet)
                }
                .padding(.top, 6)
                Progress(value: units.isEmpty ? 0 : Double(known) / Double(units.count))

                LazyVGrid(columns: Array(repeating: GridItem(.flexible(), spacing: 10), count: 5), spacing: 10) {
                    ForEach(units) { u in
                        let on = u.position == current
                        Button { picked = u.position } label: {
                            Text("\(u.position)").font(.digit(20))
                                .foregroundStyle(u.state == "KNOWN" || u.state == "LEARNING" ? Ink.ink : Ink.quiet)
                                .frame(width: 54, height: 54)
                                .background(u.state == "KNOWN" ? Ink.honey : Ink.fill, in: Circle())
                                .overlay(Circle().stroke(Ink.ink, lineWidth: on ? 2 : u.state == "LEARNING" ? 1 : 0))
                                .frame(maxWidth: .infinity)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(store.title(u.titleRu, u.titleUz) + ", " + stateName(u.state))
                        .accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.top, 22)

                HStack(spacing: 16) {
                    legend(Ink.honey, "знает", stroke: false)
                    legend(Ink.fill, "учит", stroke: true)
                    legend(Ink.fill, "впереди", stroke: false)
                }
                .padding(.top, 6)

                if let u = units.first(where: { $0.position == current }) {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(store.title(u.titleRu, u.titleUz)).font(.text(20, .semibold)).foregroundStyle(Ink.ink)
                        Text(detail(u)).font(.text(15)).foregroundStyle(Ink.quiet)
                    }
                    .padding(.top, 18)
                }

                Caption(text: "За неделю")
                Row(title: "Занятий: \(report.week.done) из \(report.week.total)",
                    subtitle: report.week.missed > 0 ? "Пропущено: \(report.week.missed)" : nil) { EmptyView() }

                if !report.returning.isEmpty {
                    Caption(text: "Вернётся")
                    ForEach(report.returning) { r in
                        Row(title: store.title(r.titleRu, r.titleUz), subtitle: Ink.kindName(r.kind)) {
                            Text(r.returnsOn.map { shortDate($0) } ?? "позже").font(.text(14)).foregroundStyle(Ink.quiet)
                        }
                    }
                }
            } else {
                Text("Пока нечего показать: занятий ещё не было.").font(.text(15)).foregroundStyle(Ink.quiet).padding(.top, 20)
            }
        }
        .refreshable { await store.load() }
    }

    func legend(_ color: Color, _ text: String, stroke: Bool) -> some View {
        HStack(spacing: 6) {
            Circle().fill(color).frame(width: 10, height: 10).overlay(Circle().stroke(Ink.ink, lineWidth: stroke ? 1 : 0))
            Text(text)
        }
        .font(.text(13)).foregroundStyle(Ink.quiet)
    }

    func detail(_ u: PlanReport.Unit) -> String {
        switch u.state {
        case "KNOWN": "Три проверки подряд верно. Мишка иногда повторяет эту тему в игре."
        case "LEARNING": "Верных проверок подряд: \(u.correctStreak) из 3. После трёх Мишка перейдёт к следующей теме."
        default: "Начнём, когда предыдущая тема станет увереннее."
        }
    }

    func shortDate(_ iso: String) -> String {
        let parts = iso.split(separator: "-")
        return parts.count == 3 ? "\(parts[2]).\(parts[1])" : iso
    }
}
