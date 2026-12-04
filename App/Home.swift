import SwiftUI

extension Store {
    /// Сегодняшний день в плане недели (пн = 1).
    var todayIndex: Int? {
        guard let w = week else { return nil }
        let wd = (Calendar.current.component(.weekday, from: .now) + 5) % 7 + 1
        return w.days.firstIndex { $0.weekday == wd }
    }
    var planUnits: [PlanReport.Unit] { report?.units.filter { $0.inPlan } ?? [] }
    var knownCount: Int { planUnits.filter { $0.state == "KNOWN" }.count }
    var learning: PlanReport.Unit? { planUnits.first { $0.state == "LEARNING" } }
    var currentPack: PackSummary? { packs.first { $0.slug == settings.packSlug } }
}

private let dayShort = ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
private let dayFull = ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]
private let months = ["января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря"]

// MARK: Сегодня

struct TodayScreen: View {
    @EnvironmentObject var store: Store

    var today: WeekView.Day? { store.todayIndex.flatMap { store.week?.days[$0] } }
    var tomorrow: WeekView.Day? {
        guard let i = store.todayIndex, let w = store.week, i + 1 < w.days.count else { return nil }
        return w.days[i + 1]
    }
    var done: Int { today?.sessions.filter { $0.status == "DONE" }.count ?? 0 }
    var total: Int { today?.sessions.count ?? 0 }
    var minutes: Int { today?.sessions.filter { $0.status == "DONE" }.reduce(0) { $0 + $1.plannedMinutes } ?? 0 }
    var dateLine: String {
        let c = Calendar.current, now = Date.now
        let wd = (c.component(.weekday, from: now) + 5) % 7
        return "\(dayFull[wd]), \(c.component(.day, from: now)) \(months[c.component(.month, from: now) - 1])"
    }

    /// Слова Мишки. Настоящий итог от ИИ придёт с сервера; без него — простая сводка.
    var note: (head: String, text: String, ai: Bool) {
        if store.demo && store.aiMode {
            return ("Впервые сам посчитал до трёх!", "С двойкой пока путается, завтра повторим в игре.", true)
        }
        let learn = store.learning.map { "Сейчас учим: " + store.title($0.titleRu, $0.titleUz).lowercased() + "." } ?? ""
        if total == 0 { return ("Сегодня выходной", "Мишка отдыхает и ждёт завтра.", false) }
        if done == total { return ("Все занятия на сегодня пройдены!", learn, false) }
        return ("Сегодня \(done) из \(total)", learn, false)
    }

