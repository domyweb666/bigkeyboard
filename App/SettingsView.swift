import SwiftUI

/// 設定：照《蔬菜家族 App 共用基本元素規格》的標準結構排——
/// 頂端狀態卡 → 成就（入口 A：深綠卡，接在狀態卡下面）→
/// 豆鍵自己的「鍵盤」（空白鍵、按鍵震動、鍵帽立體感、按鍵聲＋音量；這兩塊在 KeyboardSettingsSection.swift）
/// → 一般 → 資料（DataSettingsSection）→ 購買 → 支援 → 關於 → 版本頁尾。
/// 值沒填（VeggieConfig 是 nil）的那一列整列隱藏
struct SettingsView: View {
    /// 推進「所有成就」：成就那一區的「所有成就」、上面那一條（一次拿到好幾張）都走這個
    @Binding var showAllAchievements: Bool
    @AppStorage(SpaceKeySetting.storageKey, store: SpaceKeySetting.defaults)
    private var spaceSelectsFirstCandidate = false
    @AppStorage(KeyHapticSetting.storageKey, store: SpaceKeySetting.defaults)
    private var keyHaptics = false
    @AppStorage(KeyDepthSetting.storageKey, store: SpaceKeySetting.defaults)
    private var raisedKeys = false
    @AppStorage(KeySoundStyle.storageKey, store: SpaceKeySetting.defaults)
    private var keySound = KeySoundStyle.system
    @AppStorage(KeySoundVolume.storageKey, store: SpaceKeySetting.defaults)
    private var keySoundVolume = KeySoundVolume.defaultDecibels
    @AppStorage(Appearance.storageKey) private var appearance = Appearance.system
    @Environment(\.openURL) private var openURL
    @Environment(\.scenePhase) private var scenePhase

    @State private var restoring = false
    @State private var showMail = false
    @State private var toast: String?
    /// 鍵盤最後一次用到字典的時間；nil＝還沒收到鍵盤的資料（多半是沒開完全取用）
    @State private var keyboardSeen: Date?

