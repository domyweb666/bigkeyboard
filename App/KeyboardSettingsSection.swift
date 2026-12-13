import SwiftUI

/// 設定頁最上面的狀態卡。鍵盤寫過資料：綠色「狀態正常」；還沒：橘色警示，教你開完全取用。
/// App 偵測不到完全取用現在開沒開，只知道鍵盤曾經寫過資料，所以正常卡不寫「完全取用已開啟」
struct KeyboardStatusCard: View {
    /// 警示卡說明：要開完全取用才有作用的東西
    private static let needsFullAccess = "下面這些要開「允許完全取用」才有作用："
        + "空白鍵、鍵帽的樣子、機械軸（震動和按鍵聲）、主題、剪貼簿、自動學詞。"

    /// 鍵盤最後一次用到字典的時間；nil＝還沒收到鍵盤的資料（多半是沒開完全取用）
    let seen: Date?

    var body: some View {
        if let seen {
            HStack(spacing: Gap.s3) {
                StatusBadge(icon: "checkmark", color: Brand.theme.accent, onColor: Brand.theme.onAccent)
                VStack(alignment: .leading, spacing: Gap.s1) {
                    Text("豆鍵狀態正常")
                        .font(Typo.headline.font)
                        .foregroundStyle(Brand.theme.strong)
                    Text("鍵盤 \(seen.formatted(.relative(presentation: .named)))用過")
                        .font(Typo.footnote.font)
                        .foregroundStyle(Ink.textSecondary)
                }
                Spacer(minLength: 0)
            }
            .padding(Gap.s4)
            .background(Brand.theme.tint, in: RoundedRectangle(cornerRadius: Corner.xl))
            .overlay {
                RoundedRectangle(cornerRadius: Corner.xl)
                    .stroke(Brand.theme.soft, lineWidth: Metric.hairline)
            }
            .accessibilityElement(children: .combine)
        } else {
            VStack(alignment: .leading, spacing: Gap.s4) {
                HStack(alignment: .top, spacing: Gap.s3) {
                    StatusBadge(icon: "exclamationmark", color: WarningColor.icon, onColor: WarningColor.onIcon)
                    VStack(alignment: .leading, spacing: Gap.s1) {
                        Text("還沒收到鍵盤的資料")
                            .font(Typo.headline.font)
                            .foregroundStyle(Ink.textPrimary)
                        Text(Self.needsFullAccess)
                            .font(Typo.footnote.font)
                            .foregroundStyle(Ink.textSecondary)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    .accessibilityElement(children: .combine)
                    Spacer(minLength: 0)
                }
                Button("前往設定") {
                    AppSettings.open()
                }
                .buttonStyle(DomyButtonStyle())
            }
            .padding(Gap.s4)
            .background(WarningColor.background, in: RoundedRectangle(cornerRadius: Corner.xl))
            .overlay {
                RoundedRectangle(cornerRadius: Corner.xl)
                    .stroke(WarningColor.border, lineWidth: Metric.hairline)
            }
        }
    }
}

/// 設定頁「鍵盤」區（豆鍵自己的）：空白鍵兩張選項卡、鍵帽的樣子（立體、描邊兩個開關）、選擇機械軸（震動＋按鍵聲綁在一起，
/// 觸覺實驗室在那一頁最下面）。
/// 2026-12-13 多米：按鍵震動、觸覺實驗室、按鍵聲合成「選擇機械軸」；鍵帽的樣子從觸覺實驗室搬來，放在它上面，只留開關。
/// 還沒收到鍵盤資料時淡掉，區標題旁掛「開完全取用才有作用」，但照樣可以改
struct KeyboardSettingsSection: View {
    /// 還沒收到鍵盤資料時，要開完全取用才有作用的設定淡掉到多少（仍然可以按：偵測可能不準）
    private static let dimmed = 0.45

    /// 鍵盤最後一次用到字典的時間；nil＝還沒收到鍵盤的資料
    let keyboardSeen: Date?
    @Binding var spaceSelectsFirstCandidate: Bool
    @AppStorage(KeyDepthSetting.storageKey, store: SpaceKeySetting.defaults)
    private var raised = false
    @AppStorage(KeyDepthSetting.outlineKey, store: SpaceKeySetting.defaults)
    private var outlined = false
    // 下面四個只用來在選了軸、在觸覺實驗室改了、我的軸改名之後重畫「選擇機械軸」那一列的值
    @AppStorage(KeyHapticSetting.storageKey, store: SpaceKeySetting.defaults)
    private var hapticsOn = true
    @AppStorage(KeySoundStyle.storageKey, store: SpaceKeySetting.defaults)
    private var keySound = KeySoundStyle.defaultStyle
    @AppStorage(KeyHapticTuning.storageKey, store: SpaceKeySetting.defaults)
    private var tuningData: Data?
    @AppStorage(KeyHapticSavedFeel.storageKey, store: SpaceKeySetting.defaults)
    private var savedFeelsData: Data?