    var body: some View {
        Screen {
            HStack {
                Text(dateLine).font(.golos(15)).foregroundStyle(Ink.muted)
                Spacer()
                GearLink().padding(.trailing, -8)
            }
            Text(store.nickname.isEmpty ? "Сегодня" : "\(store.nickname) сегодня")
                .font(.golos(32, .heavy)).foregroundStyle(Ink.ink).padding(.top, 2)

            // Записка от Мишки
            ZStack(alignment: .bottomTrailing) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(note.head).font(.golos(21, .bold)).foregroundStyle(Ink.ink).fixedSize(horizontal: false, vertical: true)
                    if !note.text.isEmpty {
                        Text(note.text).font(.golos(14)).foregroundStyle(Ink.ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
                    }
                    HStack(spacing: 6) {
                        Text(store.aiMode ? "Мишка, 20:00" : "Мишка").font(.golos(13)).foregroundStyle(Ink.muted)
                        if note.ai { AITag() }
                    }
                    .padding(.top, 12)
                }
                .padding(.vertical, 22).padding(.leading, 20).padding(.trailing, 124)
                .frame(maxWidth: .infinity, minHeight: 200, alignment: .topLeading)

                Picture(name: "bear_head").scaledToFit().frame(width: 136)
                    .accessibilityHidden(true)
            }
            .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Ink.sky))
            .clipShape(RoundedRectangle(cornerRadius: 28, style: .continuous))
            .padding(.top, 28)

            // Цифры дня
            HStack(spacing: 0) {
                fact("\(done)", total > 0 ? "занятия из \(total)" : "занятий")
                Rectangle().fill(Ink.line).frame(width: 1)
                fact("\(minutes)", "минут").padding(.leading, 12)
                Rectangle().fill(Ink.line).frame(width: 1)
                fact(store.learning.map { "\($0.position)" } ?? "–", "учим сейчас").padding(.leading, 12)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 22)

            MoodCard(points: store.mood, name: store.nickname).padding(.top, 22)

            // Завтра
            SectionTitle(text: "Завтра", trailing: store.aiMode ? "Мишка уже приготовил" : nil)
            if let sessions = tomorrow?.sessions, !sessions.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(sessions.enumerated()), id: \.element.id) { i, s in
                        HStack(alignment: .top, spacing: 12) {
                            Circle().fill(i == 0 ? Ink.honey : Ink.paper)
                                .overlay(Circle().stroke(i == 0 ? Ink.honey : Ink.scarf, lineWidth: 2))
                                .frame(width: 12, height: 12).padding(.top, 5)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.startTime ?? "\(s.slot)-е занятие").font(.golos(14)).foregroundStyle(Ink.muted)
                                Text(mainTitle(s)).font(.golos(17, .semibold)).foregroundStyle(Ink.ink)
                            }
                        }
                    }
                }
                .padding(.top, 10)
            } else {
                Text("Выходной: Мишка отдыхает.").font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 8)
            }
        }
        .refreshable { await store.load() }
    }

    func fact(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.golos(30, .bold)).foregroundStyle(Ink.ink)
            Text(label).font(.golos(13)).foregroundStyle(Ink.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func mainTitle(_ s: SessionView) -> String {
        let b = s.blocks.first { $0.kind == "LESSON" || $0.kind == "GAME" } ?? s.blocks.first
        return b.map { store.title($0.titleRu, $0.titleUz) } ?? "Занятие"
    }
}

// MARK: План

struct PlanScreen: View {
    @EnvironmentObject var store: Store

