import SwiftUI

/// 震動操控台最上面的試打區：一排注音、一排刪除／空白／換行，手指碰到就震、離開再照「放開」震。
/// 刪除鍵按住 0.5 秒開始連刪（一秒十下），摸得到連刪那一下。
/// 底下「快打」一次震 12 下（一秒 10 下），試快打時會不會糊在一起。
/// 放在捲動區外面：在捲動區裡按下去要等系統判斷是不是要捲，第一下會慢。
/// 觸覺實驗室配好了那頁也用：給 tuning、sound 就照那組震、照那套響（進階細調不給，照播放器現在的震、不出聲）
struct KeyHapticTryPad: View {
    /// 鍵盤的底（系統畫的）
    static let board = Color(domyLight: 0xE2E3E7, domyDark: 0x2C2C2E)
    private static let letters = ["ㄅ", "ㄉ", "ˇ", "ˋ", "ㄓ", "ˊ", "˙", "ㄚ"]

    let player: KeyHapticPlayer
    var tuning: KeyHapticTuning?
    var sound: KeySoundPlayer?
    @State private var burst: Task<Void, Never>?

    var body: some View {
        VStack(spacing: Gap.s2) {
            VStack(spacing: Gap.s2) {
                HStack(spacing: Gap.s1 + Gap.s1 / 2) {
                    ForEach(Self.letters, id: \.self) { letter in
                        TryKey(label: letter, big: false, player: player, tuning: tuning, sound: sound)
                    }
                }
                HStack(spacing: Gap.s1 + Gap.s1 / 2) {
                    TryKey(label: "刪除", big: true, repeats: true, player: player, tuning: tuning, sound: sound)
                    TryKey(label: "空白", big: true, player: player, tuning: tuning, sound: sound)
                        .frame(maxWidth: .infinity)
                        .layoutPriority(1)
                    TryKey(label: "換行", big: true, player: player, tuning: tuning, sound: sound)
                }
            }
            .padding(Gap.s2)
            .background(Self.board, in: RoundedRectangle(cornerRadius: Corner.lg))
            Button(burst == nil ? "快打：連震 12 下" : "快打中…") {
                fastTyping()
            }
            .buttonStyle(DomyButtonStyle(kind: .secondary, compact: true))
            .disabled(burst != nil)
        }
    }

    /// 一秒 10 下，每下按住 60 毫秒再放開：大約是打字很快的人的速度
    private func fastTyping() {
        if let tuning {
            player.apply(tuning)
        }
        player.warmUp()
        burst = Task { @MainActor in
            for _ in 0 ..< 12 {
                player.play(.press(big: false))
                sound?.play(.down, bigKey: false)
                try? await Task.sleep(for: .milliseconds(60))
                player.play(.release)
                sound?.play(.up, bigKey: false)
                try? await Task.sleep(for: .milliseconds(40))
            }
            burst = nil
        }
    }
}

/// 試打區的一顆鍵：手指碰到的當下震（不是放開才震），跟鍵盤一樣。
/// 觸覺實驗室 A、B 兩邊共用一個震動播放器：給了 tuning 就先換成這組再震（同一組不會重做）；給了 sound 就跟著響
struct TryKey: View {
    /// 冷灰主題的字鍵
    private static let key = Color(domyLight: 0xFFFFFF, domyDark: 0x5B5B5F)
    private static let pressedKey = Color(domyLight: 0xC9CBD1, domyDark: 0x3A3A3C)
    private static let height: CGFloat = 44

    let label: String
    let big: Bool
    var repeats = false
    let player: KeyHapticPlayer
    var tuning: KeyHapticTuning?
    var sound: KeySoundPlayer?
    @State private var pressed = false
    @State private var repeating: Task<Void, Never>?

    var body: some View {
        Text(label)
            // 鍵盤上的字不跟系統字級，試打區也一樣
            .font(.system(size: big ? 15 : 20))
            .foregroundStyle(Ink.textPrimary)
            .lineLimit(1)
            .frame(maxWidth: .infinity)
            .frame(height: Self.height)
            .background(pressed ? Self.pressedKey : Self.key, in: RoundedRectangle(cornerRadius: Corner.sm))
            .scaleEffect(pressed ? 0.94 : 1)
            .animation(.easeOut(duration: 0.05), value: pressed)
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { _ in
                        if !pressed {
                            press()
                        }
                    }
                    .onEnded { _ in
                        release()
                    }
            )
            .accessibilityElement()
            .accessibilityLabel(label)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction {
                if let tuning {
                    player.apply(tuning)
                }
                player.play(.press(big: big))
                sound?.play(.down, bigKey: big)
            }
            // 手勢被系統取消（來電、拉控制中心）不會叫 onEnded：離開這頁一定停掉連刪，不然背景一直震
            .onDisappear {
                repeating?.cancel()
                repeating = nil
                pressed = false
            }
    }

    private func press() {
        pressed = true
        if let tuning {
            player.apply(tuning)
        }
        player.play(.press(big: big))
        sound?.play(.down, bigKey: big)
        player.warmUp()
        guard repeats else { return }
        repeating = Task { @MainActor in
            try? await Task.sleep(for: .milliseconds(500))
            while !Task.isCancelled {
                player.play(.repeatTick)
                try? await Task.sleep(for: .milliseconds(100))
            }
        }
    }

    private func release() {
        pressed = false
        repeating?.cancel()
        repeating = nil
        player.play(.release)
        sound?.play(.up, bigKey: big)
    }
}
