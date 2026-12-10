import AudioToolbox
import UIKit

/// 按鍵的回饋：震動、聲音。兩個開關都在豆鍵 App 的設定頁（存在 App Group，要開完全取用才讀得到）。
extension KeyboardViewController {
    /// 按鍵震動：每按一顆鍵震一下，字鍵和大鍵（空白、刪除、換行、切換）各照操控台調的震。
    /// 第三方鍵盤讀不到系統「鍵盤回饋 → 觸覺」的開關，所以自己放開關（預設關，跟系統一樣）；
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
    /// App 的震動操控台改了參數、開關：鍵盤開著也馬上換（拿最新的設定，不是叫出來那時的）
    func beginHaptics() {
        reloadHaptics(warm: true)
        Self.keyHapticPlayer.beginStats()
        Self.keyHapticPlayer.onExternalChange = { [weak self] in
            guard let self else { return }
            SpaceKeySetting.defaults?.synchronize()
            reloadHaptics(warm: viewIfLoaded?.window != nil)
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

    /// 空白鍵一按下就叫醒震動馬達：按住 0.4 秒進觸控板要震，按鍵震動關著時馬達是冷的，到時候才叫會慢半拍
    func warmUpCursorHaptic(for spec: KeySpec) {
        guard case .space = spec.action else { return }
        keyHaptic.prepare()
    }

    /// 按鍵聲（手指碰到鍵的那一下），照 App 設定頁選的：
    /// 跟隨 iPhone 設定走系統的那一種（iPhone 的「設定 → 聲音與觸覺 → 鍵盤回饋 → 聲音」關著就不響）；
    /// 三種按鍵聲是字母、刪除、功能鍵各用系統鍵盤的那三種聲音，光聽就知道按了哪一類；
    /// 機械鍵盤聲音包隨機播一個「按下去」的錄音，空白、刪除、換行這些大鍵播比較低的那幾個；關閉就不出聲
    func playKeySound(for spec: KeySpec) {
        playPressSound(systemSound: Self.soundID(for: spec.action), bigKey: !KeyboardView.isCharacterKey(spec))
    }

    /// 選了一個候選字（候選列、展開的全部候選）：跟按一顆字鍵一樣響、一樣震（2026-11-22 多米要求）。
    /// 選字是手指放開才算，聲音也在那時響：候選列能左右捲，按下就響的話，捲一下也會響。
    /// 機械鍵盤只播按下那聲，不接彈回聲（選字是一下，兩聲擠在一起像連按兩次）
    func candidateFeedback() {
        playPressSound(systemSound: Self.characterSound, bigKey: false)
        if keyHaptics {
            Self.keyHapticPlayer.play(.press(big: false))
        }
    }

    private func playPressSound(systemSound: SystemSoundID, bigKey: Bool) {
        switch keySound {
        case .system:
            UIDevice.current.playInputClick()
        case .distinct:
            AudioServicesPlaySystemSound(systemSound)
        case .off:
            break
        default:
            // 其餘都是聲音包（KeySoundStyle.pack 不是 nil）。
            // 這一套的音檔沒包進來、播放器還沒在背景開好、或開不起來，
            // 就退回系統鍵盤的按鍵聲，不要變成沒聲音。不用 playInputClick：
            // 那個跟著 iPhone 的「鍵盤回饋 → 聲音」，關著就一樣沒聲音
            // （2026-12-09 真機整段無聲）
            if !Self.keySoundPlayer.play(.down, bigKey: bigKey) {
                AudioServicesPlaySystemSound(systemSound)
            }
        }
    }

    /// 手指離開鍵的那一下：機械鍵盤聲音包播鍵「彈回來」的聲音。
    /// 真的鍵盤按下、放開各響一聲，兩聲隔多久看手指按多久；其他按鍵聲放開不出聲。
    /// 豆子、木魚、打字機、筆電、綿密、老電腦嗶聲這幾套沒有彈回聲的音檔，
    /// play 找不到就不播
    func playKeyReleaseSound(for spec: KeySpec) {
        guard keySound.pack != nil else { return }
        Self.keySoundPlayer.play(.up, bigKey: !KeyboardView.isCharacterKey(spec))
    }

    /// 系統鍵盤的字母鍵聲
    private static let characterSound: SystemSoundID = 1104

    /// 系統鍵盤的三種按鍵聲：字母 1104、刪除 1155、空白與功能鍵 1156
    private static func soundID(for action: KeySpec.Action) -> SystemSoundID {
        switch action {
        case .bopomofo, .letter, .text: characterSound
        case .backspace: 1155
        default: 1156
        }
    }
}
