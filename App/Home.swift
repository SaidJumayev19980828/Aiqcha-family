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

/// Откуда данные на экране: пример (с выходом к своим данным) или «нет связи». Когда всё настоящее и свежее — пусто.
struct DataNote: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let _ = store.lang
        if store.demo {
            HStack(spacing: 12) {
                Label(L("Это пример, а не данные ребёнка", "Bu namuna, bolaning ma’lumotlari emas"), systemImage: "eye")
                    .font(.golos(13, .medium)).foregroundStyle(Ink.honeyDeep)
                if store.registered {
                    Button(L("Показать свои", "O‘zimnikini ko‘rsatish")) { Task { await store.leaveDemo() } }
                        .font(.golos(13, .semibold)).foregroundStyle(Ink.blue).frame(minHeight: 36)
                }
            }
        } else if store.offline {
            Label(L("Нет связи с сервером. Потяните вниз, чтобы обновить.", "Server bilan aloqa yo‘q. Yangilash uchun pastga torting."), systemImage: "wifi.slash")
                .font(.golos(13, .medium)).foregroundStyle(Ink.muted)
        }
    }
}

struct TodayScreen: View {
    @EnvironmentObject var store: Store

    var today: WeekView.Day? { store.todayIndex.flatMap { store.week?.days[$0] } }
    var tomorrow: WeekView.Day? {
        guard let i = store.todayIndex, let w = store.week else { return nil }
        return i + 1 < w.days.count ? w.days[i + 1] : store.nextWeekDay
    }
    var sessions: [SessionView] { today?.sessions ?? [] }
    var done: Int { sessions.filter { $0.status == "DONE" }.count }
    var total: Int { sessions.count }
    var running: Bool { sessions.contains { $0.status == "STARTED" } }
    /// Минуты прошедших занятий по плану: сколько они шли на самом деле, сервер пока не сообщает.
    var minutes: Int { sessions.filter { $0.status == "DONE" }.reduce(0) { $0 + $1.plannedMinutes } }
    var paired: Bool { store.demo || !store.deviceName.isEmpty }
    var dateLine: String {
        let c = Calendar.current, now = Date.now
        let wd = (c.component(.weekday, from: now) + 5) % 7
        let day = c.component(.day, from: now), month = months[c.component(.month, from: now) - 1]
        return Lang.uz ? "\(dayFull[wd]), \(day)-\(month)" : "\(dayFull[wd]), \(day) \(month)"
    }
    /// Тема, с которой Мишка начнёт, пока ничего ещё не учили.
    var firstUnit: UnitRef? {
        guard let w = store.week, let i = store.todayIndex else { return nil }
        return w.days[i...].flatMap(\.sessions).first { $0.status == "PLANNED" || $0.status == "STARTED" }?.unit
    }

