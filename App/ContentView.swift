import Accessibility
import SwiftUI

struct ContentView: View {
    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.system
    @State private var tab = AppTab.dictionary
    /// 更新後第一次打開要跳的新功能卡片
    @State private var whatsNew = WhatsNew.pending
    /// 設定頁推進「所有成就」（一次拿到好幾張時，點上面那一條直接去）
    @State private var showAllAchievements = false
    /// 上面滑下來那一條裡的貼紙；空的就是沒有那一條
    @State private var banner: [Achievement] = []
    /// 點了那一條（只有一張時）打開的詳情
    @State private var bannerDetail: Achievement?
    /// 有拿到了還沒看過的：設定分頁上一個小紅點
    @State private var hasFresh = !Achievements.latest.fresh.isEmpty

    var body: some View {
        tabs
            .overlay(alignment: .top) {
                if !banner.isEmpty {
                    AchievementBanner(achievements: banner, onTap: openBanner)
                        .padding(.horizontal, Metric.screenMargin)
                        .padding(.top, Gap.s1)
                        .transition(bannerTransition)
                }
            }
            .tint(Brand.theme.strong)
            .sheet(item: $whatsNew, onDismiss: WhatsNew.clearPending) { release in
                WhatsNewCard(release: release) { whatsNew = nil }
            }
            .fullScreenCover(item: $bannerDetail) { achievement in
                AchievementDetailView(achievement: achievement)
            }
            // 設定頁選的外觀，選完立刻生效
            .preferredColorScheme(appearance.colorScheme)
            // 回到前景：鍵盤這段時間學到的詞跟 iCloud 對一次（沒打開同步時不做事）；成就算一次
            .onChange(of: scenePhase) {
                if scenePhase == .active {
                    DictionarySync.sync()
                    Achievements.check()
                }
            }
            .task {
                Achievements.check()
            }
            // iCloud 合併、匯入、清除之後字典變了：成就再算一次
            .onReceive(NotificationCenter.default.publisher(for: DictionarySync.didChangeLocal)) { _ in
                Achievements.check()
            }
            .onReceive(NotificationCenter.default.publisher(for: Achievements.didChange)) { _ in
                hasFresh = !Achievements.latest.fresh.isEmpty
            }
            .onReceive(NotificationCenter.default.publisher(for: Achievements.didUnlock), perform: showBanner)
            // 那一條幾秒後自己收；又拿到新的就重新計時
            .task(id: banner) {
                guard !banner.isEmpty else { return }
                try? await Task.sleep(for: .seconds(AchievementMotion.bannerSeconds))
                guard !Task.isCancelled else { return }
                withAnimation(reduceMotion ? nil : AchievementMotion.banner) {
                    banner = []
                }
            }
    }

    private var tabs: some View {
        // 系統的分頁列藏起來，換成 Domy 的懸浮膠囊分頁列（疊在最上層）
        TabView(selection: $tab) {
            DictionaryView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.dictionary)
            ClipboardView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.clipboard)
            ThemeView()
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.themes)
            SettingsView(showAllAchievements: $showAllAchievements)
                .toolbar(.hidden, for: .tabBar)
                .tag(AppTab.settings)
        }
        // 分頁列後面的淡出：疊在內容上、分頁列下（後面的 overlay 疊在前面的上面）；鍵盤叫出來時一樣留在原位
        .overlay {
            VStack {
                Spacer()
                DomyTabBar.fade
            }
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
        .overlay {
            VStack {
                Spacer()
                DomyTabBar(selection: $tab, dot: hasFresh ? .settings : nil)
                    .padding(.bottom, Metric.tabBarBottom)
            }
            // 鍵盤叫出來時分頁列留在原位，不跟著被推到鍵盤上面
            .ignoresSafeArea(.keyboard, edges: .bottom)
        }
    }

    /// 減少動態開著：淡入淡出，不滑
    private var bannerTransition: AnyTransition {
        reduceMotion ? AnyTransition.opacity : AnyTransition.move(edge: .top).combined(with: .opacity)
    }

    /// 新拿到了：上面滑下一條。新功能卡開著的那次不出（小紅點照樣有）；出了這次就不跳評分
    private func showBanner(_ note: Notification) {
        let ids = note.userInfo?[Achievements.newIDsKey] as? [String] ?? []
        let found = ids.compactMap(Achievement.named)
        guard whatsNew == nil, !found.isEmpty else { return }
        ReviewPrompt.hold()
        let merged = banner + found.filter { !banner.contains($0) }
        withAnimation(reduceMotion ? nil : AchievementMotion.banner) {
            banner = merged
        }
        AccessibilityNotification.Announcement(AchievementText.bannerTitle(merged)).post()
    }

    /// 點了那一條：一張就打開那張（貼上來），好幾張就去所有成就
    private func openBanner() {
        let tapped = banner
        withAnimation(reduceMotion ? nil : AchievementMotion.banner) {
            banner = []
        }
        if tapped.count == 1, let one = tapped.first {
            bannerDetail = one
        } else {
            tab = .settings
            showAllAchievements = true
        }
    }
}
