import SwiftUI
import UIKit

/// Светлый стиль: почти белый фон, цвета взяты с самого Мишки — мёд (шерсть) и голубой (шарф).
enum Ink {
    static let paper = Color(hex: 0xFAFAF7)
    static let ink = Color(hex: 0x24303D)
    static let muted = Color(hex: 0x66707C)
    static let line = Color(hex: 0xE7E5DF)
    static let honey = Color(hex: 0xF0B44C)
    static let honeyDeep = Color(hex: 0x8A5408)
    static let honeySoft = Color(hex: 0xFFF3DA)
    static let sky = Color(hex: 0xE4EEF8)
    static let scarf = Color(hex: 0x7FAEDB)
    static let blue = Color(hex: 0x3F78B5)
    static let green = Color(hex: 0x4E9E55)
    static let red = Color(hex: 0xD9503F)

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
        case "WARMUP": "Разминка"
        case "LESSON": "Урок"
        case "GAME": "Игра"
        case "STORY": "Сказка"
        case "CHECK": "Проверка"
        default: kind
        }
    }
}

extension Color {
    init(hex: UInt32) {
        self.init(red: Double((hex >> 16) & 0xFF) / 255, green: Double((hex >> 8) & 0xFF) / 255, blue: Double(hex & 0xFF) / 255)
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
    /// Почерк Мишки — только для его собственных слов.
    static func hand(_ size: CGFloat) -> Font { .custom("Caveat-Bold", size: size) }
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
    var body: some View {
        Text("ИИ").font(.golos(11, .bold)).foregroundStyle(Ink.honeyDeep)
            .padding(.horizontal, 5).padding(.vertical, 1)
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(Ink.honey, lineWidth: 1.5))
            .accessibilityLabel("Работает ИИ")
    }
}

/// Подчёркивание «от руки».
struct HandUnderline: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.move(to: CGPoint(x: r.minX + 2, y: r.maxY - 4))
        p.addCurve(to: CGPoint(x: r.maxX - 2, y: r.minY + 4),
                   control1: CGPoint(x: r.minX + r.width * 0.3, y: r.minY + 2),
                   control2: CGPoint(x: r.minX + r.width * 0.6, y: r.maxY))
        return p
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
            if gear { GearLink() }
        }
    }
}

struct GearLink: View {
    var body: some View {
        NavigationLink { SettingsScreen() } label: {
            Image(systemName: "gearshape").font(.system(size: 21, weight: .regular)).foregroundStyle(Ink.ink)
                .frame(width: 44, height: 44)
        }
        .accessibilityLabel("Настройки")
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
        .accessibilityValue(configuration.isOn ? "включено" : "выключено")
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
    @Environment(\.dismiss) private var dismiss
    var title = "Назад"
    var body: some View {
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
    @ViewBuilder var content: Content
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                if back { BackLink().padding(.bottom, 2) }
                content
            }
            .padding(.horizontal, 24).padding(.top, 8).padding(.bottom, 32)
        }
        .scrollIndicators(.hidden)
        .background(Ink.paper.ignoresSafeArea())
        .toolbar(.hidden, for: .navigationBar)
    }
}
