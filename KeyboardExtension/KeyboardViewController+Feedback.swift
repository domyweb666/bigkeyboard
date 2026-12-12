import UIKit

/// 按鍵的回饋：震動、聲音。兩個開關都在豆鍵 App 的設定頁（存在 App Group，要開完全取用才讀得到）。
extension KeyboardViewController {
    /// 按鍵震動：每按一顆鍵震一下，字鍵和大鍵（空白、刪除、換行、切換）各照操控台調的震。
    /// 第三方鍵盤讀不到系統「鍵盤回饋 → 觸覺」的開關，所以自己放開關（2026-12-13 起跟著選的機械軸，沒選過是黑軸、開著）；
    /// 鍵盤擴充要開完全取用才震得了
    func tapHaptic(for spec: KeySpec) {
        guard keyHaptics else { return }
        Self.keyHapticPlayer.play(.press(big: !KeyboardView.isCharacterKey(spec)))
    }

    /// 手指離開鍵：機械鍵盤聲音包播彈回聲；操控台「放開」的力道不是 0 就再震一下
    func keyReleased(_ spec: KeySpec) {
        playKeyReleaseSound(for: spec)
        if keyHaptics {
            Self.keyHapticPlayer.play(.release)
        }
    }

    /// 按住刪除鍵連刪的每一下
    func repeatHaptic() {
        guard keyHaptics else { return }
        Self.keyHapticPlayer.play(.repeatTick)
    }

    /// 按鍵震動：整個行程共用一個（跟按鍵聲一樣），App 改了震動設定會通知它
    static let keyHapticPlayer: KeyHapticPlayer = {
        let player = KeyHapticPlayer(tuning: .standard, recordsStats: true)
        player.listenForChanges()
        return player
    }()

    /// 叫出鍵盤：讀設定、叫醒引擎、這一次的紀錄重記。
    /// App 的觸覺實驗室改了震動、按鍵聲、鍵帽的樣子：鍵盤開著也馬上換（拿最新的設定，不是叫出來那時的），
    /// 多米 12-12 要邊調邊在鍵盤上試
    func beginHaptics() {
        reloadHaptics(warm: true)
        Self.keyHapticPlayer.beginStats()
        Self.keyHapticPlayer.onExternalChange = { [weak self] in
            guard let self else { return }
            SpaceKeySetting.defaults?.synchronize()
            reloadHaptics(warm: viewIfLoaded?.window != nil)
            guard viewIfLoaded?.window != nil, Self.keySoundOwner === self else { return }
            reloadKeySound()
            applyTheme()
        }
    }

    /// 收起鍵盤：這一次震了幾下存進紀錄，引擎關掉不空轉
    func endHaptics() {
        Self.keyHapticPlayer.stats.save()
        Self.keyHapticPlayer.stop()
    }

    /// 讀「按鍵震動」開關和操控台的參數（叫出鍵盤時、App 那邊改了設定時）。
    /// 開著而且鍵盤在畫面上（warm）才叫醒引擎：收起來的時候不空轉
    func reloadHaptics(warm: Bool) {
        keyHaptics = hasFullAccess && KeyHapticSetting.isOn
        Self.keyHapticPlayer.apply(hasFullAccess ? KeyHapticTuning.saved : .standard)
        if keyHaptics, warm {
            Self.keyHapticPlayer.warmUp()
        } else if !keyHaptics {
            // 在 App 關掉了：引擎不等鍵盤收起就關
            Self.keyHapticPlayer.stop()
        }
    }

    /// 按鍵聲選哪套、多大聲：叫出鍵盤時讀，App 觸覺實驗室改了也馬上讀（在 App 拉完滑桿，切回來打字就是新的）
    func reloadKeySound() {
        keySound = hasFullAccess ? KeySoundStyle.saved : .system
        Self.keySoundPlayer.gain = hasFullAccess ? KeySoundVolume.gain : KeySoundVolume.defaultGain
        Self.keySoundPlayer.load(pack: keySound.pack, from: .main)
        Self.keySoundPlayer.noteHaptics(keyHaptics)
    }

    /// 空白鍵一按下就叫醒震動馬達：按住 0.4 秒進觸控板要震，按鍵震動關著時馬達是冷的，到時候才叫會慢半拍
    func warmUpCursorHaptic(for spec: KeySpec) {
        guard case .space = spec.action else { return }
        keyHaptic.prepare()
    }

    /// 按鍵聲（手指碰到鍵的那一下），照 App 設定頁選的：
    /// 機械鍵盤聲音包隨機播一個「按下去」的錄音，空白、刪除、換行這些大鍵播比較低的那幾個；關閉就不出聲。
    /// 沒開完全取用（讀不到 App 選的）是跟隨 iPhone 設定，走系統的那一種
    func playKeySound(for spec: KeySpec) {
        playPressSound(bigKey: !KeyboardView.isCharacterKey(spec))
    }

    /// 選了一個候選字（候選列、展開的全部候選）：跟按一顆字鍵一樣響、一樣震（2026-11-22 多米要求）。
    /// 選字是手指放開才算，聲音也在那時響：候選列能左右捲，按下就響的話，捲一下也會響。
    /// 機械鍵盤只播按下那聲，不接彈回聲（選字是一下，兩聲擠在一起像連按兩次）
    func candidateFeedback() {
        playPressSound(bigKey: false)
        if keyHaptics {
            Self.keyHapticPlayer.play(.press(big: false))
        }
    }

    private func playPressSound(bigKey: Bool) {
        switch keySound {
        case .system:
            UIDevice.current.playInputClick()
        case .off:
            break
        default:
            // 其餘都是聲音包（KeySoundStyle.pack 不是 nil）。
            // 播放器還沒在背景開好、或正在重開時，這一下就不出聲：
            // 以前退回系統鍵盤的按鍵聲，那個聲音跟著鈴聲音量、比聲音包大很多，
            // 2026-12-12 多米：「一開始幾顆很大聲，後面沒聲音」——前幾顆就是退回的系統聲，
            // 後面才是跟著媒體音量、壓過音量的聲音包。沒播的次數照樣記在叫出紀錄
            Self.keySoundPlayer.play(.down, bigKey: bigKey)
        }
    }

    /// 手指離開鍵的那一下：機械鍵盤聲音包播鍵「彈回來」的聲音。
    /// 真的鍵盤按下、放開各響一聲，兩聲隔多久看手指按多久；其他按鍵聲放開不出聲。
    /// 綿密這套沒有彈回聲的音檔，play 找不到就不播
    func playKeyReleaseSound(for spec: KeySpec) {
        guard keySound.pack != nil else { return }
        Self.keySoundPlayer.play(.up, bigKey: !KeyboardView.isCharacterKey(spec))
    }
}
