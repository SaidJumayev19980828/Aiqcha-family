import SwiftUI
import UIKit

/// Язык интерфейса: русский или узбекский. Меняется вместе с языком Мишки в настройках.
enum Lang {
    static var uz = UserDefaults.standard.string(forKey: "lang") == "uz"
}

/// Строка на текущем языке.
func L(_ ru: String, _ uz: String) -> String { Lang.uz ? uz : ru }

/// Светлый стиль: почти белый фон, цвета взяты с самого Мишки — мёд (шерсть) и голубой (шарф).
enum Ink {
    // Каждый цвет — пара: светлая тема / тёмная тема.
    static let paper = Color(light: 0xFAFAF7, dark: 0x15181D)
    static let ink = Color(light: 0x24303D, dark: 0xEDEFF2)
    static let muted = Color(light: 0x66707C, dark: 0x9BA4AF)
    static let line = Color(light: 0xE7E5DF, dark: 0x2B3038)
    static let honey = Color(light: 0xF0B44C, dark: 0xF0B44C)
    static let honeyDeep = Color(light: 0x8A5408, dark: 0xF3C673)
    static let honeySoft = Color(light: 0xFFF3DA, dark: 0x33291A)
    static let sky = Color(light: 0xE4EEF8, dark: 0x1D2835)
    static let scarf = Color(light: 0x7FAEDB, dark: 0x7FAEDB)
    static let blue = Color(light: 0x3F78B5, dark: 0x86B6EA)
    static let green = Color(light: 0x4E9E55, dark: 0x62BE6B)
    static let red = Color(light: 0xD9503F, dark: 0xF07A69)
    /// Поле ввода и пузыри: на светлой — белое, на тёмной — чуть светлее фона.
    static let field = Color(light: 0xFFFFFF, dark: 0x1F232A)

    static func kind(_ kind: String) -> Color {
        switch kind {
        case "WARMUP": honey
        case "LESSON", "CHECK": green
        case "GAME": red
        default: scarf
        }
    }
    static func kindName(_ kind: String) -> String {
        switch kind {
        case "WARMUP": L("Разминка", "Badantarbiya")
        case "LESSON": L("Урок", "Dars")
        case "GAME": L("Игра", "O‘yin")
        case "STORY": L("Сказка", "Ertak")
        case "CHECK": L("Проверка", "Tekshiruv")
        default: kind
        }
    }
}

extension UIColor {
    convenience init(hex: UInt32) {
        self.init(red: CGFloat((hex >> 16) & 0xFF) / 255, green: CGFloat((hex >> 8) & 0xFF) / 255, blue: CGFloat(hex & 0xFF) / 255, alpha: 1)
    }
}

extension Color {
    init(hex: UInt32) { self.init(uiColor: UIColor(hex: hex)) }
    /// Цвет, который сам меняется вместе с темой.
    init(light: UInt32, dark: UInt32) {
        self.init(uiColor: UIColor { $0.userInterfaceStyle == .dark ? UIColor(hex: dark) : UIColor(hex: light) })
    }
}

extension Font {
    /// Golos Text — основной шрифт.
    static func golos(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font {
        let name: String
        if weight == .medium { name = "GolosText-Medium" }
        else if weight == .semibold { name = "GolosText-SemiBold" }
        else if weight == .bold { name = "GolosText-Bold" }
        else if weight == .heavy || weight == .black { name = "GolosText-ExtraBold" }
        else { name = "GolosText-Regular" }
        return .custom(name, size: size)
    }
}

/// Картинки, лежащие в приложении (Мишка, кадры из мультиков).
struct Picture: View {
    let name: String
    var body: some View {
        if let ui = UIImage(named: name) {
            Image(uiImage: ui).resizable()
        } else {
            Color.clear
        }
    }
}

/// Пометка «ИИ»: показывается рядом со всем, что делает ИИ.
struct AITag: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let _ = store.lang
        Text(L("ИИ", "SI")).font(.golos(11, .bold)).foregroundStyle(Ink.honeyDeep)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Ink.honey, lineWidth: 1.5))
            .accessibilityLabel(L("Работает ИИ", "Sun’iy intellekt ishlaydi"))
    }
}

