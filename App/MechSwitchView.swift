import SwiftUI

/// 設定頁「選擇機械軸」點進來：七種軸兩欄卡片＋「關閉」，選了就先震、先響一次給人聽；
/// 下面是我的軸（觸覺實驗室配好存起來的，長按改名、刪除），最後一格「自己調一把」進觸覺實驗室；
/// 最下面一塊是觸覺實驗室、按鍵聲大小（選「關閉」時不放）。
/// 2026-12-13 晚上多米：要照改版稿 A3，不是一張卡一句說明。卡上改成軸的顏色方塊＋「震動＋聲音名」，
/// 拿掉最上面那段說明（點一下就換、會先震一下響一下，點了就知道）。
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
    /// 長按我的軸選「細調」：進行程圖那頁，起點是這一把
    @State private var tuning: KeyHapticSavedFeel?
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
                LazyVGrid(
                    columns: [GridItem(.adaptive(minimum: Self.cardMinWidth), spacing: Gap.s3, alignment: .top)],
                    spacing: Gap.s3
                ) {
                    ForEach(MechSwitch.allCases) { mech in
                        MechSwitchCard(
                            stem: MechSwitchStem(mech),
                            title: mech.title,
                            detail: "震動＋\(mech.sound.shortTitle)",
                            selected: choice == .mech(mech)
                        ) {
                            choose(mech)
                        }
                        .accessibilityHint(mech.detail)
                    }
                    MechSwitchCard(stem: .off, title: "關閉", detail: "不震、不出聲", selected: choice == .off) {
                        MechSwitch.turnOff()
                        choice = .off
                        sound = .off
                    }
                }
                mineSection
                if choice == .custom {
                    Text(Self.customNote)
                        .font(Typo.footnote.font)
                        .foregroundStyle(Ink.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.horizontal, Gap.s4)
                }
                DomySection {
                    NavigationLink {
                        KeyLabView()
                    } label: {
                        VeggieRow(icon: "slider.horizontal.3", title: "觸覺實驗室", accessory: .push)
                    }
                    .buttonStyle(.plain)
                    if let sound = currentSound {
                        DomyDivider()
                        KeySoundVolumeRow(volume: $keySoundVolume, style: sound)
                    }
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
        .navigationDestination(isPresented: tuningShown) {
            if let feel = tuning {
                KeyStrokeTuneView(start: KeyTuneStart(feel)) {
                    tuning = nil
                }
            }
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

    /// 我的軸：小標、兩欄卡片（跟七種軸同一種卡），長按改名、刪除；最後一格虛線「自己調一把」進觸覺實驗室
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
                    MechSwitchCard(
                        stem: .mine,
                        title: feel.name,
                        detail: mineDetail(feel),
                        selected: choice.mineID == feel.id
                    ) {
                        choose(feel)
                    }
                    .contextMenu {
                        Button("細調", systemImage: "slider.horizontal.3") {
                            // 細調那頁一進來會讀鍵盤現在用的參數（從全部參數回來才接得上），
                            // 不先換成這一把，畫面上會是原本選的那一軸、還被當成改過，按「存回」就把那一軸蓋進這把
                            feel.apply()
                            tuning = feel
                        }
                        Button("重新命名", systemImage: "pencil") {
                            draftName = feel.name
                            renaming = feel
                        }
                        Button("刪除", systemImage: "trash", role: .destructive) {
                            delete(feel)
                        }
                    }
                }
                NavigationLink {
                    KeyLabView()
                } label: {
                    MakeOwnCard()
                }
                .buttonStyle(.plain)
            }
            if !mine.isEmpty {
                Text("長按可以細調、改名、刪除。最多 \(KeyHapticSavedFeel.limit) 把。")
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
                    .padding(.horizontal, Gap.s4)
            }
        }
    }

    /// 我的軸卡上那一行：最接近哪一種軸・按鍵聲（設計稿寫「紅軸改的」，但沒存從哪一軸改的，寫「接近」才不會騙人）
    private func mineDetail(_ feel: KeyHapticSavedFeel) -> String {
        let mech = MechSwitch.nearest(to: feel.tuning, sound: feel.keySound)
        return "接近\(mech.title)・\(feel.keySound.shortTitle)"
    }

    private var tuningShown: Binding<Bool> {
        Binding(
            get: { tuning != nil },
            set: { shown in
                if !shown {
                    tuning = nil
                }
            }
        )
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

/// 一張軸的卡：軸的顏色方塊、名字、震動＋聲音。選中那張產品色框＋右上打勾（跟設定頁空白鍵的選項卡一樣）
private struct MechSwitchCard: View {
    let stem: MechSwitchStem
    let title: String
    let detail: String
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Gap.s1) {
                stem
                    .padding(.bottom, Gap.s1)
                Text(title)
                    .font(Typo.headline.font)
                    .foregroundStyle(Ink.textPrimary)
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

/// 我的軸最後一格：虛線框、＋、「自己調一把」，點了進觸覺實驗室配一把
private struct MakeOwnCard: View {
    var body: some View {
        VStack(spacing: Gap.s1) {
            Image(systemName: "plus")
                .font(.title3.weight(.semibold))
                .accessibilityHidden(true)
            Text("自己調一把")
                .font(Typo.headline.font)
        }
        .foregroundStyle(Brand.theme.accent)
        .padding(Gap.s3)
        .frame(maxWidth: .infinity, minHeight: Metric.button * 2)
        .overlay {
            RoundedRectangle(cornerRadius: Corner.lg)
                .strokeBorder(Brand.theme.accent, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
        }
        .contentShape(RoundedRectangle(cornerRadius: Corner.lg))
    }
}