    var body: some View {
        Screen {
            Header(title: "План")

            Toggle(isOn: $store.aiMode) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text("Пусть Мишка решает").font(.golos(17, .semibold)).foregroundStyle(Ink.ink)
                        AITag()
                    }
                    Text(store.aiMode ? "Мишка сам меняет план и пишет итоги" : "Выключено: план ведёте вы")
                        .font(.golos(14)).foregroundStyle(Ink.muted)
                }
            }
            .toggleStyle(InkToggleStyle())
            .padding(.vertical, 14)
            .overlay(alignment: .top) { Hairline() }
            .overlay(alignment: .bottom) { Hairline() }
            .padding(.top, 14)

            SectionTitle(text: "Учим сейчас")
            NavigationLink { ProgressScreen(pushed: true) } label: {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(store.currentPack.map { store.title($0.titleRu, $0.titleUz) } ?? "Цифры")
                            .font(.golos(22, .bold)).foregroundStyle(Ink.ink)
                        Spacer()
                        if !store.planUnits.isEmpty {
                            Text("\(store.knownCount) из \(store.planUnits.count) уже знает").font(.golos(14, .semibold)).foregroundStyle(Ink.honeyDeep)
                        }
                    }
                    HStack(spacing: 0) {
                        ForEach(store.planUnits) { u in
                            Text("\(u.position)").font(.golos(15, .bold))
                                .foregroundStyle(u.state == "AHEAD" ? Ink.muted : Ink.ink)
                                .frame(width: 30, height: 30)
                                .background(Circle().fill(u.state == "KNOWN" ? Ink.honey : Color.clear))
                                .overlay(Circle().stroke(Ink.ink, lineWidth: u.state == "LEARNING" ? 2 : 0))
                                .frame(maxWidth: .infinity)
                        }
                    }
                }
                .padding(18)
                .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Ink.honeySoft))
            }
            .buttonStyle(.plain)
            .padding(.top, 10)

            NavigationLink { PacksScreen() } label: {
                Text("Сменить пакет").font(.golos(15, .semibold)).foregroundStyle(Ink.blue).frame(minHeight: 40)
            }

            SectionTitle(text: "Сколько в день").padding(.top, -6)
            Chips(items: [15, 30, 45].map { ($0, "\($0) мин") }, selected: store.settings.dailyMinutes) { m in
                change { $0.dailyMinutes = m }
            }

            SectionTitle(text: "Занятий в день", trailing: "по \(store.sessionMinutes) минут")
            Chips(items: [(1, "одно"), (2, "два"), (3, "три")], selected: store.settings.sessionsPerDay) { n in
                change { $0.sessionsPerDay = n; $0.startTimes = nil }
            }

            SectionTitle(text: "Дни")
            HStack(spacing: 5) {
                ForEach(1...7, id: \.self) { d in
                    let on = store.settings.days.contains(d)
                    Button {
                        change { s in
                            if on { if s.days.count > 1 { s.days.removeAll { $0 == d } } } else { s.days = (s.days + [d]).sorted() }
                        }
                    } label: {
                        Text(dayShort[d - 1]).font(.golos(14, .semibold))
                            .foregroundStyle(on ? Ink.paper : Ink.muted)
                            .frame(maxWidth: .infinity, minHeight: 44)
                            .background(RoundedRectangle(cornerRadius: 12).fill(on ? Ink.ink : Color.clear))
                            .overlay(RoundedRectangle(cornerRadius: 12).stroke(on ? Ink.ink : Ink.line, lineWidth: 1.5))
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(dayFull[d - 1]).accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.top, 10)

            if let message = store.message {
                Text(message).font(.golos(14, .medium)).foregroundStyle(Ink.red).padding(.top, 10)
            }

            NavigationLink { WeekScreen() } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Неделя по дням").font(.golos(17, .semibold)).foregroundStyle(Ink.ink)
                        Text("Что именно будет в каждом занятии").font(.golos(14)).foregroundStyle(Ink.muted)
                    }
                    Spacer()
                    Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.muted)
                }
                .frame(minHeight: 60)
                .overlay(alignment: .top) { Hairline() }
            }
            .buttonStyle(.plain)
            .padding(.top, 22)
        }
        .refreshable { await store.load() }
    }

    private func change(_ edit: (inout PlanSettings) -> Void) {
        edit(&store.settings)
        Task { await store.saveSettings() }
    }
}

// MARK: Неделя

struct WeekScreen: View {
    @EnvironmentObject var store: Store
    @State private var picked: Int?