/// Заголовок экрана с шестерёнкой настроек справа.
struct Header: View {
    let title: String
    var gear = true
    var body: some View {
        HStack(alignment: .center) {
            Text(title).font(.golos(32, .heavy)).foregroundStyle(Ink.ink)
            Spacer()
            if gear { HeaderIcons() }
        }
    }
}

/// Справа в заголовке: новости (колокольчик со счётчиком непрочитанного) и настройки.
struct HeaderIcons: View {
    var body: some View {
        HStack(spacing: 0) {
            NewsLink()
            GearLink()
        }
    }
}

struct NewsLink: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let _ = store.lang
        NavigationLink { NewsScreen(pushed: true) } label: {
            Image(systemName: "bell").font(.system(size: 20, weight: .regular)).foregroundStyle(Ink.ink)
                .frame(width: 44, height: 44)
                .overlay(alignment: .topTrailing) {
                    if store.unreadNews > 0 {
                        Text("\(store.unreadNews)").font(.golos(10, .bold)).foregroundStyle(Ink.ink)
                            .frame(minWidth: 16, minHeight: 16)
                            .background(Circle().fill(Ink.honey))
                            .offset(x: -4, y: 6)
                    }
                }
        }
        .accessibilityLabel(store.unreadNews > 0 ? L("Новости, новых: \(store.unreadNews)", "Yangiliklar, yangi: \(store.unreadNews)") : L("Новости", "Yangiliklar"))
    }
}

struct GearLink: View {
    @EnvironmentObject var store: Store
    var body: some View {
        let _ = store.lang
        NavigationLink { SettingsScreen() } label: {
            Image(systemName: "gearshape").font(.system(size: 21, weight: .regular)).foregroundStyle(Ink.ink)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel(L("Настройки", "Sozlamalar"))
    }
}

struct SectionTitle: View {
    let text: String
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text).font(.golos(17, .bold)).foregroundStyle(Ink.ink)
            Spacer()
            if let trailing { Text(trailing).font(.golos(14)).foregroundStyle(Ink.muted) }
        }
        .padding(.top, 22)
    }
}

/// Кнопки-пилюли выбора: выбранная залита тёмным.
struct Chips<T: Hashable>: View {
    let items: [(T, String)]
    let selected: T
    let pick: (T) -> Void
    var body: some View {
        HStack(spacing: 8) {
            ForEach(items.indices, id: \.self) { i in
                let value = items[i].0
                let on = value == selected
                Button { pick(value) } label: {
                    Text(items[i].1).font(.golos(16, .semibold))
                        .foregroundStyle(on ? Ink.paper : Ink.ink)
                        .padding(.horizontal, 18).frame(height: 46)
                        .background(Capsule().fill(on ? Ink.ink : Color.clear))
                        .overlay(Capsule().stroke(on ? Ink.ink : Ink.line, lineWidth: 1.5))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
            Spacer(minLength: 0)
        }
        .padding(.top, 10)
    }
}

struct Hairline: View {
    var body: some View { Rectangle().fill(Ink.line).frame(height: 1) }
}

/// Главная кнопка.
struct InkButton: View {
    let title: String
    var enabled = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.golos(16, .semibold)).foregroundStyle(Ink.paper)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Capsule().fill(Ink.ink.opacity(enabled ? 1 : 0.25)))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

struct OutlineButton: View {
    let title: String
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.golos(16, .semibold)).foregroundStyle(Ink.ink)
                .frame(maxWidth: .infinity, minHeight: 54)
                .overlay(Capsule().stroke(Ink.line, lineWidth: 1.5))
        }
        .buttonStyle(.plain)
    }
}

/// Поле ввода: только линия снизу.
struct LineField: View {
    let label: String
    let placeholder: String
    @Binding var text: String
    var keyboard: UIKeyboardType = .default
    var body: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text(label).font(.golos(15, .semibold)).foregroundStyle(Ink.muted)
            TextField(placeholder, text: $text)
                .keyboardType(keyboard)
                .textInputAutocapitalization(keyboard == .default ? .words : .never)
                .autocorrectionDisabled()
                .font(.golos(22, .bold)).foregroundStyle(Ink.ink)
                .padding(.vertical, 8)
            Hairline()
        }
    }
}

