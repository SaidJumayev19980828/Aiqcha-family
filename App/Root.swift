import SwiftUI

/// Вход → знакомство → основное приложение с пятью вкладками.
struct RootView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    var body: some View {
        Group {
            if !store.signedIn {
                NavigationStack { LoginScreen() }
            } else if !store.onboarded {
                NavigationStack { IntroduceScreen() }
            } else {
                MainTabs()
            }
        }
        .tint(Ink.ink)
        .task { await store.start() }
        // Вернулись в приложение — данные с сервера могли измениться (ребёнок прошёл занятие).
        .onChange(of: phase) { _, now in
            if now == .active { Task { await store.refresh() } }
        }
    }
}

enum AppTab: String, CaseIterable {
    case today, plan, progress, chat, news

    var title: String {
        switch self {
        case .today: L("Сегодня", "Bugun")
        case .plan: L("План", "Reja")
        case .progress: L("Прогресс", "Natijalar")
        case .chat: L("Поддержка", "Yordam")
        case .news: L("Новости", "Yangiliklar")
        }
    }
    var icon: String {
        switch self {
        case .today: "sun.max"
        case .plan: "calendar"
        case .progress: "chart.bar"
        case .chat: "bubble.left.and.bubble.right"
        case .news: "bell"
        }
    }
}

struct MainTabs: View {
    @EnvironmentObject var store: Store
    @State var tab: AppTab = .today
    var body: some View {
        let _ = store.lang
        NavigationStack {
            Group {
                switch tab {
                case .today: TodayScreen()
                case .plan: PlanScreen()
                case .progress: ProgressScreen()
                case .chat: ChatScreen()
                case .news: NewsScreen()
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { TabBar(tab: $tab) }
        }
    }
}

struct TabBar: View {
    @EnvironmentObject var store: Store
    @Binding var tab: AppTab
    var unreadNews = 2
    var body: some View {
        let _ = store.lang
        VStack(spacing: 0) {
            Hairline()
            HStack(spacing: 0) {
                ForEach(AppTab.allCases, id: \.self) { t in
                    let on = t == tab
                    Button { tab = t } label: {
                        VStack(spacing: 3) {
                            Image(systemName: on && t != .plan ? t.icon + ".fill" : t.icon)
                                .font(.system(size: 21, weight: on ? .semibold : .regular))
                                .foregroundStyle(on ? Ink.ink : Ink.muted)
                                .frame(height: 26)
                                .overlay(alignment: .topTrailing) {
                                    if t == .news && !on && unreadNews > 0 {
                                        Text("\(unreadNews)").font(.golos(10, .bold)).foregroundStyle(Ink.ink)
                                            .frame(minWidth: 16, minHeight: 16)
                                            .background(Circle().fill(Ink.honey))
                                            .offset(x: 10, y: -4)
                                    }
                                }
                            Text(t.title).font(.golos(11, on ? .bold : .medium))
                                .foregroundStyle(on ? Ink.ink : Ink.muted)
                        }
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t == .news && unreadNews > 0 ? L("\(t.title), новых: \(unreadNews)", "\(t.title), yangi: \(unreadNews)") : t.title)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.horizontal, 4).padding(.top, 6)
        }
        .background(Ink.paper.ignoresSafeArea(edges: .bottom))
    }
}