    var body: some View {
        Screen(back: true) {
            Text("Неделя").font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
            if let week = store.week {
                let sel = min(picked ?? store.todayIndex ?? 0, max(0, week.days.count - 1))
                HStack(spacing: 2) {
                    ForEach(Array(week.days.enumerated()), id: \.offset) { i, day in
                        let on = i == sel
                        Button { picked = i } label: {
                            VStack(spacing: 6) {
                                Text(dayShort[(day.weekday - 1) % 7]).font(.golos(12, .semibold)).foregroundStyle(Ink.muted)
                                Text(day.sessions.first?.unit.map { "\($0.position)" } ?? "–")
                                    .font(.golos(16, .bold))
                                    .foregroundStyle(on ? Ink.paper : day.sessions.isEmpty ? Ink.muted : Ink.ink)
                                    .frame(width: 38, height: 38)
                                    .background(Circle().fill(on ? Ink.ink : Color.clear))
                            }
                            .frame(maxWidth: .infinity, minHeight: 64)
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel(dayFull[(day.weekday - 1) % 7]).accessibilityAddTraits(on ? .isSelected : [])
                    }
                }
                .padding(.top, 14)

                let day = week.days[sel]
                if day.sessions.isEmpty {
                    VStack(spacing: 6) {
                        Text("Выходной").font(.golos(20, .bold)).foregroundStyle(Ink.ink)
                        Text("Мишка отдыхает").font(.golos(15)).foregroundStyle(Ink.muted)
                    }
                    .frame(maxWidth: .infinity, minHeight: 160)
                }
                ForEach(day.sessions) { s in SessionBlock(session: s) }
            } else {
                Text("Мишка собирает план…").font(.golos(15)).foregroundStyle(Ink.muted).padding(.top, 20)
            }
        }
        .refreshable { await store.load() }
    }
}

struct SessionBlock: View {
    @EnvironmentObject var store: Store
    let session: SessionView
    var name: String { ["Первое", "Второе", "Третье"][min(2, max(0, session.slot - 1))] + " занятие" }
    var locked: Bool { ["DONE", "MISSED", "STARTED"].contains(session.status) }
    var status: String {
        switch session.status {
        case "DONE": "прошло"
        case "MISSED": "пропущено"
        case "STARTED": "идёт"
        default: [session.startTime, "\(session.plannedMinutes) мин"].compactMap { $0 }.joined(separator: ", ")
        }
    }
    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: name, trailing: status)
            ForEach(session.blocks) { b in
                let gone = b.status == "REMOVED"
                HStack(spacing: 12) {
                    Circle().fill(gone ? Ink.line : Ink.kind(b.kind)).frame(width: 8, height: 8).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(Ink.kindName(b.kind) + (b.returning ? ", возвращается" : "")).font(.golos(12, .medium)).foregroundStyle(Ink.muted)
                        Text(store.title(b.titleRu, b.titleUz)).font(.golos(15, .semibold))
                            .foregroundStyle(gone ? Ink.muted : Ink.ink).strikethrough(gone)
                    }
                    Spacer(minLength: 0)
                    if !locked {
                        if !gone && b.alternatives > 1 {
                            Button { Task { await store.edit(block: b, "swap") } } label: {
                                Image(systemName: "arrow.triangle.2.circlepath").font(.system(size: 16, weight: .medium))
                                    .foregroundStyle(Ink.ink).frame(width: 40, height: 44)
                            }
                            .buttonStyle(.plain).accessibilityLabel("Заменить на похожее")
                        }
                        Button { Task { await store.edit(block: b, gone ? "restore" : "remove") } } label: {
                            Image(systemName: gone ? "arrow.uturn.backward" : "xmark").font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Ink.muted).frame(width: 36, height: 44)
                        }
                        .buttonStyle(.plain).accessibilityLabel(gone ? "Вернуть" : "Убрать")
                    }
                }
                .padding(.vertical, 8)
                .overlay(alignment: .bottom) { Hairline() }
            }
        }
    }
}

// MARK: Пакеты

struct PacksScreen: View {
    @EnvironmentObject var store: Store
    var body: some View {
        Screen(back: true) {
            Text("Пакеты").font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
            Text("Мишка учит один пакет за раз.").font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 6)
            SectionTitle(text: "Учим сейчас")
            ForEach(store.packs.filter { !$0.comingSoon }) { p in
                let on = p.slug == store.settings.packSlug
                Button { if !on { store.settings.packSlug = p.slug; Task { await store.saveSettings() } } } label: {
                    packRow(p, sub: on && !store.planUnits.isEmpty ? "Знает \(store.knownCount) из \(store.planUnits.count)" : "Тем: \(p.unitCount)") {
                        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22)).foregroundStyle(on ? Ink.ink : Ink.line)
                    }
                }
                .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
            SectionTitle(text: "Скоро")
            ForEach(store.packs.filter { $0.comingSoon }) { p in
                let next = store.settings.nextPackSlug == p.slug
                Button {
                    store.settings.nextPackSlug = next ? nil : p.slug
                    Task { await store.saveSettings() }
                } label: {
                    packRow(p, sub: next ? "Следующий" : "Готовится") {
                        Image(systemName: next ? "bookmark.fill" : "bookmark").font(.system(size: 18)).foregroundStyle(next ? Ink.honeyDeep : Ink.line)
                    }
                }
                .buttonStyle(.plain).accessibilityAddTraits(next ? .isSelected : [])
            }
            Text("Отметьте, что учить дальше. Мишка начнёт, когда текущий пакет закончится.")
                .font(.golos(13)).foregroundStyle(Ink.muted).padding(.top, 12)
        }
    }

    func packRow<T: View>(_ p: PackSummary, sub: String, @ViewBuilder trailing: () -> T) -> some View {
        HStack(spacing: 14) {
            PackGlyph(slug: p.slug)
            VStack(alignment: .leading, spacing: 2) {
                Text(store.title(p.titleRu, p.titleUz)).font(.golos(17, .bold)).foregroundStyle(Ink.ink)
                Text(sub).font(.golos(13)).foregroundStyle(Ink.muted)
            }
            Spacer(minLength: 8)
            trailing()
        }
        .frame(minHeight: 72)
        .overlay(alignment: .bottom) { Hairline() }
        .contentShape(Rectangle())
    }
}

