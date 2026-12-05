import SwiftUI

/// Вход → PIN-код → знакомство → основное приложение с пятью вкладками.
/// Поверх всего — замок (PIN после 15 минут вне приложения) и шторка для переключателя приложений.
struct RootView: View {
    @EnvironmentObject var store: Store
    @Environment(\.scenePhase) private var phase
    /// Приложение не на виду: в переключателе приложений вместо данных — Мишка.
    @State private var cover = false
    /// Окно поверх приложения не получилось сделать: замок рисуется прямо здесь.
    @State private var noWindow = false
    var body: some View {
        Group {
            if !store.signedIn {
                NavigationStack { LoginScreen() }
            } else if !store.hasPin {
                PinSetupScreen()
            } else if !store.onboarded {
                NavigationStack { IntroduceScreen() }
            } else {
                MainTabs()
            }
        }
        .tint(Ink.ink)
        // Данные под замком и шторкой не видны с первого кадра; сам замок — в окне поверх всего (LockWindow).
        .overlay {
            if store.locked && noWindow { PinLockScreen() }
            else if store.locked || cover { PrivacyCover() }
        }
        .task { await store.start() }
        .onAppear { syncLock() }
        .onChange(of: store.locked) { _, _ in syncLock() }
        .onChange(of: phase) { _, now in
            store.sceneChanged(now)
            cover = now != .active
            syncLock(cover: now != .active)
            // Вернулись в приложение — данные с сервера могли измениться (ребёнок прошёл занятие).
            if now == .active { Task { await store.refresh() } }
        }
    }

    private func syncLock(cover: Bool? = nil) {
        noWindow = !LockWindow.shared.update(store: store, cover: cover ?? self.cover)
    }
}

enum AppTab: String, CaseIterable {
    case today, plan, packs, progress, chat

    var title: String {
        switch self {
        case .today: L("Сегодня", "Bugun")
        case .plan: L("План", "Reja")
        case .packs: L("Пакеты", "Paketlar")
        case .progress: L("Прогресс", "Natijalar")
        case .chat: L("Поддержка", "Yordam")
        }
    }
    var icon: String {
        switch self {
        case .today: "sun.max"
        case .plan: "calendar"
        case .packs: "square.stack.3d.up"
        case .progress: "chart.bar"
        case .chat: "bubble.left.and.bubble.right"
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
                case .packs: PacksCatalog()
                case .chat: ChatScreen()
                }
            }
            .safeAreaInset(edge: .bottom, spacing: 0) { TabBar(tab: $tab) }
        }
    }
}

struct TabBar: View {
    @EnvironmentObject var store: Store
    @Binding var tab: AppTab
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
                            Text(t.title).font(.golos(11, on ? .bold : .medium))
                                .foregroundStyle(on ? Ink.ink : Ink.muted)
                        }
                        .frame(maxWidth: .infinity, minHeight: 54)
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityLabel(t.title)
                    .accessibilityAddTraits(on ? .isSelected : [])
                }
            }
            .padding(.horizontal, 4).padding(.top, 6)
        }
        .background(Ink.paper.ignoresSafeArea(edges: .bottom))
    }
}