    var body: some View {
        VStack(alignment: .leading, spacing: Gap.s2) {
            HStack(spacing: Gap.s2) {
                Text("鍵盤")
                    .font(Typo.footnote.font.weight(.semibold))
                    .foregroundStyle(Ink.textSecondary)
                    .accessibilityAddTraits(.isHeader)
                if keyboardSeen == nil {
                    DomyPill(text: "開完全取用才有作用", tone: .muted)
                }
            }
            .padding(.leading, Gap.s4)
            Text("空白鍵")
                .font(Typo.subheadline.font.weight(.semibold))
                .foregroundStyle(Ink.textPrimary)
                .padding(.leading, Gap.s4)
                .accessibilityAddTraits(.isHeader)
            spaceOptions
                .opacity(dim)
            Text("鍵帽的樣子")
                .font(Typo.subheadline.font.weight(.semibold))
                .foregroundStyle(Ink.textPrimary)
                .padding(.leading, Gap.s4)
                .padding(.top, Gap.s3)
                .accessibilityAddTraits(.isHeader)
            DomySection(footer: Self.keyCapFooter) {
                VeggieToggleRow(icon: "square.stack.3d.up", title: "立體", isOn: $raised)
                DomyDivider()
                VeggieToggleRow(icon: "square.dashed", title: "描邊", isOn: $outlined)
            }
            .opacity(dim)
            // 鍵盤開著也馬上換樣子
            .onChange(of: raised) { KeyHapticTuning.postChanged() }
            .onChange(of: outlined) { KeyHapticTuning.postChanged() }
            DomySection {
                NavigationLink {
                    MechSwitchView()
                } label: {
                    VeggieRow(icon: "keyboard", title: "選擇機械軸", value: mechChoice.title, accessory: .push)
                }
                .buttonStyle(.plain)
                .opacity(dim)
            }
            .padding(.top, Gap.s1)
        }
    }

    private static let keyCapFooter = "立體和描邊可以一起開。兩個都關是原本平的鍵帽。"

    /// 現在選的是哪一軸，選了我的軸寫它的名字（四個 AppStorage 任一個改了就重算）
    private var mechChoice: MechSwitch.Choice {
        _ = tuningData
        _ = savedFeelsData
        return MechSwitch.choice(haptics: hapticsOn, tuning: .saved, sound: keySound)
    }

    /// 還沒收到鍵盤資料時淡掉
    private var dim: Double {
        keyboardSeen == nil ? Self.dimmed : 1
    }

    /// 兩張並排（字大到放不下就上下排）。對應「空白鍵直接選第一個字」：關＝先定一聲，開＝直接選第一個字。
    /// 說明照鍵盤實際行為：沒打聲調的音按空白先定成一聲、候選只剩一聲字，再按一次才送字
    private var spaceOptions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(alignment: .top, spacing: Gap.s3) {
                firstToneOption
                firstCandidateOption
            }
            .fixedSize(horizontal: false, vertical: true)
            VStack(spacing: Gap.s3) {
                firstToneOption
                firstCandidateOption
            }
        }
    }

    private var firstToneOption: some View {
        SpaceOptionCard(
            title: "先定一聲",
            note: "預設",
            foot: "一聲",
            detail: "打 ㄉㄧ 按空白，\n只剩 低、滴\n這些一聲字",
            selected: !spaceSelectsFirstCandidate
        ) {
            spaceSelectsFirstCandidate = false
        }
    }

    private var firstCandidateOption: some View {
        SpaceOptionCard(
            title: "直接選第一個字",
            note: nil,
            foot: "選字",
            detail: "打 ㄉㄧ 按空白，\n直接送出第一個字",
            selected: spaceSelectsFirstCandidate
        ) {
            spaceSelectsFirstCandidate = true
        }
    }
}

