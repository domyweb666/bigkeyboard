import SwiftUI

/// 設定頁「選擇機械軸」點進來：七種軸兩欄卡片＋「關閉」，選了就先震、先響一次給人聽；
/// 有我的軸的話排在下面（觸覺實驗室配好存起來的，長按改名、刪除）；
/// 再來是按鍵聲音量（選「關閉」時不放），最下面是觸覺實驗室。
/// 2026-12-13 多米：震動手感和聲音直接綁定，讓人選機械軸就好；選項除了七種軸，還有「關閉」和「觸覺實驗室」。
/// 2026-12-13 多米選了改版稿 A3：選擇機械軸多了「我的軸」。
/// 寫進 App Group 的是按鍵震動開關、震動參數、按鍵聲三樣（MechSwitch.apply），鍵盤照舊讀這三樣，開著的話馬上換
struct MechSwitchView: View {
    /// 字放大到兩欄放不下時改一欄：一張卡至少這麼寬
    private static let cardMinWidth: CGFloat = 150
    private static let customNote = "現在的震動和按鍵聲沒有對上任何一把軸（在觸覺實驗室配好沒存、在進階細調拉過，"
        + "或是以前分開設的）。點上面任何一把，會整組換掉。"

    @State private var choice = MechSwitch.current
    /// 我的軸；從觸覺實驗室回來時重讀
    @State private var mine = KeyHapticSavedFeel.load()
    /// 正在改名的那一把
    @State private var renaming: KeyHapticSavedFeel?
    @State private var draftName = ""
    /// 現在的按鍵聲（音量條要不要放看它）；從觸覺實驗室回來時重讀
    @State private var sound = KeySoundStyle.saved
    @AppStorage(KeySoundVolume.storageKey, store: SpaceKeySetting.defaults)
    private var keySoundVolume = KeySoundVolume.defaultDecibels