struct PackGlyph: View {
    let slug: String
    var body: some View {
        Group {
            switch slug {
            case "numbers": Text("123").font(.golos(15, .bold))
            case "colors": HStack(spacing: 3) { ForEach([Ink.red, Ink.honey, Ink.green], id: \.self) { Circle().fill($0).frame(width: 9, height: 9) } }
            case "letters": Text("АБВ").font(.golos(15, .bold))
            default: Image(systemName: "sparkles")
            }
        }
        .foregroundStyle(Ink.ink)
        .frame(width: 48, height: 48)
        .background(RoundedRectangle(cornerRadius: 14, style: .continuous).fill(slug == "numbers" ? Ink.honeySoft : Ink.sky))
        .accessibilityHidden(true)
    }
}

// MARK: Прогресс

struct ProgressScreen: View {
    @EnvironmentObject var store: Store
    var pushed = false

    var body: some View {
        Screen(back: pushed) {
            if pushed { Text("Прогресс").font(.golos(32, .heavy)).foregroundStyle(Ink.ink) } else { Header(title: "Прогресс") }
            Text("Пакет «\(store.currentPack.map { store.title($0.titleRu, $0.titleUz) } ?? "Цифры")»").font(.golos(15)).foregroundStyle(Ink.muted)

            let units = store.planUnits
            if !units.isEmpty {
                NumberLine(units: units).padding(.top, 20)

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(store.knownCount)").font(.golos(54, .heavy)).foregroundStyle(Ink.ink)
                    Text(knownLine(units)).font(.golos(16)).foregroundStyle(Ink.muted)
                }
                .padding(.top, 22)
            }

            if let w = store.report?.week {
                SectionTitle(text: "Эта неделя")
                VStack(spacing: 0) {
                    row("Занятий", "\(w.done) из \(w.total)")
                    if w.missed > 0 { row("Пропущено", "\(w.missed)") }
                }
                .padding(.top, 6)
            }

            if store.aiMode && store.demo {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) { Text("Мишка заметил").font(.golos(13)).foregroundStyle(Ink.muted); AITag() }
                    Text("Утром \(store.nickname.isEmpty ? "ребёнок" : store.nickname) отвечает лучше, чем вечером").font(.golos(17, .semibold)).foregroundStyle(Ink.ink)
                }
                .padding(.horizontal, 18).padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Ink.sky))
                .padding(.top, 18)
            }

            if let back = store.report?.returning, !back.isEmpty {
                SectionTitle(text: "Вернётся позже")
                ForEach(back) { r in row(store.title(r.titleRu, r.titleUz), Ink.kindName(r.kind)) }
            }
        }
        .refreshable { await store.load() }
    }

    func knownLine(_ units: [PlanReport.Unit]) -> String {
        let known = units.filter { $0.state == "KNOWN" }.map { "\($0.position)" }
        if known.isEmpty { return "пока ни одной: только начали" }
        return "из \(units.count) знает уверенно: " + known.joined(separator: ", ")
    }

    func row(_ title: String, _ value: String) -> some View {
        HStack {
            Text(title).font(.golos(16)).foregroundStyle(Ink.ink)
            Spacer()
            Text(value).font(.golos(16, .semibold)).foregroundStyle(Ink.ink)
        }
        .frame(minHeight: 50)
        .overlay(alignment: .bottom) { Hairline() }
    }
}