    /// Слова Мишки: простая сводка из того, что прислал сервер. Итог дня от ИИ есть только в примере.
    var note: (head: String, text: String, ai: Bool) {
        if store.demo && store.aiMode {
            return (L("Впервые сам посчитал до трёх!", "Birinchi marta o‘zi uchgacha sanadi!"), L("С двойкой пока путается, завтра повторим в игре.", "2 raqamida hali adashyapti, ertaga o‘yinda takrorlaymiz."), true)
        }
        guard store.week != nil else {
            if !store.offline { return (L("Загружаем…", "Yuklanmoqda…"), "", false) }
            return (L("Нет связи с сервером", "Server bilan aloqa yo‘q"),
                    L("Проверьте интернет и адрес сервера в настройках, потом потяните экран вниз.", "Internetni va sozlamalardagi server manzilini tekshiring, so‘ng ekranni pastga torting."), false)
        }
        let learn = store.learning.map { L("Сейчас учим: ", "Hozir o‘rganyapmiz: ") + store.title($0.titleRu, $0.titleUz).lowercased() + "." } ?? ""
        if !paired && done == 0 && !running {
            return (L("Мишка ещё не подключён", "Ayiqcha hali ulanmagan"),
                    L("План готов. Занятия начнутся, когда вы подключите устройство ребёнка.", "Reja tayyor. Bolaning qurilmasini ulaganingizdan keyin mashg‘ulotlar boshlanadi."), false)
        }
        if total == 0 {
            if today?.studyDay == true {
                return (L("На сегодня занятий нет", "Bugunga mashg‘ulot yo‘q"), L("Мишка начнёт в следующий день по плану.", "Ayiqcha rejadagi keyingi kundan boshlaydi."), false)
            }
            return (L("Сегодня выходной", "Bugun dam olish kuni"), L("Мишка отдыхает и ждёт завтра.", "Ayiqcha dam olyapti va ertani kutyapti."), false)
        }
        if running { return (L("Занятие идёт прямо сейчас", "Mashg‘ulot hozir ketyapti"), learn, false) }
        if done == total { return (L("Все занятия на сегодня пройдены!", "Bugungi barcha mashg‘ulotlar o‘tildi!"), learn, false) }
        if done == 0 {
            let first = sessions.first?.startTime.map { L("Первое по плану в \($0). ", "Rejadagi birinchisi soat \($0) da. ") } ?? ""
            return (L("Сегодня занятий ещё не было", "Bugun hali mashg‘ulot bo‘lmadi"), first + learn, false)
        }
        return (L("Сегодня \(done) из \(total)", "Bugun \(total) tadan \(done) tasi"), learn, false)
    }

