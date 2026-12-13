import SwiftUI

/// 再細調（觸覺實驗室配好了那頁的「再細調」、右上 ⋯ 的「進階細調」點進來）。
/// 2026-12-13 晚上多米：選好我的軸按再細調，要出現改版稿 B 的行程圖那頁，照現在選的參數再細調，起點就是自己命名的軸。
/// 最上面試打區（照這頁的震動震、照這頁的聲音響），起點、按鍵聲兩顆鈕，行程圖點哪一段調哪一段，
/// 最下面固定「還原起點」「存成我的軸」（起點是我的軸就是「存回」那一把）。
/// 每改一下就換到鍵盤上（跟原本的進階細調一樣），切到豆鍵打字就是新的手感；沒存就離開，選擇機械軸會顯示「自訂」。
/// 原本一整頁滑桿（含系統輕點）收在右上 ⋯「全部參數」
struct KeyStrokeTuneView: View {
    /// 存好了：回選擇機械軸
    let done: () -> Void

    @State private var start: KeyTuneStart
    /// 剛進來那一把：還沒存過的話，換了起點還能從選單換回來
    private let original: KeyTuneStart
    @State private var tuning: KeyHapticTuning
    @State private var sound: KeySoundStyle
    @State private var segment = KeyStrokeSegment.bottom
    @State private var bigKey = false
    @State private var showRepeat = false
    @State private var showConsole = false
    @State private var copied = false
    @State private var typed = ""
    @State private var saved = KeyHapticSavedFeel.load()
    @State private var soundPlayer = KeySoundPlayer()
    /// 上一次試震的時間（同一刻只震第一下）
    @State private var lastSample = Date.distantPast
    @Environment(\.dynamicTypeSize) private var typeSize

    /// 換起點、還原會一次改好幾條：這段時間內的只震第一下
    private static let sampleGap: TimeInterval = 0.03
    private static let realKeyboardFooter = "切到豆鍵打字：這頁改了什麼，鍵盤馬上照新的震、新的聲音。要先開「允許完全取用」。"
    private static let systemNote = "這一組是 iPhone 內建的系統輕點，只能調樣式和力道（在右上 ⋯ 的全部參數）。改成細調才能照行程圖一段一段調。"

    init(start: KeyTuneStart, done: @escaping () -> Void) {
        original = start
        _start = State(initialValue: start)
        _tuning = State(initialValue: start.tuning)
        _sound = State(initialValue: start.sound)
        self.done = done
    }

    private var player: KeyHapticPlayer {
        .app
    }