/// Школьная числовая линейка: выученное закрашено мёдом, Мишка стоит над тем, что учим сейчас.
struct NumberLine: View {
    let units: [PlanReport.Unit]
    var currentIndex: Int { units.firstIndex { $0.state == "LEARNING" } ?? max(0, units.lastIndex { $0.state == "KNOWN" } ?? 0) }

    var body: some View {
        GeometryReader { g in
            let n = max(1, units.count)
            let step = g.size.width / CGFloat(n)
            let knownCount = units.filter { $0.state == "KNOWN" }.count
            let lineY = g.size.height - 34
            ZStack(alignment: .topLeading) {
                Rectangle().fill(Ink.line).frame(width: g.size.width - step, height: 2)
                    .offset(x: step / 2, y: lineY + 7)
                Rectangle().fill(Ink.honey).frame(width: step * CGFloat(max(0, knownCount)), height: 2)
                    .offset(x: step / 2, y: lineY + 7)
                ForEach(Array(units.enumerated()), id: \.offset) { i, u in
                    VStack(spacing: 8) {
                        Circle().fill(u.state == "KNOWN" ? Ink.honey : u.state == "LEARNING" ? Ink.paper : Ink.line)
                            .overlay(Circle().stroke(Ink.ink, lineWidth: u.state == "LEARNING" ? 2.5 : 0))
                            .frame(width: 16, height: 16)
                        Text("\(u.position)").font(.golos(16, u.state == "AHEAD" ? .medium : .bold))
                            .foregroundStyle(u.state == "AHEAD" ? Ink.muted : Ink.ink)
                    }
                    .frame(width: step)
                    .offset(x: step * CGFloat(i), y: lineY)
                }
                // Мишка над текущей цифрой и подпись от руки
                let x = step * (CGFloat(currentIndex) + 0.5)
                Picture(name: "bear_head").scaledToFit().frame(width: 92)
                    .offset(x: x - 46, y: lineY - 124)
                    .accessibilityHidden(true)
                Text("сейчас учим").font(.golos(15, .semibold)).foregroundStyle(Ink.blue)
                    .fixedSize()
                    .offset(x: x + 50 > g.size.width - 120 ? x - 180 : x + 50, y: lineY - 110)
            }
        }
        .frame(height: 170)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(units.indices.contains(currentIndex) ? "Сейчас учим тему \(units[currentIndex].position) из \(units.count)" : "Прогресс")
    }
}


// MARK: Датчик настроения

/// Спидометр настроения: стрелка на пружинке и мордочка, которая улыбается вместе со стрелкой.
struct MoodCard: View {
    let points: [MoodPoint]
    var name: String
    @State private var needle = 0.5
    @State private var picked: Int?