/// 警示卡的橘色系。domy-design 的 tokens.json 還沒有警示色，先放這裡
private enum WarningColor {
    static let background = Color(domyLight: 0xFFF6E5, domyDark: 0x2B2112)
    static let border = Color(domyLight: 0xF2D9A6, domyDark: 0x574220)
    static let icon = Color(domyLight: 0xC77700, domyDark: 0xF0A23B)
    static let onIcon = Color(domyLight: 0xFFFFFF, domyDark: 0x2B1A00)
}

/// 狀態卡左邊的實心圓圖示（打勾、驚嘆號）
private struct StatusBadge: View {
    let icon: String
    let color: Color
    let onColor: Color

    var body: some View {
        Image(systemName: icon)
            .font(Typo.callout.font.weight(.bold))
            .foregroundStyle(onColor)
            .frame(width: Gap.s8, height: Gap.s8)
            .background(color, in: Circle())
            .accessibilityHidden(true)
    }
}

/// 空白鍵的一張選項卡：名稱、一顆小空白鍵（底下小字跟鍵盤上一樣）、按下去會怎樣。選中那張產品色框＋右上打勾
private struct SpaceOptionCard: View {
    let title: String
    /// 名稱後面的小字（「預設」）
    let note: String?
    /// 小空白鍵底下的字
    let foot: String
    /// 說明，自己斷好行（兩張並排時才不會折出孤字）
    let detail: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            VStack(alignment: .leading, spacing: Gap.s2 + Gap.s1 / 2) {
                HStack(alignment: .firstTextBaseline, spacing: Gap.s1 + Gap.s1 / 2) {
                    Text(title)
                        .font(Typo.callout.font)
                        .foregroundStyle(Ink.textPrimary)
                    if let note {
                        Text(note)
                            .font(Typo.caption.font)
                            .foregroundStyle(Ink.textSecondary)
                    }
                }
                .lineLimit(1)
                .minimumScaleFactor(0.75)
                // 右上角留給打勾圓；不算進理想寬度，並排放不放得下只看小空白鍵和說明
                .padding(.trailing, Gap.s6 + Gap.s1 + Gap.s1 / 2)
                .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity, alignment: .leading)
                MiniSpaceKey(foot: foot)
                Text(detail)
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Gap.s3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Ink.surface, in: RoundedRectangle(cornerRadius: Corner.lg))
            .overlay {
                if selected {
                    RoundedRectangle(cornerRadius: Corner.lg)
                        .strokeBorder(Brand.theme.accent, lineWidth: 2)
                }
            }
            .overlay(alignment: .topTrailing) {
                if selected {
                    Image(systemName: "checkmark")
                        .font(Typo.caption.font.weight(.bold))
                        .foregroundStyle(Brand.theme.onAccent)
                        .frame(width: Gap.s6, height: Gap.s6)
                        .background(Brand.theme.accent, in: Circle())
                        .padding(Gap.s3)
                        .accessibilityHidden(true)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Corner.lg))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// 選項卡裡的小空白鍵：系統鍵盤底色上一顆白鍵帽，底部小字跟鍵盤上的空白鍵一樣（一聲／選字）
private struct MiniSpaceKey: View {
    /// 鍵盤的底（系統畫的）
    private static let board = Color(domyLight: 0xE2E3E7, domyDark: 0x2C2C2E)
    /// 冷灰主題的字鍵
    private static let key = Color(domyLight: 0xFFFFFF, domyDark: 0x5B5B5F)
    /// 鍵帽寬高，照畫布（鍵盤上的字不跟系統字級，這顆示意鍵也一樣）
    private static let keySize = CGSize(width: 120, height: 34)

    let foot: String

    var body: some View {
        Text(foot)
            .font(.system(size: 11))
            .foregroundStyle(Ink.textSecondary)
            .padding(.bottom, Gap.s1 - 1)
            .frame(width: Self.keySize.width, height: Self.keySize.height, alignment: .bottom)
            .background {
                RoundedRectangle(cornerRadius: Corner.sm)
                    .fill(Self.key)
                    // 鍵帽厚度：底部一條淡陰影
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(Color.black.opacity(0.12))
                            .frame(height: 1.5)
                    }
                    .clipShape(RoundedRectangle(cornerRadius: Corner.sm))
            }
            .frame(maxWidth: .infinity)
            .frame(height: Metric.button - 2)
            .background(Self.board, in: RoundedRectangle(cornerRadius: Corner.md))
            .accessibilityHidden(true)
    }
}
