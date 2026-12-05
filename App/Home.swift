import SwiftUI

extension Store {
    /// Сегодняшний день в плане недели: по дате, как её называет сервер; в примере дат нет — по дню недели (пн = 1).
    var todayIndex: Int? { week.flatMap { todayIndex(in: $0) } }
    func todayIndex(in w: WeekView) -> Int? {
        let today = Store.isoDay(.now)
        if let i = w.days.firstIndex(where: { $0.date == today }) { return i }
        let wd = (Calendar.current.component(.weekday, from: .now) + 5) % 7 + 1
        return w.days.firstIndex { $0.weekday == wd }
    }
    /// «2026-12-09» → «9 декабря»; год добавляем, только если он не нынешний.
    func dayText(_ iso: String) -> String? {
        let p = iso.prefix(10).split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]) else { return nil }
        let month = months[p[1] - 1]
        let thisYear = Calendar(identifier: .gregorian).component(.year, from: .now)
        let year: Int = p[0], day: Int = p[2]
        if lang == "uz" {
            let text: String = "\(day)-\(month)"
            return year == thisYear ? text : "\(year)-yil " + text
        }
        let text: String = "\(day) \(month)"
        return year == thisYear ? text : text + " \(year)"
    }
    /// Последний день подписки, включительно: «по 31 декабря» / «31-dekabrgacha».
    func untilText(_ iso: String) -> String? {
        dayText(iso).map { lang == "uz" ? $0 + "gacha" : "по " + $0 }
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

// MARK: Откуда данные

/// Подпись над данными, когда на экране пример: сервер не ответил или семьи на нём ещё нет.
struct ExampleNote: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let _ = store.lang
        if store.demo {
            Label(L("Это пример, а не данные ребёнка", "Bu namuna, bolaning ma’lumotlari emas"), systemImage: "wifi.slash")
                .font(.golos(13, .medium)).foregroundStyle(Ink.honeyDeep)
        }
    }
}

/// Демо или занятия по плану — как сейчас работает Мишка. Только состояние и одно пояснение: ни цен, ни кнопок.
struct AccessNote: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let _ = store.lang
        if let access = store.access {
            if access.byPlan {
                VStack(alignment: .leading, spacing: 3) {
                    Text(planTitle(access)).font(.golos(15, .semibold)).foregroundStyle(Ink.ink).fixedSize(horizontal: false, vertical: true)
                    Text(L("Мишка сам ведёт ребёнка по занятиям дня, по порядку. В демо ребёнок сам выбирает портал на поляне.",
                           "Ayiqcha bolani kunning mashg‘ulotlari bo‘yicha tartib bilan o‘zi olib boradi. Demoda bola o‘tloqdagi portalni o‘zi tanlaydi."))
                        .font(.golos(13)).foregroundStyle(Ink.muted).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.top, 8)
            } else if access.free {
                VStack(alignment: .leading, spacing: 6) {
                    Text(L("Сейчас демо", "Hozir demo")).font(.golos(17, .semibold)).foregroundStyle(Ink.ink)
                    Text(L("В демо ребёнок сам выбирает портал на поляне. С подпиской выбора нет: Мишка ведёт его по занятиям дня по порядку. Собрать план можно уже сейчас.",
                           "Demoda bola o‘tloqdagi portalni o‘zi tanlaydi. Obuna bilan tanlov yo‘q: Ayiqcha uni kunning mashg‘ulotlari bo‘yicha tartib bilan olib boradi. Rejani hozirdanoq tuzib qo‘yish mumkin."))
                        .font(.golos(14)).foregroundStyle(Ink.ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                }
                .padding(.horizontal, 18).padding(.vertical, 16)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(RoundedRectangle(cornerRadius: 22, style: .continuous).fill(Ink.sky))
                .padding(.top, 12)
            }
        }
    }

    /// «Занятия по плану, подписка по 31 декабря»; без срока — просто «Занятия по плану».
    func planTitle(_ access: BearAccess) -> String {
        let title = L("Занятия по плану", "Reja bo‘yicha mashg‘ulotlar")
        guard let day = access.until, let until = store.untilText(day) else { return title }
        return title + L(", подписка ", ", obuna ") + until
    }
}