    var current: MoodPoint? { picked.flatMap { points.indices.contains($0) ? points[$0] : nil } ?? points.last }

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(alignment: .center, spacing: 16) {
                MoodGauge(value: needle, active: current != nil)
                    .onTapGesture { wiggle() }
                    .accessibilityElement()
                    .accessibilityLabel(current.map { "Настроение: \($0.word)" } ?? "Настроение пока неизвестно")
                    .accessibilityAddTraits(.isButton)
                VStack(alignment: .leading, spacing: 4) {
                    Text("Настроение").font(.golos(13)).foregroundStyle(Ink.muted)
                    if let c = current {
                        Text(c.word).font(.golos(24, .heavy)).foregroundStyle(Ink.ink)
                        Text(c.note).font(.golos(14)).foregroundStyle(Ink.ink.opacity(0.8))
                            .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    } else {
                        Text("Пока не знаем").font(.golos(20, .bold)).foregroundStyle(Ink.ink)
                        Text("Мишка поймёт настроение \(name.isEmpty ? "ребёнка" : name) на первом занятии")
                            .font(.golos(14)).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
                    }
                }
                Spacer(minLength: 0)
            }
            if points.count > 1 {
                HStack(spacing: 8) {
                    ForEach(Array(points.enumerated()), id: \.element.id) { i, p in
                        let on = (picked ?? points.count - 1) == i
                        Button { picked = i; swing(to: p.value) } label: {
                            HStack(spacing: 6) {
                                MoodFace(value: p.value).frame(width: 22, height: 22)
                                Text(p.time).font(.golos(13, .semibold)).foregroundStyle(on ? Ink.ink : Ink.muted)
                            }
                            .padding(.leading, 6).padding(.trailing, 12).frame(height: 36)
                            .background(Capsule().fill(on ? Ink.paper : Color.clear))
                            .overlay(Capsule().stroke(on ? Ink.ink.opacity(0.25) : Ink.line, lineWidth: 1.2))
                        }
                        .buttonStyle(.plain)
                        .accessibilityLabel("\(p.time): \(p.word)").accessibilityAddTraits(on ? .isSelected : [])
                    }
                    Spacer(minLength: 0)
                }
            }
        }
        .padding(18)
        .background(RoundedRectangle(cornerRadius: 24, style: .continuous).fill(Ink.honeySoft))
        .onAppear { swing(to: current?.value ?? 0.5) }
    }

    func swing(to v: Double) {
        withAnimation(.interpolatingSpring(stiffness: 70, damping: 5)) { needle = v }
    }

    /// Нажали на спидометр — стрелка дёргается и возвращается.
    func wiggle() {
        let target = current?.value ?? 0.5
        withAnimation(.easeOut(duration: 0.12)) { needle = max(0, target - 0.3) }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.12) { swing(to: target) }
    }
}

struct MoodGauge: View {
    var value: Double
    var active: Bool
    private let size: CGFloat = 132
    private let colors: [Color] = [Ink.scarf, Color(light: 0x9FC7A2, dark: 0x5E8C64), Ink.green, Ink.honey, Color(light: 0xF08A3C, dark: 0xF39A55)]

    var body: some View {
        ZStack(alignment: .top) {
            ForEach(0..<5, id: \.self) { i in
                Circle()
                    .trim(from: 0.5 + Double(i) * 0.1 + 0.006, to: 0.5 + Double(i + 1) * 0.1 - 0.006)
                    .stroke(colors[i].opacity(active ? 1 : 0.35), style: StrokeStyle(lineWidth: 14, lineCap: .butt))
                    .frame(width: size - 14, height: size - 14)
                    .padding(7)
            }
            // стрелка
            Capsule().fill(Ink.ink)
                .frame(width: 4, height: size / 2 - 22)
                .offset(y: 22)
                .rotationEffect(.degrees((value - 0.5) * 180), anchor: .bottom)
            Circle().fill(Ink.ink).frame(width: 12, height: 12).offset(y: size / 2 - 6)
            MoodFace(value: value).frame(width: 30, height: 30).offset(y: size / 2 + 10)
                .opacity(active ? 1 : 0.4)
        }
        .frame(width: size, height: size / 2 + 42, alignment: .top)
    }
}

/// Мордочка: рот изгибается от грустного (0) к широкой улыбке (1).
struct MoodFace: View {
    var value: Double
    var body: some View {
        GeometryReader { g in
            let w = g.size.width, h = g.size.height
            ZStack {
                Circle().fill(Ink.honey)
                Circle().fill(Color(hex: 0x24303D)).frame(width: w * 0.12, height: w * 0.12).offset(x: -w * 0.17, y: -h * 0.1)
                Circle().fill(Color(hex: 0x24303D)).frame(width: w * 0.12, height: w * 0.12).offset(x: w * 0.17, y: -h * 0.1)
                Path { p in
                    let y = h * 0.64
                    let bend = CGFloat(value - 0.45) * h * 0.5
                    p.move(to: CGPoint(x: w * 0.3, y: y))
                    p.addQuadCurve(to: CGPoint(x: w * 0.7, y: y), control: CGPoint(x: w * 0.5, y: y + bend))
                }
                .stroke(Color(hex: 0x24303D), style: StrokeStyle(lineWidth: max(1.5, w * 0.07), lineCap: .round))
            }
        }
        .aspectRatio(1, contentMode: .fit)
        .accessibilityHidden(true)
    }
}