    private let config = VeggieConfig.current

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Gap.s6 + Gap.s1) {
                    VStack(alignment: .leading, spacing: Gap.s4) {
                        DomyTitle("設定")
                        KeyboardStatusCard(seen: keyboardSeen)
                    }
                    AchievementsEntry {
                        showAllAchievements = true
                    }
                    KeyboardSettingsSection(
                        keyboardSeen: keyboardSeen,
                        spaceSelectsFirstCandidate: $spaceSelectsFirstCandidate,
                        keyHaptics: $keyHaptics,
                        raisedKeys: $raisedKeys,
                        keySound: $keySound,
                        keySoundVolume: $keySoundVolume
                    )
                    generalSection
                    DataSettingsSection(
                        spaceSelectsFirstCandidate: $spaceSelectsFirstCandidate,
                        appearance: $appearance,
                        show: show
                    )
                    purchaseSection
                    supportSection
                    aboutSection
                    VeggieFooter(show: show)
                }
                .padding(.horizontal, Metric.screenMargin)
                .padding(.top, PageMetric.titleTop)
            }
            .background(Brand.theme.canvas)
            .tabBarClearance()
            .toolbar(.hidden, for: .navigationBar)
            .navigationDestination(isPresented: $showAllAchievements) {
                AchievementsView()
            }
        }
        .overlay(alignment: .top) {
            if let toast {
                Text(toast)
                    .font(Typo.callout.font)
                    .foregroundStyle(Ink.textPrimary)
                    .padding(.horizontal, Gap.s4)
                    .padding(.vertical, Gap.s2)
                    .background(Ink.surface, in: Capsule())
                    .domyShadow(DomyTokens.Elevation.level2)
                    .padding(.top, Gap.s2)
                    .transition(.opacity)
            }
        }
        // 跟字典頁一樣：出現時直接讀；回到前景、清除資料或 iCloud 合併後排在檔案佇列後面讀
        .onAppear(perform: reloadKeyboardSeen)
        .onReceive(NotificationCenter.default.publisher(for: DictionarySync.didChangeLocal)) { _ in
            reloadKeyboardSeenInBackground()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                reloadKeyboardSeenInBackground()
            }
        }
    }

    /// 頁面出現時先讀 App Group 記的時間（很快，不會先閃警示卡），
    /// 整本字典排到背景讀，切到設定頁不會頓一下
    private func reloadKeyboardSeen() {
        if let saved = SpaceKeySetting.defaults?.object(forKey: KeyboardSeen.storageKey) as? Date {
            keyboardSeen = saved
        }
        reloadKeyboardSeenInBackground()
    }

    /// 排在還沒寫完的字典檔後面讀，讀好再換畫面
    private func reloadKeyboardSeenInBackground() {
        DictionarySync.fileQueue.async {
            let seen = KeyboardSeen.date(in: UserDictionary.load())
            DispatchQueue.main.async {
                keyboardSeen = seen
            }
        }
    }

    // MARK: - 一般

    private var generalSection: some View {
        DomySection("一般") {
            Menu {
                Picker(VeggieText.appearance, selection: $appearance) {
                    ForEach(Appearance.allCases) { option in
                        Text(option.title).tag(option)
                    }
                }
            } label: {
                VeggieRow(
                    icon: "circle.lefthalf.filled",
                    title: VeggieText.appearance,
                    value: appearance.title,
                    accessory: .push
                )
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 購買

    private var purchaseSection: some View {
        DomySection("購買") {
            Button {
                Task { await restore() }
            } label: {
                VeggieRow(icon: "arrow.clockwise", title: VeggieText.restore, value: restoring ? "恢復中…" : nil)
            }
            .buttonStyle(.plain)
            .disabled(restoring)
        }
    }

    private func restore() async {
        restoring = true
        let owned = await ThemePurchases.restore()
        restoring = false
        switch owned {
        case .none:
            show(VeggieText.errorGeneric)
        case let .some(set) where set.isEmpty:
            show(VeggieText.restoreNone)
        case .some:
            show(VeggieText.restoreSuccess)
        }
    }

    // MARK: - 支援

    private var supportSection: some View {
        DomySection("支援") {
            NavigationLink {
                GuidePage()
            } label: {
                VeggieRow(icon: "questionmark.circle", title: "使用說明", accessory: .push)
            }
            .buttonStyle(.plain)
            if let email = config.supportEmail {
                DomyDivider()
                Button {
                    if Feedback.canUseMailSheet {
                        showMail = true
                    } else if let url = Feedback.mailtoURL(to: email) {
                        openURL(url)
                    }
                } label: {
                    VeggieRow(icon: "envelope", title: VeggieText.feedback, accessory: .push)
                }
                .buttonStyle(.plain)
                .sheet(isPresented: $showMail) {
                    FeedbackMailView(recipient: email) { showMail = false }
                }
            }
            if let url = config.writeReviewURL {
                DomyDivider()
                Link(destination: url) {
                    VeggieRow(icon: "star", title: VeggieText.rate, accessory: .external)
                }
                .buttonStyle(.plain)
            }
            if let url = config.appStoreURL {
                DomyDivider()
                ShareLink(item: url, message: Text("我在用\(config.name)：\(config.tagline)")) {
                    VeggieRow(icon: "square.and.arrow.up.on.square", title: VeggieText.share, accessory: .external)
                }
                .buttonStyle(.plain)
            }
            DomyDivider()
            NavigationLink {
                WhatsNewHistoryView()
            } label: {
                VeggieRow(icon: "gift", title: VeggieText.whatsNew, accessory: .push)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 關於

    private var aboutSection: some View {
        DomySection("關於") {
            if !VeggieApp.others.isEmpty {
                NavigationLink {
                    VeggieFamilyView()
                } label: {
                    VeggieRow(icon: "leaf", title: VeggieText.family, accessory: .push)
                }
                .buttonStyle(.plain)
                DomyDivider()
            }
            if let url = config.privacyURL {
                Link(destination: url) {
                    VeggieRow(icon: "hand.raised", title: VeggieText.privacy, accessory: .external)
                }
                .buttonStyle(.plain)
                DomyDivider()
            }
            NavigationLink {
                LicensesView()
            } label: {
                VeggieRow(icon: "doc.text", title: VeggieText.licenses, accessory: .push)
            }
            .buttonStyle(.plain)
        }
    }

    // MARK: - 小工具

    /// 上方跳一下提示，兩秒後收起
    private func show(_ text: String) {
        withAnimation { toast = text }
        Task {
            try? await Task.sleep(for: .seconds(2))
            withAnimation {
                if toast == text {
                    toast = nil
                }
            }
        }
    }
}