// MARK: Сегодня

struct TodayScreen: View {
    @EnvironmentObject var store: Store

    var today: WeekView.Day? { store.todayIndex.flatMap { store.week?.days[$0] } }
    /// Завтра: следующий день недели; в воскресенье — первый день следующей недели, его сервер отдаёт отдельно.
    /// nil — завтрашний день ещё не известен.
    var tomorrow: WeekView.Day? {
        guard let i = store.todayIndex, let w = store.week, !w.days.isEmpty else { return nil }
        if i + 1 < w.days.count { return w.days[i + 1] }
        return store.demo ? w.days[0] : store.nextDay
    }
    var sessions: [SessionView] { today?.sessions ?? [] }
    var done: Int { sessions.filter { $0.status == "DONE" }.count }
    var total: Int { sessions.count }
    var running: Bool { sessions.contains { $0.status == "STARTED" } }
    /// Пока план не пришёл, вместо нулей — прочерк.
    var doneText: String { store.week == nil ? "–" : String(done) }
    var minutesText: String { store.week == nil ? "–" : String(minutes) }
    /// Минуты законченных занятий — по плану: сколько занятие шло на самом деле, сервер не сообщает.
    var minutes: Int { sessions.filter { $0.status == "DONE" }.reduce(0) { $0 + $1.plannedMinutes } }
    /// Что ребёнок сегодня пропустил или от чего отказался — как сообщил Мишка.
    var skippedLine: String {
        var kinds: [String] = []
        for session in sessions {
            for block in session.blocks where block.status == "SKIPPED" || block.status == "REFUSED" {
                let kind: String = Ink.kindName(block.kind).lowercased()
                if !kinds.contains(kind) { kinds.append(kind) }
            }
        }
        if kinds.isEmpty { return "" }
        let list: String = kinds.joined(separator: ", ")
        return L("Пропущено: \(list). Вернётся в другой день.", "O‘tkazib yuborildi: \(list). Boshqa kuni qaytadi.")
    }
    var dateLine: String {
        let c = Calendar.current, now = Date.now
        let wd = (c.component(.weekday, from: now) + 5) % 7
        let day = c.component(.day, from: now), month = months[c.component(.month, from: now) - 1]
        return Lang.uz ? "\(dayFull[wd]), \(day)-\(month)" : "\(dayFull[wd]), \(day) \(month)"
    }

    /// Слова Мишки: простая сводка из того, что прислал сервер.
    /// Итог дня от ИИ сервер пока не присылает, поэтому он есть только в примере.
    var note: (head: String, text: String, ai: Bool) {
        if store.demo && store.aiMode {
            return (L("Впервые сам посчитал до трёх!", "Birinchi marta o‘zi uchgacha sanadi!"), L("С двойкой пока путается, завтра повторим в игре.", "2 raqamida hali adashyapti, ertaga o‘yinda takrorlaymiz."), true)
        }
        guard store.week != nil else { return (L("Мишка собирает план…", "Ayiqcha reja tuzyapti…"), "", false) }
        var learn = ""
        if let u = store.learning {
            let name: String = store.title(u.titleRu, u.titleUz).lowercased()
            learn = L("Сейчас учим: ", "Hozir o‘rganyapmiz: ") + name + "."
        }
        if store.access?.free == true && done == 0 && !running {
            return (L("Занятия по плану ещё не начались", "Reja bo‘yicha mashg‘ulotlar hali boshlanmagan"),
                    L("Сейчас демо: ребёнок сам выбирает портал на поляне. Занятия по плану начнутся вместе с подпиской.", "Hozir demo: bola o‘tloqdagi portalni o‘zi tanlaydi. Reja bo‘yicha mashg‘ulotlar obuna bilan boshlanadi."), false)
        }
        if total == 0 {
            if today?.studyDay == true { return (L("На сегодня занятий нет", "Bugunga mashg‘ulot yo‘q"), learn, false) }
            return (L("Сегодня выходной", "Bugun dam olish kuni"), L("Мишка отдыхает и ждёт завтра.", "Ayiqcha dam olyapti va ertani kutyapti."), false)
        }
        let skipped: String = skippedLine
        let details: String = skipped.isEmpty ? learn : learn.isEmpty ? skipped : skipped + " " + learn
        if running { return (L("Занятие идёт прямо сейчас", "Mashg‘ulot hozir ketyapti"), details, false) }
        if done == total { return (L("Все занятия на сегодня пройдены!", "Bugungi barcha mashg‘ulotlar o‘tildi!"), details, false) }
        return (L("Сегодня \(done) из \(total)", "Bugun \(total) tadan \(done) tasi"), details, false)
    }