/// Переключатель в цветах приложения.
struct InkToggleStyle: ToggleStyle {
    var onColor = Ink.green
    func makeBody(configuration: Configuration) -> some View {
        Button { configuration.isOn.toggle() } label: {
            HStack {
                configuration.label
                Spacer(minLength: 12)
                Capsule().fill(configuration.isOn ? onColor : Ink.line)
                    .frame(width: 52, height: 32)
                    .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                        Circle().fill(.white).frame(width: 26, height: 26).padding(3)
                            .shadow(color: Ink.ink.opacity(0.25), radius: 1, y: 1)
                    }
                    .animation(.easeOut(duration: 0.15), value: configuration.isOn)
            }
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityValue(configuration.isOn ? L("включено", "yoqilgan") : L("выключено", "o‘chirilgan"))
    }
}

/// Маленький круглый портрет Мишки.
struct BearAvatar: View {
    var size: CGFloat = 34
    var body: some View {
        Picture(name: "bear_head").scaledToFill()
            .frame(width: size, height: size, alignment: .top)
            .background(Ink.sky)
            .clipShape(Circle())
            .accessibilityHidden(true)
    }
}

struct BackLink: View {
    @EnvironmentObject var store: Store
    @Environment(\.dismiss) private var dismiss
    var title = L("Назад", "Orqaga")
    var body: some View {
        let _ = store.lang
        Button { dismiss() } label: {
            HStack(spacing: 6) {
                Image(systemName: "chevron.left").font(.system(size: 15, weight: .semibold))
                Text(title).font(.golos(16, .semibold))
            }
            .foregroundStyle(Ink.blue).frame(minHeight: 44)
        }
        .buttonStyle(.plain)
    }
}

/// Общая подложка экрана: светлый фон, прокрутка, отступы.
struct Screen<Content: View>: View {
    var back: Bool = false
    /// Экран с данными с сервера: потянуть вниз — загрузить свежие; они же загружаются,
    /// когда экран открывается и когда родитель возвращается в приложение.
    var refresh: Bool = false
    /// Ещё и раз в минуту, пока экран открыт и приложение на виду. Загрузка при открытии — тоже.
    var live: Bool = false
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if back { BackLink().padding(.bottom, 2) }
                content
            }
            .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 32)
        }
        .modifier(PullToRefresh(on: refresh))
        .modifier(KeepFresh(on: refresh || live, every: live ? 60 : nil))
        .scrollIndicators(.hidden)
        // Полоса под часами и батареей: прокрученный текст не должен на них наезжать.
        .overlay(alignment: .top) {
            GeometryReader { g in
                Ink.paper.frame(height: g.safeAreaInsets.top).offset(y: -g.safeAreaInsets.top)
            }
            .allowsHitTesting(false)
        }
        .background(Ink.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}

/// Потянуть экран вниз — загрузить свежие данные с сервера.
struct PullToRefresh: ViewModifier {
    let on: Bool
    @EnvironmentObject var store: Store
    @ViewBuilder func body(content: Content) -> some View {
        if on { content.refreshable { await store.refresh() } } else { content }
    }
}

/// Свежие данные, пока экран открыт: сразу при открытии, при возвращении в приложение
/// и, если задано, каждые `every` секунд, пока приложение на виду. Лишние загрузки отсекает сам Store.
struct KeepFresh: ViewModifier {
    let on: Bool
    var every: Double?
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    @ViewBuilder func body(content: Content) -> some View {
        if on {
            content.task(id: phase) {
                guard phase == .active else { return }
                await store.refresh()
                guard let every else { return }
                while !Task.isCancelled {
                    try? await Task.sleep(nanoseconds: UInt64(every * 1_000_000_000))
                    if Task.isCancelled { return }
                    await store.refresh()
                }
            }
        } else {
            content
        }
    }
}
