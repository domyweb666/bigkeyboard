import SwiftUI

/// 設定：照《蔬菜家族 App 共用基本元素規格》的標準結構排——
/// 成就（入口 A，2026-12-09 定案放最上面）→
/// 豆鍵自己的（空白鍵、按鍵震動、鍵帽立體感、按鍵聲）→ 一般 → 資料（DataSettingsSection）→
/// 購買 → 支援 → 關於 → 版本頁尾。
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

    @State private var restoring = false
    @State private var showMail = false
    @State private var toast: String?

    private let config = VeggieConfig.current

    var body: some View {
        NavigationStack {
            ScrollView {
                VStack(alignment: .leading, spacing: Gap.s6) {
                    DomyTitle("設定")
                    AchievementsEntry {
                        showAllAchievements = true
                    }
                    spaceSection
                    keySection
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
    }

    // MARK: - 豆鍵自己的

    private var spaceSection: some View {
        DomySection("空白鍵") {
            VeggieToggleRow(icon: "space", title: "空白鍵直接選第一個字", isOn: $spaceSelectsFirstCandidate)
        }
    }

    private var keySection: some View {
        DomySection("按鍵") {
            VeggieToggleRow(icon: "iphone.radiowaves.left.and.right", title: "按鍵震動", isOn: $keyHaptics)
            DomyDivider()
            VeggieToggleRow(icon: "square.stack.3d.up", title: "鍵帽立體感", isOn: $raisedKeys)
            DomyDivider()
            Menu {
                Picker("按鍵聲", selection: $keySound) {
                    ForEach(KeySoundPreview.available) { option in
                        Text(option.title).tag(option)
                    }
                }
            } label: {
                VeggieRow(icon: "speaker.wave.2", title: "按鍵聲", value: keySound.title, accessory: .push)
            }
            .buttonStyle(.plain)
            // 選了就先播給人聽，不用切去別的 App 打字才知道是什麼聲音
            .onChange(of: keySound) { _, style in
                KeySoundPreview.play(style)
                // 成就「試音」：聽過幾種
                Achievements.recordSound(style)
            }
            // 音量只管聲音包；系統的按鍵聲豆鍵調不動，選那幾種時不放滑桿
            if keySound.pack != nil {
                DomyDivider()
                KeySoundVolumeRow(volume: $keySoundVolume, style: keySound)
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