    var body: some View {
        Screen {
            HStack {
                Text(dateLine).font(.golos(15)).foregroundStyle(Ink.muted)
                Spacer()
                GearLink().padding(.trailing, -8)
            }
            DataNote()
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

            if store.week == nil {
                // Данных нет вовсе: можно посмотреть, как это выглядит, на примере.
                if store.offline {
                    OutlineButton(title: L("Показать пример", "Namunani ko‘rsatish")) { store.enterDemo() }.padding(.top, 16)
                }
            } else {
                if !paired {
                    NavigationLink { PairScreen(settingsMode: true) } label: {
                        Text(L("Подключить Мишку", "Ayiqchani ulash")).font(.golos(16, .semibold)).foregroundStyle(Ink.paper)
                            .frame(maxWidth: .infinity, minHeight: 54).background(Capsule().fill(Ink.ink))
                    }
                    .buttonStyle(.plain)
                    .padding(.top, 16)
                }

                // Цифры дня
                HStack(spacing: 0) {
                    fact("\(done)", total > 0 ? L("занятия из \(total)", "\(total) tadan") : L("занятий", "mashg‘ulot"))
                    Rectangle().fill(Ink.line).frame(width: 1)
                    fact("\(minutes)", L("минут по плану", "rejadagi daqiqa")).padding(.leading, 12)
                    Rectangle().fill(Ink.line).frame(width: 1)
                    if let u = store.learning {
                        fact("\(u.position)", L("учим сейчас", "hozirgi mavzu")).padding(.leading, 12)
                    } else {
                        fact(firstUnit.map { "\($0.position)" } ?? "–", L("первая тема", "birinchi mavzu")).padding(.leading, 12)
                    }
                }
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, 22)

                // Завтра
                SectionTitle(text: L("Завтра", "Ertaga"), trailing: store.demo && store.aiMode ? L("Мишка уже приготовил", "Ayiqcha tayyorlab qo‘ydi") : nil)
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
                } else if tomorrow != nil {
                    Text(L("Выходной: Мишка отдыхает.", "Dam olish kuni: Ayiqcha dam oladi.")).font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 8)
                } else {
                    Text(L("План на завтра ещё не загрузился.", "Ertangi reja hali yuklanmadi.")).font(.golos(16)).foregroundStyle(Ink.muted).padding(.top, 8)
                }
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
        let b = s.blocks.first { ($0.kind == "LESSON" || $0.kind == "GAME") && $0.status != "REMOVED" } ?? s.blocks.first { $0.status != "REMOVED" }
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
            DataNote().padding(.top, 4)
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
                    let empty = emptyDay(day, past: sel < (store.todayIndex ?? 0))
                    VStack(spacing: 6) {
                        Text(empty.head).font(.golos(20, .bold)).foregroundStyle(Ink.ink)
                        Text(empty.text).font(.golos(15)).foregroundStyle(Ink.muted).multilineTextAlignment(.center)
                    }
                    .frame(maxWidth: .infinity, minHeight: 160)
                }
                ForEach(day.sessions) { s in SessionBlock(session: s) }
            } else if store.offline {
                Text(L("План не загрузился: нет связи с сервером.", "Reja yuklanmadi: server bilan aloqa yo‘q.")).font(.golos(15)).foregroundStyle(Ink.muted).padding(.top, 20)
            } else {
                Text(L("Мишка собирает план…", "Ayiqcha reja tuzyapti…")).font(.golos(15)).foregroundStyle(Ink.muted).padding(.top, 20)
            }
        }
        .refreshable { await store.load() }
    }

    /// День без занятий: выходной по настройкам или день, когда плана ещё не было.
    func emptyDay(_ day: WeekView.Day, past: Bool) -> (head: String, text: String) {
        if !day.studyDay { return (L("Выходной", "Dam olish kuni"), L("Мишка отдыхает", "Ayiqcha dam olyapti")) }
        if past { return (L("Занятий не было", "Mashg‘ulot bo‘lmagan"), L("В этот день плана ещё не было", "Bu kuni hali reja yo‘q edi")) }
        return (L("Занятий нет", "Mashg‘ulot yo‘q"), L("На этот день Мишка ничего не запланировал", "Bu kunga Ayiqcha hech narsa rejalashtirmagan"))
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
    /// Чем блок закончился у ребёнка — как сообщил Мишка.
    func outcome(_ b: BlockView) -> String {
        switch b.status {
        case "DONE": L(", сделано", ", bajarildi")
        case "SKIPPED": L(", пропущено: вернётся", ", o‘tkazib yuborildi: qaytadi")
        case "REFUSED": L(", не захотел: сделали замену", ", xohlamadi: almashtirildi")
        default: ""
        }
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
                        Text(Ink.kindName(b.kind) + (b.returning ? L(", возвращается", ", qaytadi") : "") + outcome(b)).font(.golos(12, .medium)).foregroundStyle(Ink.muted)
                        Text(store.title(b.titleRu, b.titleUz)).font(.golos(15, .semibold))
                            .foregroundStyle(gone ? Ink.muted : Ink.ink).strikethrough(gone)
                    }
                    Spacer(minLength: 0)
                    if b.status == "DONE" {
                        Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.green)
                            .frame(width: 36, height: 44).accessibilityHidden(true)
                    }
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
    /// Было ли хоть что-то: начатая тема или прошедшее занятие. Пока нет — линейку не рисуем, она бы врала про «сейчас учим».
    var started: Bool {
        store.planUnits.contains { $0.state != "AHEAD" || $0.correctStreak > 0 } || (store.report?.week.done ?? 0) > 0
    }

    var body: some View {
        Screen(back: pushed) {
            if pushed { Text(L("Прогресс", "Natijalar")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink) } else { Header(title: L("Прогресс", "Natijalar")) }
            Text(L("Пакет «\(packName)»", "«\(packName)» paketi")).font(.golos(15)).foregroundStyle(Ink.muted)
            DataNote().padding(.top, 6)

            let units = store.planUnits
            if started {
                NumberLine(units: units).padding(.top, 20)

                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text("\(store.knownCount)").font(.golos(54, .heavy)).foregroundStyle(Ink.ink)
                    Text(knownLine(units)).font(.golos(16)).foregroundStyle(Ink.muted)
                }
                .padding(.top, 22)
                if let u = store.learning, u.correctStreak > 0 {
                    Text(L("\(store.title(u.titleRu, u.titleUz)): верных проверок подряд \(u.correctStreak) из 3", "\(store.title(u.titleRu, u.titleUz)): ketma-ket to‘g‘ri tekshiruvlar 3 tadan \(u.correctStreak) tasi"))
                        .font(.golos(14)).foregroundStyle(Ink.muted).padding(.top, 4)
                }
            } else {
                VStack(alignment: .leading, spacing: 10) {
                    Picture(name: "bear_head").scaledToFit().frame(width: 110).accessibilityHidden(true)
                    Text(emptyHead).font(.golos(22, .heavy)).foregroundStyle(Ink.ink)
                    Text(emptyText).font(.golos(15)).foregroundStyle(Ink.muted).lineSpacing(2).fixedSize(horizontal: false, vertical: true)
                    if !units.isEmpty {
                        Text(L("В пакете тем: \(units.count). Первая — «\(store.title(units[0].titleRu, units[0].titleUz))».", "Paketda mavzular: \(units.count). Birinchisi — «\(store.title(units[0].titleRu, units[0].titleUz))»."))
                            .font(.golos(15)).foregroundStyle(Ink.ink).fixedSize(horizontal: false, vertical: true)
                    }
                    OutlineButton(title: L("Показать пример", "Namunani ko‘rsatish")) { store.enterDemo() }.padding(.top, 8)
                }
                .padding(.top, 28)
            }

            if let w = store.report?.week {
                SectionTitle(text: L("Эта неделя", "Shu hafta"))
                VStack(spacing: 0) {
                    row(L("Занятий прошло", "O‘tgan mashg‘ulotlar"), L("\(w.done) из \(w.total)", "\(w.total) tadan \(w.done) tasi"))
                    if w.planned > 0 { row(L("Ещё впереди", "Hali oldinda"), "\(w.planned)") }
                    if w.missed > 0 { row(L("Пропущено", "O‘tkazib yuborilgan"), "\(w.missed)") }
                }
                .padding(.top, 6)
            }

            // Наблюдения ИИ сервер пока не присылает — этот блок есть только в примере.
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
                ForEach(back) { r in
                    row(r.titleRu.map { store.title($0, r.titleUz ?? $0) } ?? Ink.kindName(r.kind), r.returnsOn.flatMap(shortDate) ?? Ink.kindName(r.kind))
                }
            }
        }
        .refreshable { await store.load() }
    }

    var emptyHead: String {
        if store.report == nil { return store.offline ? L("Нет связи с сервером", "Server bilan aloqa yo‘q") : L("Загружаем…", "Yuklanmoqda…") }
        return L("Занятий ещё не было", "Hali mashg‘ulot bo‘lmadi")
    }
    var emptyText: String {
        if store.report == nil && store.offline {
            return L("Успехи ребёнка хранятся на сервере. Проверьте интернет и адрес сервера в настройках, потом потяните экран вниз.",
                     "Bolaning natijalari serverda saqlanadi. Internetni va sozlamalardagi server manzilini tekshiring, so‘ng ekranni pastga torting.")
        }
        return L("После первого занятия с Мишкой здесь появится линейка тем: что ребёнок уже знает, что учит сейчас и что впереди.",
                 "Ayiqcha bilan birinchi mashg‘ulotdan keyin bu yerda mavzular chizig‘i paydo bo‘ladi: bola nimani biladi, hozir nimani o‘rganyapti va oldinda nima bor.")
    }

    /// «2026-12-09» → «9 декабря».
    func shortDate(_ iso: String) -> String? {
        let p = iso.split(separator: "-").compactMap { Int($0) }
        guard p.count == 3, (1...12).contains(p[1]) else { return nil }
        return Lang.uz ? "\(p[2])-\(months[p[1] - 1])" : "\(p[2]) \(months[p[1] - 1])"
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