    var body: some View {
        VStack(spacing: 0) {
            KeyHapticTryPad(player: player, tuning: tuning, sound: soundPlayer)
                .padding(.horizontal, Metric.screenMargin)
                .padding(.vertical, Gap.s3)
            Rectangle()
                .fill(Ink.separator)
                .frame(height: Metric.hairline)
            ScrollView {
                VStack(alignment: .leading, spacing: Gap.s5) {
                    chips
                    strokeArea
                    repeatSection
                    DomySection("用真的豆鍵打打看", footer: Self.realKeyboardFooter) {
                        TextField("點這裡叫出鍵盤", text: $typed, axis: .vertical)
                            .font(Typo.body.font)
                            .lineLimit(2 ... 4)
                            .padding(.vertical, Gap.s3)
                    }
                }
                .padding(.horizontal, Metric.screenMargin)
                .padding(.vertical, Gap.s4)
            }
            .scrollDismissesKeyboard(.interactively)
            .safeAreaInset(edge: .bottom, spacing: 0) {
                KeyTuneSaveBar(start: start, changed: changed, saved: saved, restore: restore, save: save)
            }
        }
        .background(Brand.theme.canvas)
        .tabBarClearance()
        .navigationTitle("細調")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                moreMenu
            }
        }
        .navigationDestination(isPresented: $showConsole) {
            KeyHapticConsoleView()
        }
        .onAppear {
            // 從全部參數回來：那邊改過的接著用（第一次進來時存的就是起點這組）
            tuning = KeyHapticTuning.saved
            sound = KeySoundStyle.saved
            saved = KeyHapticSavedFeel.load()
            player.apply(tuning)
            player.warmUp()
            loadSound()
        }
        // 離開就關引擎、關聲音，不空轉
        .onDisappear {
            player.stop()
            soundPlayer.stop()
        }
        .onChange(of: tuning) {
            KeyHapticSavedFeel.use(tuning: tuning, sound: sound)
            player.apply(tuning)
            copied = false
        }
        .onChange(of: sound) {
            KeyHapticSavedFeel.use(tuning: tuning, sound: sound)
            loadSound()
            KeySoundPreview.play(sound)
            Achievements.recordSound(sound)
        }
    }

    private var changed: Bool {
        tuning != start.tuning || sound != start.sound
    }

    // MARK: - 區塊

    /// 起點、按鍵聲兩顆鈕；字放大到輔助字級改成上下排
    private var chips: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Gap.s2))
            : AnyLayout(HStackLayout(spacing: Gap.s2))
        return layout {
            Menu {
                startMenu
            } label: {
                KeyTuneChip {
                    RoundedRectangle(cornerRadius: Gap.s1)
                        .fill(start.stem.fill)
                        .frame(width: 14, height: 14)
                        .accessibilityHidden(true)
                    Text("起點")
                        .foregroundStyle(Ink.textSecondary)
                    Text(start.name)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                }
            }
            .accessibilityLabel("起點：\(start.name)")
            Menu {
                Picker("按鍵聲", selection: $sound) {
                    ForEach(KeySoundPreview.available) { option in
                        Text(option.title).tag(option)
                    }
                }
            } label: {
                KeyTuneChip {
                    Image(systemName: "speaker.wave.2")
                        .foregroundStyle(Brand.theme.accent)
                        .accessibilityHidden(true)
                    Text(sound.shortTitle)
                        .fontWeight(.semibold)
                        .lineLimit(1)
                }
            }
            .accessibilityLabel("按鍵聲：\(sound.title)")
        }
    }

    /// 起點選單：剛配好還沒存的那一把、七種軸、我的軸。換了起點，整組換成那一把的
    @ViewBuilder private var startMenu: some View {
        if original.mineID == nil, original.mech == nil {
            Section("剛才那一把") {
                Button(original.name) { pickStart(original) }
            }
        }
        Section("七種軸") {
            ForEach(MechSwitch.allCases) { mech in
                Button(mech.title) { pickStart(KeyTuneStart(mech)) }
            }
        }
        if !saved.isEmpty {
            Section("我的軸") {
                ForEach(saved) { feel in
                    Button(feel.name) { pickStart(KeyTuneStart(feel)) }
                }
            }
        }
    }

    @ViewBuilder private var strokeArea: some View {
        if tuning.engine == .fine {
            KeyStrokeDiagram(tuning: tuning, segment: $segment)
            KeyStrokeSegmentPanel(segment: segment, tuning: $tuning, bigKey: $bigKey, sample: sample)
        } else {
            DomySection(footer: Self.systemNote) {
                Button("改成細調") {
                    tuning.engine = .fine
                    sample(.press(big: false))
                }
                .buttonStyle(DomyButtonStyle(kind: .secondary))
                .padding(.vertical, Gap.s3)
            }
        }
    }

    /// 按住刪除連刪：一行，點開才放滑桿
    private var repeatSection: some View {
        DomySection {
            Button {
                showRepeat.toggle()
            } label: {
                HStack(spacing: Gap.s3) {
                    Image(systemName: "delete.left")
                        .foregroundStyle(Brand.theme.accent)
                        .accessibilityHidden(true)
                    Text("按住刪除連刪")
                        .foregroundStyle(Ink.textPrimary)
                    Spacer(minLength: Gap.s2)
                    Text(String(format: "%.2f", tuning.repeatIntensity))
                        .foregroundStyle(Ink.textSecondary)
                    Image(systemName: showRepeat ? "chevron.up" : "chevron.down")
                        .font(.footnote.weight(.semibold))
                        .foregroundStyle(Ink.textTertiary)
                        .accessibilityHidden(true)
                }
                .font(Typo.body.font)
                .frame(minHeight: Metric.row)
                .contentShape(Rectangle())
            }
            .buttonStyle(.plain)
            if showRepeat {
                DomyDivider()
                TuningSlider(title: "每刪一下的力道", value: $tuning.repeatIntensity, sample: { sample(.repeatTick) })
            }
        }
    }

    private var moreMenu: some View {
        Menu {
            Button("全部參數（含系統輕點）", systemImage: "slider.horizontal.3") {
                showConsole = true
            }
            KeyLabMenuActions(copied: $copied, resetTitle: "還原\(start.name)") {
                restore()
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .accessibilityLabel("更多")
        }
    }
}

// MARK: - 動作

private extension KeyStrokeTuneView {
    func pickStart(_ next: KeyTuneStart) {
        start = next
        tuning = next.tuning
        sound = next.sound
        sample(.press(big: false))
    }

    func restore() {
        tuning = start.tuning
        sound = start.sound
        sample(.press(big: false))
    }

    /// 起點是我的軸：蓋回那一把；不是：存成新的一把（剛配好的用取的名字，其他用「我的軸 N」）。換上，回選擇機械軸
    func save() {
        var feels = KeyHapticSavedFeel.load()
        if let id = start.mineID, let index = feels.firstIndex(where: { $0.id == id }) {
            feels[index].tuning = tuning
            feels[index].sound = sound.rawValue
            KeyHapticSavedFeel.store(feels)
            feels[index].apply()
        } else {
            guard feels.count < KeyHapticSavedFeel.limit else { return }
            let name = start.newName ?? KeyHapticSavedFeel.nextName(in: feels)
            let feel = KeyHapticSavedFeel(name: name, tuning: tuning, sound: sound.rawValue)
            feels.append(feel)
            KeyHapticSavedFeel.store(feels)
            feel.apply()
        }
        saved = feels
        done()
    }

    /// 照現在的參數震一下（拉滑桿、換起點時）。直接讀 tuning：拿到的是剛改好的值
    func sample(_ kind: KeyHapticPlayer.Kind) {
        let now = Date()
        guard now.timeIntervalSince(lastSample) > Self.sampleGap else { return }
        lastSample = now
        player.apply(tuning)
        player.warmUp()
        player.play(kind)
    }

    /// 試打區的按鍵聲：照這頁選的那套讀好，按第一下就有聲音
    func loadSound() {
        guard let bundle = KeySoundPreview.keyboardBundle else { return }
        soundPlayer.gain = KeySoundVolume.gain
        soundPlayer.load(pack: sound.pack, from: bundle)
    }
}
