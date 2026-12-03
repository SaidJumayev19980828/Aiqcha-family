import SwiftUI

/// Стиль «тетрадь Мишки»: крафт-бумага, вырезанные листки, чернила.
enum Ink {
    static let kraft = Color(red: 0.79, green: 0.64, blue: 0.42)   // фон
    static let paper = Color(red: 0.98, green: 0.96, blue: 0.92)   // светлый листок
    static let card = Color(red: 0.89, green: 0.81, blue: 0.65)    // приглушённый листок
    static let ink = Color(red: 0.17, green: 0.11, blue: 0.07)
    static let honey = Color(red: 0.95, green: 0.69, blue: 0.12)
    static let green = Color(red: 0.18, green: 0.42, blue: 0.25)
    static let red = Color(red: 0.76, green: 0.23, blue: 0.15)
    static let blue = Color(red: 0.24, green: 0.50, blue: 0.72)
    static let tape = Color(red: 0.94, green: 0.89, blue: 0.75)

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
    /// Рукописные заголовки. Пока системный округлый шрифт; свой шрифт подключим отдельно.
    static func hand(_ size: CGFloat) -> Font { .system(size: size, weight: .heavy, design: .rounded) }
    static func text(_ size: CGFloat, _ weight: Font.Weight = .medium) -> Font { .system(size: size, weight: weight) }
}

/// Неровная рамка, как вырезанная ножницами.
struct Cut: Shape {
    func path(in r: CGRect) -> Path {
        var p = Path()
        p.addRoundedRect(in: r, cornerRadii: .init(topLeading: 14, bottomLeading: 20, bottomTrailing: 12, topTrailing: 18))
        return p
    }
}

struct PaperCard: ViewModifier {
    var color = Ink.paper
    var tilt: Double = 0
    var tape = false
    func body(content: Content) -> some View {
        content
            .background(Rectangle().fill(color).shadow(color: Ink.ink.opacity(0.2), radius: 0, x: 3, y: 4))
            .overlay(alignment: .top) {
                if tape { Rectangle().fill(Ink.tape.opacity(0.9)).frame(width: 70, height: 20).rotationEffect(.degrees(-4)).offset(x: -70, y: -10) }
            }
            .rotationEffect(.degrees(tilt))
    }
}

extension View {
    func paper(_ color: Color = Ink.paper, tilt: Double = 0, tape: Bool = false) -> some View {
        modifier(PaperCard(color: color, tilt: tilt, tape: tape))
    }
}

/// Кнопка-наклейка: выбранная — светлая с чернильной рамкой.
struct Sticker: View {
    let text: String
    let on: Bool
    var fill = Ink.paper
    let action: () -> Void
    var body: some View {
        Button(action: action) {
            Text(text).font(.hand(16)).foregroundStyle(Ink.ink)
                .frame(maxWidth: .infinity, minHeight: 46)
                .background(on ? fill : Ink.card, in: Cut())
                .overlay(Cut().stroke(on ? Ink.ink : .clear, lineWidth: 2.5))
        }
        .accessibilityAddTraits(on ? .isSelected : [])
    }
}

/// Баночка мёда: чем больше минут, тем полнее.
struct Jar: View {
    let fill: Double
    var body: some View {
        ZStack(alignment: .top) {
            RoundedRectangle(cornerRadius: 9).fill(.white)
                .overlay(alignment: .bottom) { Rectangle().fill(Ink.honey).frame(height: 30 * fill) }
                .clipShape(RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(Ink.ink, lineWidth: 2))
                .frame(width: 30, height: 30).padding(.top, 6)
            RoundedRectangle(cornerRadius: 3).fill(Ink.red)
                .overlay(RoundedRectangle(cornerRadius: 3).stroke(Ink.ink, lineWidth: 2))
                .frame(width: 20, height: 8)
        }
        .accessibilityHidden(true)
    }
}
