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

private var dayShort: [String] {
    Lang.uz ? ["Du", "Se", "Ch", "Pa", "Ju", "Sh", "Ya"] : ["Пн", "Вт", "Ср", "Чт", "Пт", "Сб", "Вс"]
}
private var dayFull: [String] {
    Lang.uz ? ["Dushanba", "Seshanba", "Chorshanba", "Payshanba", "Juma", "Shanba", "Yakshanba"]
            : ["Понедельник", "Вторник", "Среда", "Четверг", "Пятница", "Суббота", "Воскресенье"]
}
private var months: [String] {
    Lang.uz ? ["yanvar", "fevral", "mart", "aprel", "may", "iyun", "iyul", "avgust", "sentabr", "oktabr", "noyabr", "dekabr"]
            : ["января", "февраля", "марта", "апреля", "мая", "июня", "июля", "августа", "сентября", "октября", "ноября", "декабря"]
}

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
        let day = c.component(.day, from: now), month = months[c.component(.month, from: now) - 1]
        return Lang.uz ? "\(dayFull[wd]), \(day)-\(month)" : "\(dayFull[wd]), \(day) \(month)"
    }

    /// Слова Мишки. Настоящий итог от ИИ придёт с сервера; без него — простая сводка.
    var note: (head: String, text: String, ai: Bool) {
        if store.demo && store.aiMode {
            return (L("Впервые сам посчитал до трёх!", "Birinchi marta o‘zi uchgacha sanadi!"), L("С двойкой пока путается, завтра повторим в игре.", "2 raqamida hali adashyapti, ertaga o‘yinda takrorlaymiz."), true)
        }
        let learn = store.learning.map { L("Сейчас учим: ", "Hozir o‘rganyapmiz: ") + store.title($0.titleRu, $0.titleUz).lowercased() + "." } ?? ""
        if total == 0 { return (L("Сегодня выходной", "Bugun dam olish kuni"), L("Мишка отдыхает и ждёт завтра.", "Ayiqcha dam olyapti va ertani kutyapti."), false) }
        if done == total { return (L("Все занятия на сегодня пройдены!", "Bugungi barcha mashg‘ulotlar o‘tildi!"), learn, false) }
        return (L("Сегодня \(done) из \(total)", "Bugun \(total) tadan \(done) tasi"), learn, false)
    }

    var body: some View {
        Screen {
            HStack {
                Text(dateLine).font(.golos(15)).foregroundStyle(Ink.muted)
                Spacer()
                GearLink().padding(.trailing, -8)
            }
            Text(store.nickname.isEmpty ? L("Сегодня", "Bugun") : L("\(store.nickname) сегодня", "\(store.nickname) bugun"))
                .font(.golos(32, .heavy)).foregroundStyle(Ink.ink).padding(.top, 2)

            // Записка от Мишки
            ZStack(alignment: .bottomTrailing) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(note.head).font(.golos(21, .bold)).foregroundStyle(Ink.ink).fixedSize(horizontal: false, vertical: true)
                    if !note.text.isEmpty {
                        Text(note.text).font(.golos(14)).foregroundStyle(Ink.ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
                    }
                    HStack(spacing: 6) {
                        Text(store.aiMode ? L("Мишка, 20:00", "Ayiqcha, 20:00") : L("Мишка", "Ayiqcha")).font(.golos(13)).foregroundStyle(Ink.muted)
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
                fact("\(done)", total > 0 ? L("занятия из \(total)", "\(total) tadan") : L("занятий", "mashg‘ulot"))
                Rectangle().fill(Ink.line).frame(width: 1)
                fact("\(minutes)", L("минут", "daqiqa")).padding(.leading, 12)
                Rectangle().fill(Ink.line).frame(width: 1)
                fact(store.learning.map { "\($0.position)" } ?? "–", L("учим сейчас", "hozirgi mavzu")).padding(.leading, 12)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 22)

            MoodCard(points: store.mood).padding(.top, 22)

            // Завтра
            SectionTitle(text: L("Завтра", "Ertaga"), trailing: store.aiMode ? L("Мишка уже приготовил", "Ayiqcha tayyorlab qo‘ydi") : nil)
            if let sessions = tomorrow?.sessions, !sessions.isEmpty {
                VStack(alignment: .leading, spacing: 16) {
                    ForEach(Array(sessions.enumerated()), id: \.element.id) { i, s in
                        HStack(alignment: .top, spacing: 12) {
                            Circle().fill(i == 0 ? Ink.honey : Ink.paper)
                                .overlay(Circle().stroke(i == 0 ? Ink.honey : Ink.scarf, lineWidth: 2))
                                .frame(width: 12, height: 12).padding(.top, 5)
                            VStack(alignment: .leading, spacing: 2) {
                                Text(s.startTime ?? L("\(s.slot)-е занятие", "\(s.slot)-mashg‘ulot")).font(.golos(14)).foregroundStyle(Ink.muted)
                                Text(mainTitle(s)).font(.golos(17, .semibold)).foregroundStyle(Ink.ink)
                            }
                        }
                    }
                }
                .padding(.top, 10)
            } else {
                Text(L("Выходной: Мишка отдыхает.", "Dam olish kuni: Ayiqcha dam oladi.")).font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 8)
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
        return b.map { store.title($0.titleRu, $0.titleUz) } ?? L("Занятие", "Mashg‘ulot")
    }
}

// MARK: План

struct PlanScreen: View {
    @EnvironmentObject var store: Store

    var body: some View {
        Screen {
            Header(title: L("План", "Reja"))

            Toggle(isOn: $store.aiMode) {
                VStack(alignment: .leading, spacing: 3) {
                    HStack(spacing: 8) {
                        Text(L("Пусть Мишка решает", "Ayiqcha o‘zi hal qilsin")).font(.golos(17, .semibold)).foregroundStyle(Ink.ink)
                        AITag()
                    }
                    Text(store.aiMode ? L("Мишка сам меняет план и пишет итоги", "Ayiqcha rejani o‘zi o‘zgartiradi va xulosa yozadi") : L("Выключено: план ведёте вы", "O‘chirilgan: rejani o‘zingiz yuritasiz"))
                        .font(.golos(14)).foregroundStyle(Ink.muted)
                }
            }
            .toggleStyle(InkToggleStyle())
            .padding(.vertical, 14)
            .overlay(alignment: .top) { Hairline() }
            .overlay(alignment: .bottom) { Hairline() }
            .padding(.top, 14)

            SectionTitle(text: L("Учим сейчас", "Hozir o‘rganyapmiz"))
            NavigationLink { ProgressScreen(pushed: true) } label: {
                VStack(alignment: .leading, spacing: 14) {
                    HStack(alignment: .firstTextBaseline) {
                        Text(store.currentPack.map { store.title($0.titleRu, $0.titleUz) } ?? L("Цифры", "Raqamlar"))
                            .font(.golos(22, .bold)).foregroundStyle(Ink.ink)
                        Spacer()
                        if !store.planUnits.isEmpty {
                            Text(L("\(store.knownCount) из \(store.planUnits.count) уже знает", "\(store.planUnits.count) tadan \(store.knownCount) tasini biladi")).font(.golos(14, .semibold)).foregroundStyle(Ink.honeyDeep)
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
                Text(L("Сменить пакет", "Paketni almashtirish")).font(.golos(15, .semibold)).foregroundStyle(Ink.blue).frame(minHeight: 40)
            }

            SectionTitle(text: L("Сколько в день", "Kuniga qancha")).padding(.top, -6)
            Chips(items: [15, 30, 45].map { ($0, L("\($0) мин", "\($0) daq")) }, selected: store.settings.dailyMinutes) { m in
                change { $0.dailyMinutes = m }
            }

            SectionTitle(text: L("Занятий в день", "Kuniga mashg‘ulotlar"), trailing: L("по \(store.sessionMinutes) минут", "\(store.sessionMinutes) daqiqadan"))
            Chips(items: [(1, L("одно", "bitta")), (2, L("два", "ikkita")), (3, L("три", "uchta"))], selected: store.settings.sessionsPerDay) { n in
                change { $0.sessionsPerDay = n; $0.startTimes = nil }
            }

            SectionTitle(text: L("Дни", "Kunlar"))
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
                        Text(L("Неделя по дням", "Hafta kunma-kun")).font(.golos(17, .semibold)).foregroundStyle(Ink.ink)
                        Text(L("Что именно будет в каждом занятии", "Har bir mashg‘ulotda nima bo‘lishi")).font(.golos(14)).foregroundStyle(Ink.muted)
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
            Text(L("Неделя", "Hafta")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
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
                        Text(L("Выходной", "Dam olish kuni")).font(.golos(20, .bold)).foregroundStyle(Ink.ink)
                        Text(L("Мишка отдыхает", "Ayiqcha dam olyapti")).font(.golos(15)).foregroundStyle(Ink.muted)
                    }
                    .frame(maxWidth: .infinity, minHeight: 160)
                }
                ForEach(day.sessions) { s in SessionBlock(session: s) }
            } else {
                Text(L("Мишка собирает план…", "Ayiqcha reja tuzyapti…")).font(.golos(15)).foregroundStyle(Ink.muted).padding(.top, 20)
            }
        }
        .refreshable { await store.load() }
    }
}

struct SessionBlock: View {
    @EnvironmentObject var store: Store
    let session: SessionView
    var name: String {
        let i = min(2, max(0, session.slot - 1))
        return Lang.uz ? ["Birinchi", "Ikkinchi", "Uchinchi"][i] + " mashg‘ulot" : ["Первое", "Второе", "Третье"][i] + " занятие"
    }
    var locked: Bool { ["DONE", "MISSED", "STARTED"].contains(session.status) }
    var status: String {
        switch session.status {
        case "DONE": L("прошло", "o‘tdi")
        case "MISSED": L("пропущено", "o‘tkazib yuborildi")
        case "STARTED": L("идёт", "ketyapti")
        default: [session.startTime, L("\(session.plannedMinutes) мин", "\(session.plannedMinutes) daq")].compactMap { $0 }.joined(separator: ", ")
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
                        Text(Ink.kindName(b.kind) + (b.returning ? L(", возвращается", ", qaytadi") : "")).font(.golos(12, .medium)).foregroundStyle(Ink.muted)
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
                            .buttonStyle(.plain).accessibilityLabel(L("Заменить на похожее", "O‘xshashiga almashtirish"))
                        }
                        Button { Task { await store.edit(block: b, gone ? "restore" : "remove") } } label: {
                            Image(systemName: gone ? "arrow.uturn.backward" : "xmark").font(.system(size: 14, weight: .medium))
                                .foregroundStyle(Ink.muted).frame(width: 36, height: 44)
                        }
                        .buttonStyle(.plain).accessibilityLabel(gone ? L("Вернуть", "Qaytarish") : L("Убрать", "Olib tashlash"))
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
            Text(L("Пакеты", "Paketlar")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
            Text(L("Мишка учит один пакет за раз.", "Ayiqcha bir vaqtda bitta paketni o‘rgatadi.")).font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 6)
            SectionTitle(text: L("Учим сейчас", "Hozir o‘rganyapmiz"))
            ForEach(store.packs.filter { !$0.comingSoon }) { p in
                let on = p.slug == store.settings.packSlug
                Button { if !on { store.settings.packSlug = p.slug; Task { await store.saveSettings() } } } label: {
                    packRow(p, sub: on && !store.planUnits.isEmpty ? L("Знает \(store.knownCount) из \(store.planUnits.count)", "\(store.planUnits.count) tadan \(store.knownCount) tasini biladi") : L("Тем: \(p.unitCount)", "Mavzular: \(p.unitCount)")) {
                        Image(systemName: on ? "checkmark.circle.fill" : "circle").font(.system(size: 22)).foregroundStyle(on ? Ink.ink : Ink.line)
                    }
                }
                .buttonStyle(.plain).accessibilityAddTraits(on ? .isSelected : [])
            }
            SectionTitle(text: L("Скоро", "Tez orada"))
            ForEach(store.packs.filter { $0.comingSoon }) { p in
                let next = store.settings.nextPackSlug == p.slug
                Button {
                    store.settings.nextPackSlug = next ? nil : p.slug
                    Task { await store.saveSettings() }
                } label: {
                    packRow(p, sub: next ? L("Следующий", "Keyingisi") : L("Готовится", "Tayyorlanmoqda")) {
                        Image(systemName: next ? "bookmark.fill" : "bookmark").font(.system(size: 18)).foregroundStyle(next ? Ink.honeyDeep : Ink.line)
                    }
                }
                .buttonStyle(.plain).accessibilityAddTraits(next ? .isSelected : [])
            }
            Text(L("Отметьте, что учить дальше. Мишка начнёт, когда текущий пакет закончится.", "Keyin nimani o‘rganishni belgilang. Joriy paket tugagach, Ayiqcha boshlaydi."))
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
    @EnvironmentObject var store: Store
    let slug: String
    var body: some View {
        let _ = store.lang
        Group {
            switch slug {
            case "numbers": Text("123").font(.golos(15, .bold))
            case "colors": HStack(spacing: 3) { ForEach([Ink.red, Ink.honey, Ink.green], id: \.self) { Circle().fill($0).frame(width: 9, height: 9) } }
            case "letters": Text(L("АБВ", "ABC")).font(.golos(15, .bold))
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
    var packName: String { store.currentPack.map { store.title($0.titleRu, $0.titleUz) } ?? L("Цифры", "Raqamlar") }
    var who: String { store.nickname.isEmpty ? L("ребёнок", "bola") : store.nickname }

    var body: some View {
        Screen(back: pushed) {
            if pushed { Text(L("Прогресс", "Natijalar")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink) } else { Header(title: L("Прогресс", "Natijalar")) }
            Text(L("Пакет «\(packName)»", "«\(packName)» paketi")).font(.golos(15)).foregroundStyle(Ink.muted)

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
                SectionTitle(text: L("Эта неделя", "Shu hafta"))
                VStack(spacing: 0) {
                    row(L("Занятий", "Mashg‘ulotlar"), L("\(w.done) из \(w.total)", "\(w.total) tadan \(w.done) tasi"))
                    if w.missed > 0 { row(L("Пропущено", "O‘tkazib yuborilgan"), "\(w.missed)") }
                }
                .padding(.top, 6)
            }

            if store.aiMode && store.demo {
                VStack(alignment: .leading, spacing: 6) {
                    HStack(spacing: 6) { Text(L("Мишка заметил", "Ayiqcha payqadi")).font(.golos(13)).foregroundStyle(Ink.muted); AITag() }
                    Text(L("Утром \(who) отвечает лучше, чем вечером", "Ertalab \(who) kechqurundagidan yaxshiroq javob beradi")).font(.golos(17, .semibold)).foregroundStyle(Ink.ink)
                }
                .padding(.horizontal, 18).padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Ink.sky))
                .padding(.top, 18)
            }

            if let back = store.report?.returning, !back.isEmpty {
                SectionTitle(text: L("Вернётся позже", "Keyinroq qaytadi"))
                ForEach(back) { r in row(store.title(r.titleRu, r.titleUz), Ink.kindName(r.kind)) }
            }
        }
        .refreshable { await store.load() }
    }

    func knownLine(_ units: [PlanReport.Unit]) -> String {
        let known = units.filter { $0.state == "KNOWN" }.map { "\($0.position)" }
        if known.isEmpty { return L("пока ни одной: только начали", "hali bittasini ham emas: endi boshladik") }
        return L("из \(units.count) знает уверенно: ", "\(units.count) tadan ishonch bilan biladi: ") + known.joined(separator: ", ")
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
                Text(L("сейчас учим", "hozir o‘rganyapmiz")).font(.golos(15, .semibold)).foregroundStyle(Ink.blue)
                    .fixedSize()
                    .offset(x: x + 50 > g.size.width - 120 ? x - 180 : x + 50, y: lineY - 110)
            }
        }
        .frame(height: 170)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(units.indices.contains(currentIndex) ? L("Сейчас учим тему \(units[currentIndex].position) из \(units.count)", "Hozir \(units.count) tadan \(units[currentIndex].position)-mavzuni o‘rganyapmiz") : L("Прогресс", "Natijalar"))
    }
}


// MARK: Настроение

/// Настроение ребёнка: рисованный мишка выглядывает из-за холма и сам показывает его.
/// Радуется — прыгает под конфетти, устал — клюёт носом под луной, грустит — стоит под дождиком.
struct MoodCard: View {
    @EnvironmentObject var store: Store
    let points: [MoodPoint]
    @State private var picked: Int?
    @State private var hopY: CGFloat = 0

    var current: MoodPoint? { picked.flatMap { points.indices.contains($0) ? points[$0] : nil } ?? points.last }

    var body: some View {
        let _ = store.lang
        VStack(alignment: .leading, spacing: 0) {
            MoodScene(kind: current?.kind, hopY: hopY)
                .frame(height: 190)
                .contentShape(Rectangle())
                .onTapGesture { hop() }
                .accessibilityElement()
                .accessibilityLabel(current.map { L("Настроение: \($0.word)", "Kayfiyat: \($0.word)") } ?? L("Настроение пока неизвестно", "Kayfiyat hali noma’lum"))
                .accessibilityAddTraits(.isButton)

            VStack(alignment: .leading, spacing: 4) {
                Text(L("Настроение", "Kayfiyat")).font(.golos(13)).foregroundStyle(Ink.muted)
                if let c = current {
                    Text(c.word).font(.golos(24, .heavy)).foregroundStyle(Ink.ink)
                    Text(c.note).font(.golos(14)).foregroundStyle(Ink.muted)
                        .lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(L("Пока не знаем", "Hali bilmaymiz")).font(.golos(22, .heavy)).foregroundStyle(Ink.ink)
                    Text(L("Мишка узнает настроение на первом занятии", "Ayiqcha kayfiyatni birinchi mashg‘ulotda bilib oladi"))
                        .font(.golos(14)).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
                }
                if points.count > 1 { sessions.padding(.top, 10) }
            }
            .padding(18)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.field)
        }
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Ink.line, lineWidth: 1))
    }

    /// Настроение по занятиям: нажали — Мишка показывает, как было тогда.
    var sessions: some View {
        HStack(spacing: 8) {
            ForEach(Array(points.enumerated()), id: \.element.id) { i, p in
                let on = (picked ?? points.count - 1) == i
                Button { picked = i; hop() } label: {
                    HStack(spacing: 6) {
                        MoodFace(value: p.value).frame(width: 22, height: 22)
                        Text(p.time).font(.golos(13, .semibold)).foregroundStyle(on ? Ink.ink : Ink.muted)
                    }
                    .padding(.leading, 6).padding(.trailing, 12).frame(height: 36)
                    .overlay(Capsule().stroke(on ? Ink.ink : Ink.line, lineWidth: on ? 1.5 : 1.2))
                }
                .buttonStyle(.plain)
                .accessibilityLabel("\(p.time): \(p.word)").accessibilityAddTraits(on ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
    }

    /// Нажали на Мишку — он подпрыгивает.
    func hop() {
        withAnimation(.easeOut(duration: 0.14)) { hopY = -26 }
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.14) {
            withAnimation(.interpolatingSpring(stiffness: 220, damping: 9)) { hopY = 0 }
        }
    }
}

/// Живая картинка с Мишкой. Всё движется от времени, без кадров-картинок.
struct MoodScene: View {
    let kind: MoodKind?
    var hopY: CGFloat = 0
    @Environment(\.accessibilityReduceMotion) private var still

    var body: some View {
        TimelineView(.animation(paused: still)) { ctx in
            GeometryReader { g in
                scene(t: still ? 0 : ctx.date.timeIntervalSinceReferenceDate, w: g.size.width, h: g.size.height)
            }
        }
        .clipped()
    }

    private var sky: Color {
        switch kind {
        case .delighted: Color(hex: 0xFFD56B)
        case .happy: Color(hex: 0xAEDBFF)
        case .calm: Color(hex: 0xC6E6D0)
        case .tired: Color(hex: 0x2C3760)
        case .sad: Color(hex: 0x9CAFC2)
        case nil: Ink.sky
        }
    }
    private var ground: Color {
        switch kind {
        case .delighted, .happy, .calm: Color(hex: 0x86C97C)
        case .tired: Color(hex: 0x1D2747)
        case .sad: Color(hex: 0x7E92A6)
        case nil: Color(light: 0xC9DCF0, dark: 0x2A3A4E)
        }
    }
    private var sunny: Bool { kind == .happy || kind == .delighted }

    private func scene(t: Double, w: CGFloat, h: CGFloat) -> some View {
        ZStack {
            sky
            sun(t).position(x: w * 0.15, y: h * 0.3).opacity(sunny ? 1 : 0)
            moon.position(x: w * 0.85, y: h * 0.26).opacity(kind == .tired ? 1 : 0)
            stars(t, w, h).opacity(kind == .tired ? 1 : 0)
            clouds(t, w, h).opacity(kind == .happy || kind == .calm ? 1 : 0)
            rain(t, w, h).opacity(kind == .sad ? 1 : 0)
            bear(t, w, h)
            Ellipse().fill(ground).frame(width: w * 1.5, height: 80).position(x: w / 2, y: h + 20)
            floaters(t, w, h)
        }
        .frame(width: w, height: h)
        .animation(.easeInOut(duration: 0.45), value: kind)
    }

    // Мишка: у каждого настроения своё движение.
    private func motion(_ t: Double) -> (dy: CGFloat, rot: Double, scale: CGFloat) {
        switch kind {
        case .delighted: return (CGFloat(-abs(sin(t * 5.5)) * 16), sin(t * 5.5) * 5, 1)
        case .happy: return (CGFloat(sin(t * 4.4) * -3), sin(t * 2.2) * 6, 1)
        case .calm: return (0, sin(t * 0.9) * 1.5, CGFloat(1 + sin(t * 1.6) * 0.015))
        case .tired: return (8, 8 + sin(t * 0.8) * 3, CGFloat(1 + sin(t) * 0.02))
        case .sad: return (CGFloat(10 + sin(t * 0.9) * 2), -4 + sin(t * 0.7) * 1.5, 1)
        case nil: return (CGFloat(62 + sin(t * 1.3) * 8), sin(t) * 4, 1)
        }
    }

    private func bear(_ t: Double, _ w: CGFloat, _ h: CGFloat) -> some View {
        let m = motion(t)
        return Bear2D(kind: kind, t: t)
            .scaleEffect(m.scale, anchor: .bottom)
            .rotationEffect(.degrees(m.rot), anchor: .bottom)
            .position(x: w / 2, y: h - 91 + m.dy + hopY)
    }

    private func sun(_ t: Double) -> some View {
        let color = kind == .delighted ? Color(hex: 0xFFF6D8) : Color(hex: 0xFFD24D)
        return ZStack {
            ZStack {
                ForEach(0..<8, id: \.self) { i in
                    Capsule().fill(color.opacity(0.85)).frame(width: 4, height: 12).offset(y: -38)
                        .rotationEffect(.degrees(Double(i) * 45))
                }
            }
            .rotationEffect(.degrees(t * 24))
            Circle().fill(color).frame(width: 46, height: 46)
        }
    }

    private var moon: some View {
        ZStack {
            Circle().fill(Color(hex: 0xFFE9A8)).frame(width: 40, height: 40)
            Circle().fill(sky).frame(width: 34, height: 34).offset(x: 10, y: -6)
        }
    }

    private static let starSpots: [(CGFloat, CGFloat)] = [(0.08, 0.2), (0.2, 0.42), (0.3, 0.14), (0.42, 0.3), (0.62, 0.12), (0.7, 0.36), (0.92, 0.52), (0.95, 0.12), (0.14, 0.6), (0.78, 0.58)]

    private func stars(_ t: Double, _ w: CGFloat, _ h: CGFloat) -> some View {
        ForEach(0..<Self.starSpots.count, id: \.self) { i in
            Circle().fill(Color.white).frame(width: 4, height: 4)
                .opacity(0.35 + 0.65 * abs(sin(t * 1.4 + Double(i) * 1.7)))
                .position(x: w * Self.starSpots[i].0, y: h * Self.starSpots[i].1)
        }
    }

    private func clouds(_ t: Double, _ w: CGFloat, _ h: CGFloat) -> some View {
        let x1 = CGFloat(frac(t * 0.02 + 0.15)) * (w + 100) - 50
        let x2 = CGFloat(frac(t * 0.013 + 0.6)) * (w + 100) - 50
        return ZStack {
            Cloud(color: Color.white.opacity(0.95)).position(x: x1, y: h * 0.2)
            Cloud(color: Color.white.opacity(0.85)).scaleEffect(0.7).position(x: x2, y: h * 0.42)
        }
    }

    private func rain(_ t: Double, _ w: CGFloat, _ h: CGFloat) -> some View {
        ZStack {
            ForEach(0..<9, id: \.self) { i in
                let p = frac(t * 0.9 + Double(i) * 0.37)
                Capsule().fill(Color(hex: 0x54749E)).frame(width: 3, height: 9)
                    .opacity(1 - p)
                    .position(x: w / 2 + CGFloat(i - 4) * 14, y: h * 0.24 + CGFloat(p) * h * 0.5)
            }
            Cloud(color: Color(hex: 0x6F8296)).scaleEffect(1.3).position(x: w / 2, y: h * 0.1)
        }
    }

    @ViewBuilder
    private func floaters(_ t: Double, _ w: CGFloat, _ h: CGFloat) -> some View {
        switch kind {
        case .delighted: confetti(t, w, h)
        case .happy: hearts(t, w, h)
        case .tired: snores(t, w, h)
        case nil: questions(t, w, h)
        default: EmptyView()
        }
    }

    private static let confettiColors: [Color] = [Color(hex: 0xE5533D), Color(hex: 0x3F78B5), Color(hex: 0x4E9E55), Color.white, Color(hex: 0x7FAEDB)]

    private func confetti(_ t: Double, _ w: CGFloat, _ h: CGFloat) -> some View {
        ForEach(0..<16, id: \.self) { i in
            let p = frac(t * 0.22 + Double(i) * 0.137)
            let x = w * CGFloat(frac(Double(i) * 0.618)) + CGFloat(sin(t * 2 + Double(i))) * 8
            RoundedRectangle(cornerRadius: 1.5).fill(Self.confettiColors[i % 5]).frame(width: 6, height: 9)
                .rotationEffect(.degrees(t * 140 + Double(i) * 50))
                .position(x: x, y: CGFloat(p) * (h + 10) - 5)
        }
    }

    private static let heartX: [CGFloat] = [-78, 70, -58, 86]

    private func hearts(_ t: Double, _ w: CGFloat, _ h: CGFloat) -> some View {
        ForEach(0..<4, id: \.self) { i in
            let p = frac(t * 0.3 + Double(i) * 0.25)
            Image(systemName: "heart.fill").font(.system(size: i % 2 == 0 ? 14 : 18))
                .foregroundStyle(Color(hex: 0xF0705A))
                .opacity(sin(p * .pi))
                .position(x: w / 2 + Self.heartX[i] + CGFloat(sin(t * 2 + Double(i))) * 4, y: h * 0.78 - CGFloat(p) * h * 0.7)
        }
    }

    private func snores(_ t: Double, _ w: CGFloat, _ h: CGFloat) -> some View {
        ForEach(0..<3, id: \.self) { i in
            let p = frac(t * 0.35 + Double(i) / 3)
            Text("z").font(.golos(22, .bold)).foregroundStyle(Color.white)
                .scaleEffect(CGFloat(0.6 + p * 0.7))
                .opacity(sin(p * .pi))
                .position(x: w / 2 + 58 + CGFloat(p) * 30, y: h * 0.46 - CGFloat(p) * 62)
        }
    }

    private static let questionSpots: [(CGFloat, CGFloat, Double)] = [(-84, 6, -14), (78, -8, 12), (100, 34, 20)]

    private func questions(_ t: Double, _ w: CGFloat, _ h: CGFloat) -> some View {
        ForEach(0..<3, id: \.self) { i in
            Text("?").font(.golos(24, .heavy)).foregroundStyle(Ink.blue)
                .rotationEffect(.degrees(Self.questionSpots[i].2))
                .position(x: w / 2 + Self.questionSpots[i].0,
                          y: h * 0.42 + Self.questionSpots[i].1 + CGFloat(sin(t * 1.6 + Double(i) * 2)) * 5)
        }
    }

    private func frac(_ x: Double) -> Double { x - x.rounded(.down) }
}

/// Рисованный 2D-мишка. Нарисован фигурами, поэтому лицо живое: моргает, улыбается, зевает, плачет.
struct Bear2D: View {
    let kind: MoodKind?
    let t: Double

    private let fur = Color(hex: 0xF0B44C)
    private let light = Color(hex: 0xFBE2B0)
    private let dark = Color(hex: 0x3B2A1A)
    private let scarf = Color(hex: 0x7FAEDB)
    private let scarfDeep = Color(hex: 0x5E93C8)
    private let pink = Color(hex: 0xF28B82)

    private func frac(_ x: Double) -> Double { x - x.rounded(.down) }
    private var blink: CGFloat { frac(t / 3.4) < 0.045 ? 0.12 : 1 }
    private var yawn: CGFloat {
        let y = frac(t / 5)
        return y < 0.3 ? CGFloat(sin(y / 0.3 * Double.pi)) * 0.9 : 0
    }
    private var eyeOpen: CGFloat {
        switch kind {
        case .tired: return 0.32
        case .sad: return 0.85
        default: return blink
        }
    }
    private var smile: CGFloat {
        switch kind {
        case .delighted: return 1
        case .happy: return 0.9
        case .calm: return 0.55
        case .tired: return 0.05
        case .sad: return -0.8
        case nil: return 0.15
        }
    }
    private var mouthOpen: CGFloat {
        switch kind {
        case .delighted: return CGFloat(0.85 + sin(t * 5.5) * 0.1)
        case .happy: return 0.3
        case .tired: return yawn
        default: return 0
        }
    }
    private var cheeks: Double {
        switch kind {
        case .delighted: return 0.75
        case .happy: return 0.6
        case .calm: return 0.3
        default: return 0
        }
    }
    private var look: CGFloat { kind == nil ? CGFloat(sin(t * 1.2)) * 3 : 0 }
    private var earWiggle: Double {
        if kind == .delighted { return sin(t * 11) * 6 }
        if kind == .happy { return sin(t * 4.4) * 3 }
        return 0
    }

    var body: some View {
        ZStack {
            Ellipse().fill(fur).frame(width: 118, height: 100).position(x: 75, y: 192)
            paw(12, CGFloat(sin(t * 11)) * 6)
            paw(138, CGFloat(-sin(t * 11)) * 6)
            ear(30, 1)
            ear(120, -1)
            Ellipse().fill(fur).frame(width: 128, height: 116).position(x: 75, y: 82)
            face
            RoundedRectangle(cornerRadius: 6).fill(scarfDeep).frame(width: 20, height: 32).position(x: 104, y: 160)
            RoundedRectangle(cornerRadius: 10).fill(scarf).frame(width: 94, height: 20).position(x: 75, y: 146)
        }
        .frame(width: 150, height: 170)
    }

    private func ear(_ x: CGFloat, _ dir: Double) -> some View {
        ZStack {
            Circle().fill(fur).frame(width: 44, height: 44)
            Circle().fill(light).frame(width: 22, height: 22)
        }
        .position(x: x, y: 34)
        .rotationEffect(.degrees(earWiggle * dir))
    }

    /// Лапы вверх — только когда в восторге.
    private func paw(_ x: CGFloat, _ wave: CGFloat) -> some View {
        ZStack {
            Circle().fill(fur).frame(width: 30, height: 30)
            Circle().fill(light).frame(width: 14, height: 14)
        }
        .position(x: x, y: 96 + wave)
        .opacity(kind == .delighted ? 1 : 0)
    }

    private var face: some View {
        ZStack {
            Circle().fill(pink).frame(width: 18, height: 18).position(x: 33, y: 96).opacity(cheeks)
            Circle().fill(pink).frame(width: 18, height: 18).position(x: 117, y: 96).opacity(cheeks)
            Ellipse().fill(light).frame(width: 62, height: 46).position(x: 75, y: 101)
            eye(50)
            eye(100)
            brow(50, -1)
            brow(100, 1)
            Ellipse().fill(dark).frame(width: 20, height: 13).position(x: 75, y: 89)
            mouth.position(x: 75, y: 108)
            tear
        }
    }

    @ViewBuilder
    private func eye(_ x: CGFloat) -> some View {
        if kind == .delighted {
            HappyEye().stroke(dark, style: StrokeStyle(lineWidth: 3.5, lineCap: .round))
                .frame(width: 16, height: 8).position(x: x, y: 72)
        } else {
            ZStack {
                Ellipse().fill(dark).frame(width: 13, height: 17)
                Circle().fill(Color.white).frame(width: 4.5, height: 4.5).offset(x: -2, y: -4)
            }
            .scaleEffect(x: 1, y: eyeOpen)
            .offset(x: look, y: kind == .sad ? 2 : 0)
            .position(x: x, y: 72)
        }
    }

    /// Брови видны, когда грустит (домиком) или когда ещё не знаем (подняты).
    private func brow(_ x: CGFloat, _ dir: Double) -> some View {
        Capsule().fill(dark).frame(width: 15, height: 3.5)
            .rotationEffect(.degrees(kind == .sad ? 18 * dir : 0))
            .position(x: x, y: kind == nil ? 54 : 58)
            .opacity(kind == .sad || kind == nil ? 1 : 0)
    }

    @ViewBuilder
    private var mouth: some View {
        let shape = Mouth(smile: smile, open: mouthOpen)
        if mouthOpen > 0.02 {
            ZStack {
                shape.fill(dark)
                Ellipse().fill(pink).frame(width: 14, height: 9).offset(y: 9)
            }
            .frame(width: 26, height: 16)
            .clipShape(shape)
        } else {
            shape.stroke(dark, style: StrokeStyle(lineWidth: 3, lineCap: .round)).frame(width: 24, height: 14)
        }
    }

    private var tear: some View {
        let p = frac(t * 0.55)
        return Capsule().fill(Color(hex: 0x6FB1F0)).frame(width: 5, height: 8)
            .position(x: 44, y: 84 + CGFloat(p) * 26)
            .opacity(kind == .sad ? 1 - p : 0)
    }
}

/// Рот: от грустной дуги до широкой улыбки; может открываться.
struct Mouth: Shape {
    var smile: CGFloat
    var open: CGFloat

    func path(in r: CGRect) -> Path {
        var p = Path()
        let y = r.midY - smile * r.height * 0.15
        let left = CGPoint(x: r.minX, y: y)
        let right = CGPoint(x: r.maxX, y: y)
        let bend = y + smile * r.height * 0.55
        p.move(to: left)
        p.addQuadCurve(to: right, control: CGPoint(x: r.midX, y: bend))
        if open > 0.02 {
            p.addQuadCurve(to: left, control: CGPoint(x: r.midX, y: bend + open * r.height * 0.9))
            p.closeSubpath()
        }
        return p
    }
}

/// Глаз-дужка: зажмурился от радости.
struct HappyEye: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX, y: r.maxY))
        p.addQuadCurve(to: CGPoint(x: r.maxX, y: r.maxY), control: CGPoint(x: r.midX, y: r.minY - r.height * 0.6))
        return p
    }
}

struct Cloud: View {
    var color: Color
    var body: some View {
        ZStack {
            Capsule().fill(color).frame(width: 64, height: 22).offset(y: 8)
            Circle().fill(color).frame(width: 28, height: 28).offset(x: -12)
            Circle().fill(color).frame(width: 36, height: 36).offset(x: 8, y: -4)
        }
        .frame(width: 70, height: 44)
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
