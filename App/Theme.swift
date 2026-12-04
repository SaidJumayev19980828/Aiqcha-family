import SwiftUI

/// Минимальный стиль: белый фон, один тёмный цвет для выбора, мёд только для прогресса.
enum Ink {
    static let bg = Color.white
    static let ink = Color(red: 0.11, green: 0.11, blue: 0.12)       // текст и выбранное
    static let quiet = Color(red: 0.54, green: 0.54, blue: 0.56)     // подписи
    static let fill = Color(red: 0.955, green: 0.955, blue: 0.965)   // невыбранное
    static let line = Color(red: 0.90, green: 0.90, blue: 0.92)      // тонкие линии
    static let honey = Color(red: 0.96, green: 0.70, blue: 0.0)      // прогресс
    static let green = Color(red: 0.24, green: 0.60, blue: 0.37)
    static let red = Color(red: 0.90, green: 0.33, blue: 0.24)
    static let blue = Color(red: 0.24, green: 0.49, blue: 0.79)

    static func kind(_ kind: String) -> Color {
        switch kind {
        case "WARMUP": honey
        case "LESSON", "CHECK": green
        case "GAME": red
        default: blue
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

extension Font {
    static func heading(_ size: CGFloat = 34) -> Font { .system(size: size, weight: .bold) }
    static func text(_ size: CGFloat, _ weight: Font.Weight = .regular) -> Font { .system(size: size, weight: weight) }
    /// Цифры тем — округлые, чтобы было по‑детски, но без лишнего.
    static func digit(_ size: CGFloat) -> Font { .system(size: size, weight: .semibold, design: .rounded) }
}

/// Подпись над группой.
struct Caption: View {
    let text: String
    var trailing: String? = nil
    var body: some View {
        HStack(alignment: .firstTextBaseline) {
            Text(text)
            Spacer()
            if let trailing { Text(trailing) }
        }
        .font(.text(15, .medium)).foregroundStyle(Ink.quiet)
        .padding(.top, 18)
    }
}

/// Сегменты: выбранный — тёмный, остальные — серые.
struct Segments<T: Hashable>: View {
    let items: [(T, String)]
    let selected: T
    let pick: (T) -> Void
    var body: some View {
        HStack(spacing: 8) {
            ForEach(items.indices, id: \.self) { i in
                let value = items[i].0, label = items[i].1
                let on = value == selected
                Button { pick(value) } label: {
                    Text(label).font(.text(16, .semibold))
                        .foregroundStyle(on ? .white : Ink.ink)
                        .frame(maxWidth: .infinity, minHeight: 48)
                        .background(on ? Ink.ink : Ink.fill, in: RoundedRectangle(cornerRadius: 14, style: .continuous))
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(on ? .isSelected : [])
            }
        }
    }
}

/// Строка-переход с тонкой линией снизу.
struct Row<Trailing: View>: View {
    let title: String
    var subtitle: String? = nil
    @ViewBuilder var trailing: Trailing
    var body: some View {
        HStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 2) {
                Text(title).font(.text(17, .medium)).foregroundStyle(Ink.ink)
                if let subtitle { Text(subtitle).font(.text(14)).foregroundStyle(Ink.quiet) }
            }
            Spacer(minLength: 8)
            trailing
        }
        .frame(minHeight: 56)
        .overlay(alignment: .bottom) { Rectangle().fill(Ink.line).frame(height: 1) }
        .contentShape(Rectangle())
    }
}

struct Chevron: View {
    var body: some View {
        Image(systemName: "chevron.right").font(.system(size: 14, weight: .semibold)).foregroundStyle(Ink.quiet.opacity(0.7))
            .accessibilityHidden(true)
    }
}

/// Тонкая полоска прогресса.
struct Progress: View {
    let value: Double
    var body: some View {
        GeometryReader { g in
            ZStack(alignment: .leading) {
                Capsule().fill(Ink.fill)
                Capsule().fill(Ink.honey).frame(width: max(6, g.size.width * min(1, max(0, value))))
            }
        }
        .frame(height: 6)
        .accessibilityHidden(true)
    }
}

/// Главная кнопка.
struct PrimaryButton: View {
    let title: String
    var enabled = true
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(title).font(.text(17, .semibold)).foregroundStyle(.white)
                .frame(maxWidth: .infinity, minHeight: 54)
                .background(Ink.ink.opacity(enabled ? 1 : 0.25), in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        }
        .buttonStyle(.plain)
        .disabled(!enabled)
    }
}

/// Поле ввода: только линия снизу.
struct LineField: View {
    let placeholder: String
    @Binding var text: String
    var body: some View {
        TextField(placeholder, text: $text)
            .font(.text(22, .medium)).foregroundStyle(Ink.ink)
            .padding(.vertical, 10)
            .overlay(alignment: .bottom) { Rectangle().fill(Ink.line).frame(height: 1) }
    }
}
