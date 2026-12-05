import SwiftUI

// MARK: Каталог пакетов

/// Вкладка «Пакеты»: всё, чему может учить Мишка. Новые пакеты появляются здесь сами — их присылает сервер.
struct PacksCatalog: View {
    @EnvironmentObject var store: Store
    /// Открыт не как вкладка, а поверх экрана («Выбрать пакет» на «Сегодня», «Сменить пакет» в «Плане»).
    var pushed = false

    var body: some View {
        let _ = store.lang
        Screen(back: pushed, refresh: true) {
            if pushed {
                Text(L("Пакеты", "Paketlar")).font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
            } else {
                Header(title: L("Пакеты", "Paketlar"))
            }
            Text(L("Мишка учит один пакет за раз. Новые пакеты появляются здесь.", "Ayiqcha bir vaqtda bitta paketni o‘rgatadi. Yangi paketlar shu yerda paydo bo‘ladi."))
                .font(.golos(15)).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true).padding(.top, 2)
            ExampleNote().padding(.top, 4)

            let packs = store.catalog
            if packs.isEmpty {
                Text(L("Пакеты загружаются…", "Paketlar yuklanmoqda…")).font(.golos(15)).foregroundStyle(Ink.muted).padding(.top, 24)
            }
            VStack(spacing: 16) {
                ForEach(packs) { p in
                    NavigationLink { PackDetail(slug: p.slug) } label: { PackCard(pack: p) }
                        .buttonStyle(.plain)
                }
            }
            .padding(.top, 18)
        }
    }
}

/// Карточка пакета в каталоге.
struct PackCard: View {
    @EnvironmentObject var store: Store
    let pack: PackSummary

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            PackArt(pack: pack, height: 128, corner: 0)
            VStack(alignment: .leading, spacing: 4) {
                PackChips(pack: pack)
                Text(store.title(pack.titleRu, pack.titleUz)).font(.golos(19, .bold)).foregroundStyle(Ink.ink)
                if let meta = PackText.meta(pack) {
                    Text(meta).font(.golos(14)).foregroundStyle(Ink.muted)
                }
            }
            .padding(.horizontal, 16).padding(.vertical, 14)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.paper)
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(RoundedRectangle(cornerRadius: 24, style: .continuous).stroke(Ink.line, lineWidth: 1.5))
        .contentShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .accessibilityElement(children: .combine)
    }
}

/// «Сейчас занимаемся», «Новое», «Скоро».
struct PackChips: View {
    @EnvironmentObject var store: Store
    let pack: PackSummary

    var body: some View {
        let current = store.currentPackSlug == pack.slug
        let next = !current && store.settings.nextPackSlug == pack.slug && store.currentPackSlug != nil
        if current || next || pack.isNew == true || pack.comingSoon {
            HStack(spacing: 6) {
                if current { chip(L("Сейчас занимаемся", "Hozir shug‘ullanyapmiz"), fill: Ink.green.opacity(0.16), ink: Ink.green) }
                if next { chip(L("Следующий", "Keyingisi"), fill: Ink.sky, ink: Ink.blue) }
                if pack.isNew == true { chip(L("Новое", "Yangi"), fill: Ink.honeySoft, ink: Ink.honeyDeep) }
                if pack.comingSoon { chip(L("Скоро", "Tez kunda"), fill: Ink.sky, ink: Ink.muted) }
            }
            .padding(.bottom, 2)
        }
    }

    func chip(_ text: String, fill: Color, ink: Color) -> some View {
        Text(text).font(.golos(12, .bold)).foregroundStyle(ink)
            .padding(.horizontal, 9).padding(.vertical, 3)
            .background(Capsule().fill(fill))
    }
}

/// Обложка пакета; нет обложки (или она не загрузилась) — мягкая плашка цвета пакета со значком.
struct PackArt: View {
    @EnvironmentObject var store: Store
    let pack: PackSummary
    var height: CGFloat
    var corner: CGFloat = 28

    var body: some View {
        ZStack {
            plain
            if let url = PackText.coverURL(pack.cover, server: store.server) {
                AsyncImage(url: url) { phase in
                    if let image = phase.image { image.resizable().scaledToFill() } else { Color.clear }
                }
            }
        }
        .frame(maxWidth: .infinity).frame(height: height)
        .clipShape(RoundedRectangle(cornerRadius: corner, style: .continuous))
        .accessibilityHidden(true)
    }