    var body: some View {
        Screen(refresh: true, live: true) {
            HStack {
                Text(dateLine).font(.golos(15)).foregroundStyle(Ink.muted)
                Spacer()
                GearLink().padding(.trailing, -8)
            }
            ExampleNote()
            Text(store.nickname.isEmpty ? L("Сегодня", "Bugun") : L("\(store.nickname) сегодня", "\(store.nickname) bugun"))
                .font(.golos(32, .heavy)).foregroundStyle(Ink.ink).padding(.top, 2)

            if store.planMissing {
                PlanSetupCard().padding(.top, 28)
            } else {
            // Записка от Мишки
            ZStack(alignment: .bottomTrailing) {
                VStack(alignment: .leading, spacing: 0) {
                    Text(note.head).font(.golos(21, .bold)).foregroundStyle(Ink.ink).fixedSize(horizontal: false, vertical: true)
                    if !note.text.isEmpty {
                        // Длинный текст не должен заходить под ухо Мишки: он чуть шире отступа карточки.
                        Text(note.text).font(.golos(14)).foregroundStyle(Ink.ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.top, 10).padding(.trailing, 14)
                    }
                    HStack(spacing: 6) {
                        Text(note.ai ? L("Мишка, 20:00", "Ayiqcha, 20:00") : L("Мишка", "Ayiqcha")).font(.golos(13)).foregroundStyle(Ink.muted)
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
            }

            // Цифры дня
            HStack(spacing: 0) {
                fact(doneText, total > 0 ? L("занятия из \(total)", "\(total) tadan") : L("занятий", "mashg‘ulot"))
                Rectangle().fill(Ink.line).frame(width: 1)
                fact(minutesText, L("минут", "daqiqa")).padding(.leading, 12)
                Rectangle().fill(Ink.line).frame(width: 1)
                fact(store.learning.map { "\($0.position)" } ?? "–", L("учим сейчас", "hozirgi mavzu")).padding(.leading, 12)
            }
            .fixedSize(horizontal: false, vertical: true)
            .padding(.top, 22)

            StartNowBlock().padding(.top, 22)

            // Завтра. Пока завтрашний день не известен, раздела нет: выходной не выдумываем.
            if let next = tomorrow {
                SectionTitle(text: L("Завтра", "Ertaga"), trailing: store.demo && store.aiMode ? L("Мишка уже приготовил", "Ayiqcha tayyorlab qo‘ydi") : nil)
                tomorrowList(next)
            }
        }
    }

    @ViewBuilder
    func tomorrowList(_ day: WeekView.Day) -> some View {
        if !day.sessions.isEmpty {
            VStack(alignment: .leading, spacing: 16) {
                ForEach(Array(day.sessions.enumerated()), id: \.element.id) { i, s in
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
        } else if day.studyDay {
            Text(L("На завтра занятий нет.", "Ertaga mashg‘ulot yo‘q.")).font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 8)
        } else {
            Text(L("Выходной: Мишка отдыхает.", "Dam olish kuni: Ayiqcha dam oladi.")).font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 8)
        }
    }

    func fact(_ value: String, _ label: String) -> some View {
        VStack(alignment: .leading, spacing: 0) {
            Text(value).font(.golos(30, .bold)).foregroundStyle(Ink.ink)
            Text(label).font(.golos(13)).foregroundStyle(Ink.muted)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    func mainTitle(_ s: SessionView) -> String {
        let live: [BlockView] = s.blocks.filter { $0.status != "REMOVED" }
        let main: BlockView? = live.first { $0.kind == "LESSON" || $0.kind == "GAME" }
        guard let b = main ?? live.first else { return L("Занятие", "Mashg‘ulot") }
        return store.title(b.titleRu, b.titleUz, kind: b.kind)
    }
}

// MARK: План

struct PlanScreen: View {
    @EnvironmentObject var store: Store

    var body: some View {
        Screen(refresh: true) {
            Header(title: L("План", "Reja"))
            ExampleNote()
            AccessNote()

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
        Screen(back: true, refresh: true) {
            Text(L("Неделя", "Hafta")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
            ExampleNote().padding(.top, 2)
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
                        Text(day.studyDay ? L("Занятий нет", "Mashg‘ulot yo‘q") : L("Выходной", "Dam olish kuni")).font(.golos(20, .bold)).foregroundStyle(Ink.ink)
                        Text(day.studyDay ? L("На этот день в плане ничего нет", "Bu kunga rejada hech narsa yo‘q") : L("Мишка отдыхает", "Ayiqcha dam olyapti")).font(.golos(15)).foregroundStyle(Ink.muted)
                    }
                    .frame(maxWidth: .infinity, minHeight: 160)
                }
                ForEach(day.sessions) { s in SessionBlock(session: s) }
            } else {
                Text(L("Мишка собирает план…", "Ayiqcha reja tuzyapti…")).font(.golos(15)).foregroundStyle(Ink.muted).padding(.top, 20)
            }
        }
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
    /// Подпись над названием блока: вид, «возвращается» и чем блок закончился у ребёнка — как сообщил Мишка.
    func label(_ b: BlockView) -> String {
        var text: String = Ink.kindName(b.kind)
        if b.returning { text += L(", возвращается", ", qaytadi") }
        switch b.status {
        case "DONE": text += L(", сделано", ", bajarildi")
        case "SKIPPED": text += L(", пропущено: вернётся", ", o‘tkazib yuborildi: qaytadi")
        case "REFUSED": text += L(", не захотел: сделали замену", ", xohlamadi: almashtirildi")
        default: break
        }
        return text
    }

    var body: some View {
        let _ = store.lang
        VStack(alignment: .leading, spacing: 0) {
            SectionTitle(text: name, trailing: status)
            ForEach(session.blocks) { b in
                let gone = b.status == "REMOVED"
                HStack(spacing: 12) {
                    Circle().fill(gone ? Ink.line : Ink.kind(b.kind)).frame(width: 8, height: 8).accessibilityHidden(true)
                    VStack(alignment: .leading, spacing: 2) {
                        Text(label(b)).font(.golos(12, .medium)).foregroundStyle(Ink.muted)
                        Text(store.title(b.titleRu, b.titleUz, kind: b.kind)).font(.golos(15, .semibold))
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

// MARK: С чего начать

/// Плана ещё нет: Мишке нечего вести. Одна понятная карточка и одна кнопка.
struct PlanSetupCard: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let _ = store.lang
        let d = Store.defaultSettings
        VStack(alignment: .leading, spacing: 0) {
            HStack(alignment: .top, spacing: 12) {
                Text(L("Выберите пакет, чтобы Мишка начал занятия", "Ayiqcha mashg‘ulotlarni boshlashi uchun paketni tanlang"))
                    .font(.golos(21, .bold)).foregroundStyle(Ink.ink).fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: 0)
                Picture(name: "bear_head").scaledToFit().frame(width: 72).accessibilityHidden(true)
            }
            Text(L("План соберётся сам: \(d.dailyMinutes) минут в день, \(d.sessionsPerDay) занятия, с понедельника по субботу. Поменять можно потом в «Плане».",
                   "Reja o‘zi tuziladi: kuniga \(d.dailyMinutes) daqiqa, \(d.sessionsPerDay) ta mashg‘ulot, dushanbadan shanbagacha. Keyin «Reja»da o‘zgartirish mumkin."))
                .font(.golos(14)).foregroundStyle(Ink.ink).lineSpacing(2).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
            NavigationLink { PacksScreen(setup: true) } label: {
                Text(L("Выбрать пакет", "Paketni tanlash")).font(.golos(16, .semibold)).foregroundStyle(Ink.paper)
                    .frame(maxWidth: .infinity, minHeight: 54).background(Capsule().fill(Ink.ink))
            }
            .buttonStyle(.plain)
            .padding(.top, 18)
        }
        .padding(20)
        .background(RoundedRectangle(cornerRadius: 28, style: .continuous).fill(Ink.honeySoft))
    }
}

/// «Начать уроки сейчас» — на «Сегодня» и в настройках. Только когда план есть и Мишка привязан.
/// Если на сегодня занятий больше нет, вместо кнопки — строка, почему.
struct StartNowBlock: View {
    @EnvironmentObject var store: Store
    @State private var sending = false
    @State private var result: (text: String, ok: Bool)?

    private enum Mode { case start, done, dayOff }
    private var mode: Mode? {
        guard !store.planMissing, !store.deviceName.isEmpty, let w = store.week, let i = store.todayIndex else { return nil }
        let day = w.days[i]
        if day.sessions.isEmpty { return day.studyDay ? .done : .dayOff }
        let left = day.sessions.contains { !["DONE", "MISSED", "SKIPPED"].contains($0.status) }
        return left ? .start : .done
    }

    var body: some View {
        let _ = store.lang
        switch mode {
        case .start:
            VStack(alignment: .leading, spacing: 0) {
                InkButton(title: sending ? L("Отправляем…", "Yuborilmoqda…") : L("Начать уроки сейчас", "Darslarni hozir boshlash"), enabled: !sending) { start() }
                if let result {
                    Text(result.text).font(.golos(14, .medium)).foregroundStyle(result.ok ? Ink.ink : Ink.red)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 8)
                }
            }
        case .done:
            line(L("На сегодня занятия пройдены", "Bugungi mashg‘ulotlar o‘tildi"))
        case .dayOff:
            line(L("Сегодня выходной — можно изменить дни в «Плане»", "Bugun dam olish kuni — kunlarni «Reja»da o‘zgartirish mumkin"))
        case nil:
            EmptyView()
        }
    }

    private func line(_ text: String) -> some View {
        Text(text).font(.golos(15)).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
    }

    private func start() {
        sending = true; result = nil
        Task {
            let answer = await store.startNow()
            sending = false
            switch answer {
            case .started:
                result = store.deviceOnline
                    ? (L("Мишка начинает занятие", "Ayiqcha mashg‘ulotni boshlayapti"), true)
                    : (L("Мишка не на связи: занятие начнётся, когда он появится", "Ayiqcha aloqada emas: mashg‘ulot u paydo bo‘lganda boshlanadi"), true)
            case .oldServer:
                result = (L("Обновите сервер: он пока не умеет начинать занятие по кнопке.", "Serverni yangilang: u hozircha tugma bilan mashg‘ulot boshlay olmaydi."), false)
            case .failed:
                result = (L("Не получилось: сервер не отвечает.", "Bo‘lmadi: server javob bermayapti."), false)
            case .example:
                result = (L("Это пример: Мишка не начнёт занятие.", "Bu namuna: Ayiqcha mashg‘ulotni boshlamaydi."), false)
            }
        }
    }
}

// MARK: Пакеты

struct PacksScreen: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    /// Открыт с «Сегодня», когда плана ещё нет: выбор пакета сразу сохраняет план, и экран закрывается.
    var setup = false
    @State private var saving = false
    var body: some View {
        Screen(back: true) {
            Text(L("Пакеты", "Paketlar")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
            Text(L("Мишка учит один пакет за раз.", "Ayiqcha bir vaqtda bitta paketni o‘rgatadi.")).font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 6)
            SectionTitle(text: L("Учим сейчас", "Hozir o‘rganyapmiz"))
            ForEach(store.packs.filter { !$0.comingSoon }) { p in
                let on = p.slug == store.settings.packSlug
                Button { if !on && !saving { pick(p.slug) } } label: {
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
            if setup, let message = store.message {
                Text(message).font(.golos(14, .medium)).foregroundStyle(Ink.red).fixedSize(horizontal: false, vertical: true).padding(.top, 10)
            }
        }
    }

    /// Плана ещё не было — сохраняем его сразу с настройками по умолчанию; поменять их можно потом в «Плане».
    private func pick(_ slug: String) {
        if store.planMissing {
            var fresh = Store.defaultSettings
            fresh.packSlug = slug
            store.settings = fresh
        } else {
            store.settings.packSlug = slug
        }
        saving = true
        Task {
            await store.saveSettings()
            saving = false
            if setup && !store.planMissing { dismiss() }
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
        Screen(back: pushed, refresh: true) {
            if pushed { Text(L("Прогресс", "Natijalar")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink) } else { Header(title: L("Прогресс", "Natijalar")) }
            Text(L("Пакет «\(packName)»", "«\(packName)» paketi")).font(.golos(15)).foregroundStyle(Ink.muted)
            ExampleNote().padding(.top, 4)

            let units = store.planUnits
            if !units.isEmpty {
                NumberLine(units: units).padding(.top, 20)

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(store.knownCount)").font(.golos(54, .heavy)).foregroundStyle(Ink.ink)
                    Text(knownLine(units)).font(.golos(16)).foregroundStyle(Ink.muted)
                }
                .padding(.top, 22)
                // Сколько раз подряд ребёнок верно прошёл проверку по теме: после трёх тема выучена.
                if let u = store.learning, u.correctStreak > 0 {
                    Text(streakLine(u))
                        .font(.golos(14)).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Picture(name: "bear_head").scaledToFit().frame(width: 110).accessibilityHidden(true)
                    Text(L("Пока пусто", "Hozircha bo‘sh")).font(.golos(22, .heavy)).foregroundStyle(Ink.ink)
                    Text(L("После первого занятия с Мишкой здесь появится линейка тем: что ребёнок уже знает, что учит сейчас и что впереди. Ниже будет, сколько занятий прошло за неделю.",
                           "Ayiqcha bilan birinchi mashg‘ulotdan keyin bu yerda mavzular chizig‘i paydo bo‘ladi: bola nimani biladi, hozir nimani o‘rganyapti va oldinda nima bor. Pastda haftada nechta mashg‘ulot o‘tgani ko‘rinadi."))
                        .font(.golos(15)).foregroundStyle(Ink.muted).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    OutlineButton(title: L("Показать пример", "Namunani ko‘rsatish")) { store.enterDemo() }.padding(.top, 8)
                }
                .padding(.top, 28)
            }

            if let w = store.report?.week {
                SectionTitle(text: L("Эта неделя", "Shu hafta"))
                VStack(spacing: 0) {
                    row(L("Занятий", "Mashg‘ulotlar"), L("\(w.done) из \(w.total)", "\(w.total) tadan \(w.done) tasi"))
                    if w.missed > 0 { row(L("Пропущено", "O‘tkazib yuborilgan"), "\(w.missed)") }
                }
                .padding(.top, 6)
            }

            // Наблюдения ИИ сервер пока не присылает: этот блок есть только в примере.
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
                // Справа — день, когда блок вернётся; если сервер его ещё не назначил — вид блока.
                ForEach(back) { r in row(returningTitle(r), returningWhen(r)) }
            }
        }
    }

    func streakLine(_ u: PlanReport.Unit) -> String {
        let name: String = store.title(u.titleRu, u.titleUz)
        return L("\(name): верных проверок подряд — \(u.correctStreak) из 3", "\(name): ketma-ket to‘g‘ri tekshiruvlar — 3 tadan \(u.correctStreak) tasi")
    }

    func returningTitle(_ r: PlanReport.Returning) -> String {
        store.title(r.titleRu, r.titleUz, kind: r.kind)
    }

    func returningWhen(_ r: PlanReport.Returning) -> String {
        if let day = r.returnsOn, let text = store.dayText(day) { return text }
        return Ink.kindName(r.kind)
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