    private var player: KeyHapticPlayer {
        .app
    }

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Gap.s6) {
                Text("每一種軸有自己的震動和按鍵聲。點一下就換，會先震一下、響一下給你聽。")
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.horizontal, Gap.s4)
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: Self.cardMinWidth), spacing: Gap.s3, alignment: .top)],
                    spacing: Gap.s3
                ) {
                    ForEach(MechSwitch.allCases) { mech in
                        MechSwitchCard(title: mech.title, detail: mech.detail, selected: choice == .mech(mech)) {
                            choose(mech)
                        }
                    }
                    MechSwitchCard(title: "關閉", detail: "不震動，也沒有按鍵聲", selected: choice == .off) {
                        MechSwitch.turnOff()
                        choice = .off
                        sound = .off
                    }
                }
                if !mine.isEmpty {
                    mineSection
                }
                if choice == .custom {
                    Text(Self.customNote)
                        .font(Typo.footnote.font)
                        .foregroundStyle(Ink.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Gap.s4)
                }
                DomySection {
                    if let sound = currentSound {
                        KeySoundVolumeRow(volume: $keySoundVolume, style: sound)
                        DomyDivider()
                    }
                    NavigationLink {
                        KeyLabView()
                    } label: {
                        VeggieRow(icon: "slider.horizontal.3", title: "觸覺實驗室", accessory: .push)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, Metric.screenMargin)
            .padding(.vertical, Gap.s4)
        }
        .background(Brand.theme.canvas)
        .tabBarClearance()
        .navigationTitle("選擇機械軸")
        .navigationBarTitleDisplayMode(.inline)
        // presenting：按「存」時 isPresented 可能已經先被設成 false（renaming 變 nil），所以把是哪一把帶進來
        .alert("重新命名", isPresented: renamingShown, presenting: renaming) { feel in
            TextField("名字", text: $draftName)
            Button("存") {
                rename(feel)
            }
            Button("取消", role: .cancel) {}
        }
        .onAppear {
            // 從觸覺實驗室回來：存了我的軸就選那一把，在進階細調拉過就變成自訂
            mine = KeyHapticSavedFeel.load()
            choice = MechSwitch.current
            sound = KeySoundStyle.saved
            player.apply(.saved)
            player.warmUp()
        }
        // 離開就關引擎，不空轉（觸覺實驗室、主題頁 3D 鍵盤要震時會自己再開）
        .onDisappear {
            player.stop()
        }
        .onChange(of: keySoundVolume) {
            KeyHapticTuning.postChanged()
        }
    }

    /// 現在有聲音的那一套；關閉、沒有聲音包時 nil（不放音量條）
    private var currentSound: KeySoundStyle? {
        choice == .off || sound.pack == nil ? nil : sound
    }

    /// 我的軸：小標、兩欄卡片（跟七種軸同一種卡），長按改名、刪除
    private var mineSection: some View {
        VStack(alignment: .leading, spacing: Gap.s2) {
            Text("我的軸")
                .font(Typo.footnote.font.weight(.semibold))
                .foregroundStyle(Ink.textSecondary)
                .padding(.leading, Gap.s4)
                .accessibilityAddTraits(.isHeader)
            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: Self.cardMinWidth), spacing: Gap.s3, alignment: .top)],
                spacing: Gap.s3
            ) {
                ForEach(mine) { feel in
                    MechSwitchCard(title: feel.name, detail: mineDetail(feel), selected: choice.mineID == feel.id) {
                        choose(feel)
                    }
                    .contextMenu {
                        Button("重新命名", systemImage: "pencil") {
                            draftName = feel.name
                            renaming = feel
                        }
                        Button("刪除", systemImage: "trash", role: .destructive) {
                            delete(feel)
                        }
                    }
                }
            }
            Text("長按可以改名、刪除。最多 \(KeyHapticSavedFeel.limit) 把。")
                .font(Typo.footnote.font)
                .foregroundStyle(Ink.textSecondary)
                .padding(.horizontal, Gap.s4)
        }
    }

    /// 我的軸卡上那一行：最接近哪一種軸、按鍵聲
    private func mineDetail(_ feel: KeyHapticSavedFeel) -> String {
        let mech = MechSwitch.nearest(to: feel.tuning, sound: feel.keySound)
        return "接近\(mech.title)・聲音\(feel.keySound.shortTitle)"
    }

    private var renamingShown: Binding<Bool> {
        Binding(
            get: { renaming != nil },
            set: { shown in
                if !shown {
                    renaming = nil
                }
            }
        )
    }

    private func choose(_ feel: KeyHapticSavedFeel) {
        feel.apply()
        choice = .mine(feel)
        sound = feel.keySound
        player.apply(feel.tuning)
        player.warmUp()
        player.play(.press(big: false))
        KeySoundPreview.play(feel.keySound)
        Achievements.recordSound(feel.keySound)
    }

    private func rename(_ feel: KeyHapticSavedFeel) {
        let name = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        renaming = nil
        guard !name.isEmpty, let index = mine.firstIndex(where: { $0.id == feel.id }) else { return }
        mine[index].name = name
        KeyHapticSavedFeel.store(mine)
        choice = MechSwitch.current
    }

    /// 刪掉一把。正在用的那把刪了，震動和聲音不變，變成自訂
    private func delete(_ feel: KeyHapticSavedFeel) {
        mine.removeAll { $0.id == feel.id }
        KeyHapticSavedFeel.store(mine)
        choice = MechSwitch.current
    }

    private func choose(_ mech: MechSwitch) {
        mech.apply()
        choice = .mech(mech)
        sound = mech.sound
        player.apply(mech.tuning)
        player.warmUp()
        player.play(.press(big: false))
        KeySoundPreview.play(mech.sound)
        // 成就「試音」：聽過幾種
        Achievements.recordSound(mech.sound)
    }
}

/// 一張軸的卡：名字、一句手感。選中那張產品色框＋右上打勾（跟設定頁空白鍵的選項卡一樣）
private struct MechSwitchCard: View {
    let title: String
    let detail: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Gap.s1) {
                Text(title)
                    .font(Typo.headline.font)
                    .foregroundStyle(Ink.textPrimary)
                    // 右上角留給打勾圓
                    .padding(.trailing, Gap.s6 + Gap.s1)
                Text(detail)
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Gap.s3)
            .frame(maxWidth: .infinity, minHeight: Metric.button * 2, alignment: .topLeading)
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