    private var plain: some View {
        ZStack {
            Ink.paper
            (Color(hexString: pack.color) ?? Ink.scarf).opacity(0.22)
            PackGlyph(slug: pack.slug).scaleEffect(height > 150 ? 1.6 : 1.2)
        }
    }
}

// MARK: Пакет подробно

struct PackDetail: View {
    @EnvironmentObject var store: Store
    let slug: String
    @State private var saving = false
    @State private var confirmSwitch = false

    var pack: PackSummary? { store.packs.first { $0.slug == slug } }

    var body: some View {
        let _ = store.lang
        Screen(back: true, refresh: true) {
            if let p = pack {
                PackArt(pack: p, height: 190).padding(.top, 6)
                PackChips(pack: p).padding(.top, 16)
                Text(store.title(p.titleRu, p.titleUz)).font(.golos(32, .heavy)).foregroundStyle(Ink.ink).padding(.top, 2)
                if let meta = PackText.meta(p) {
                    Text(meta).font(.golos(15)).foregroundStyle(Ink.muted)
                }
                if let about = description(p) {
                    Text(about).font(.golos(16)).foregroundStyle(Ink.ink).lineSpacing(3)
                        .fixedSize(horizontal: false, vertical: true).padding(.top, 14)
                }

                action(p).padding(.top, 22)
                if let problem = store.message {
                    Text(problem).font(.golos(14, .medium)).foregroundStyle(Ink.red).fixedSize(horizontal: false, vertical: true).padding(.top, 8)
                }

                let units = topics(p)
                if !units.isEmpty {
                    SectionTitle(text: L("Темы по порядку", "Mavzular tartib bilan"))
                    VStack(spacing: 0) {
                        ForEach(units) { u in topicRow(u, known: known(u, in: p)) }
                    }
                    .padding(.top, 6)
                }
            } else {
                Text(L("Пакет не найден", "Paket topilmadi")).font(.golos(17)).foregroundStyle(Ink.muted).padding(.top, 20)
            }
        }
        .alert(L("Сменить пакет?", "Paket almashtirilsinmi?"), isPresented: $confirmSwitch) {
            Button(L("Сменить", "Almashtirish")) { choose() }
            Button(L("Отмена", "Bekor qilish"), role: .cancel) {}
        } message: {
            Text(L("Мишка начнёт этот пакет с первой темы.", "Ayiqcha bu paketni birinchi mavzudan boshlaydi."))
        }
        .onAppear { store.message = nil }
    }

    @ViewBuilder
    func action(_ p: PackSummary) -> some View {
        let current = store.currentPackSlug
        if current == p.slug {
            Label(L("Сейчас занимаемся", "Hozir shug‘ullanyapmiz"), systemImage: "checkmark.circle.fill")
                .font(.golos(16, .semibold)).foregroundStyle(Ink.green)
                .frame(maxWidth: .infinity, minHeight: 54)
                .overlay(Capsule().stroke(Ink.line, lineWidth: 1.5))
        } else if p.comingSoon {
            // Следующий пакет хранит план, поэтому поставить его можно, только когда план уже есть.
            if current == nil {
                InkButton(title: L("Скоро", "Tez kunda"), enabled: false) {}
            } else if store.settings.nextPackSlug == p.slug {
                VStack(alignment: .leading, spacing: 8) {
                    Text(L("Мишка начнёт его, когда закончится текущий пакет.", "Joriy paket tugagach, Ayiqcha shuni boshlaydi."))
                        .font(.golos(14)).foregroundStyle(Ink.muted).fixedSize(horizontal: false, vertical: true)
                    OutlineButton(title: L("Не ставить следующим", "Keyingisi qilmaslik")) { next(nil) }
                }
            } else {
                InkButton(title: saving ? L("Сохраняем…", "Saqlanmoqda…") : L("Поставить следующим", "Keyingisi qilish"), enabled: !saving) { next(p.slug) }
            }
        } else {
            InkButton(title: saving ? L("Сохраняем…", "Saqlanmoqda…") : L("Заниматься по этому пакету", "Shu paket bo‘yicha shug‘ullanish"), enabled: !saving) {
                if current == nil { choose() } else { confirmSwitch = true }
            }
        }
    }

    private func choose() {
        saving = true
        Task { _ = await store.choosePack(slug); saving = false }
    }

    private func next(_ value: String?) {
        saving = true
        Task { await store.setNextPack(value); saving = false }
    }

    func description(_ p: PackSummary) -> String? {
        let first = Lang.uz ? p.descriptionUz : p.descriptionRu, second = Lang.uz ? p.descriptionRu : p.descriptionUz
        if let first, !first.isEmpty { return first }
        if let second, !second.isEmpty { return second }
        return nil
    }

    /// Темы пакета. Старый сервер их не присылает — тогда для текущего пакета берём их из отчёта.
    func topics(_ p: PackSummary) -> [PackUnit] {
        if let units = p.units, !units.isEmpty { return units.sorted { $0.position < $1.position } }
        guard store.currentPackSlug == p.slug else { return [] }
        return store.report?.units.map { PackUnit(position: $0.position, titleRu: $0.titleRu, titleUz: $0.titleUz) } ?? []
    }

    /// Для текущего пакета — отметка у тем, которые ребёнок уже знает.
    func known(_ u: PackUnit, in p: PackSummary) -> Bool {
        guard store.currentPackSlug == p.slug else { return false }
        return store.report?.units.first { $0.position == u.position }?.state == "KNOWN"
    }

    func topicRow(_ u: PackUnit, known: Bool) -> some View {
        HStack(spacing: 14) {
            Text("\(u.position)").font(.golos(15, .bold)).foregroundStyle(Ink.ink)
                .frame(width: 34, height: 34)
                .background(Circle().fill(known ? Ink.honey : Ink.sky))
            Text(store.title(u.titleRu, u.titleUz)).font(.golos(16)).foregroundStyle(Ink.ink)
            Spacer(minLength: 8)
            if known {
                Image(systemName: "checkmark").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.green)
                    .accessibilityLabel(L("знает", "biladi"))
            }
        }
        .frame(minHeight: 54)
        .overlay(alignment: .bottom) { Hairline() }
    }
}

// MARK: Подписи

enum PackText {
    /// «2–5 лет · 10 тем»; чего сервер не прислал, того нет.
    static func meta(_ p: PackSummary) -> String? {
        var parts: [String] = []
        if let a = ages(p) { parts.append(a) }
        if p.unitCount > 0 { parts.append(topics(p.unitCount)) }
        return parts.isEmpty ? nil : parts.joined(separator: " · ")
    }

    static func ages(_ p: PackSummary) -> String? {
        switch (p.ageMin, p.ageMax) {
        case let (min?, max?): return L("\(min)–\(max) \(years(max))", "\(min)–\(max) yosh")
        case let (min?, nil): return L("от \(min) \(years(min))", "\(min) yoshdan")
        case let (nil, max?): return L("до \(max) \(years(max))", "\(max) yoshgacha")
        default: return nil
        }
    }

    static func topics(_ n: Int) -> String {
        L("\(n) \(ruPlural(n, "тема", "темы", "тем"))", "\(n) ta mavzu")
    }

    private static func years(_ n: Int) -> String { ruPlural(n, "год", "года", "лет") }

    static func ruPlural(_ n: Int, _ one: String, _ few: String, _ many: String) -> String {
        let a = n % 10, b = n % 100
        if a == 1 && b != 11 { return one }
        if (2...4).contains(a) && !(12...14).contains(b) { return few }
        return many
    }

    /// Обложка: полный адрес как есть, путь — от адреса сервера.
    static func coverURL(_ cover: String?, server: String) -> URL? {
        guard let cover = cover?.trimmingCharacters(in: .whitespaces), !cover.isEmpty else { return nil }
        if cover.hasPrefix("http://") || cover.hasPrefix("https://") { return URL(string: cover) }
        var base = server.trimmingCharacters(in: .whitespaces)
        while base.hasSuffix("/") { base.removeLast() }
        return URL(string: base + (cover.hasPrefix("/") ? cover : "/" + cover))
    }
}

extension Color {
    /// «#RRGGBB» или «RRGGBB»; что-то другое — nil.
    init?(hexString: String?) {
        guard var text = hexString?.trimmingCharacters(in: .whitespaces) else { return nil }
        if text.hasPrefix("#") { text.removeFirst() }
        guard text.count == 6, let value = UInt32(text, radix: 16) else { return nil }
        self.init(hex: value)
    }
}
