import AudioToolbox
import Foundation

/// 設定頁選按鍵聲時試聽：照鍵盤會播的聲音連按三下（機械鍵盤每一下是按下、彈回兩聲）。
/// 聲音包的音檔只放在鍵盤擴充裡一份，從擴充借來播
@MainActor
enum KeySoundPreview {
    private static let player = KeySoundPlayer()
    /// 兩下之間隔多久
    private static let gap = Duration.milliseconds(140)
    /// 機械鍵盤：按下到彈回隔多久（試聽用固定值；打字時是手指按多久就隔多久）
    private static let hold = Duration.milliseconds(70)
    /// 拉音量滑桿時，兩下試聽至少隔多久：拉得快也不會連成一串
    private static let tickGap = Duration.milliseconds(120)
    private static var lastTick: ContinuousClock.Instant?

    private static let keyboardBundle: Bundle? = Bundle.main.builtInPlugInsURL
        .flatMap { Bundle(url: $0.appendingPathComponent("KeyboardExtension.appex")) }

    /// 選單要列的選項：聲音包只列音檔有包進來的
    static let available: [KeySoundStyle] = KeySoundStyle.allCases.filter { style in
        guard let pack = style.pack else { return true }
        guard let keyboardBundle else { return false }
        return KeySoundPlayer.isInstalled(pack, in: keyboardBundle)
    }

    static func play(_ style: KeySoundStyle) {
        switch style {
        case .system, .off:
            return
        case .distinct:
            Task {
                for id: SystemSoundID in [1104, 1155, 1156] {
                    AudioServicesPlaySystemSound(id)
                    try? await Task.sleep(for: gap)
                }
            }
        default:
            // 其餘都是聲音包（KeySoundStyle.pack 不是 nil）。
            // 沒有彈回聲的那幾套，play(.up) 找不到音檔就不出聲
            guard let keyboardBundle else { return }
            player.gain = KeySoundVolume.gain
            Task {
                await withCheckedContinuation { ready in
                    player.load(pack: style.pack, from: keyboardBundle) { ready.resume() }
                }
                for bigKey in [false, false, true] {
                    player.play(.down, bigKey: bigKey)
                    try? await Task.sleep(for: hold)
                    player.play(.up, bigKey: bigKey)
                    try? await Task.sleep(for: gap)
                }
            }
        }
    }

    /// 拉「按鍵聲音量」滑桿時播一下（按下、彈回各一聲），用剛拉到的音量。
    /// 拉的途中每一格都想播，但兩下至少隔 tickGap；放開時 force，最後停在哪就一定聽得到那個大小
    static func tick(_ style: KeySoundStyle, force: Bool = false) {
        guard let pack = style.pack, let keyboardBundle else { return }
        let now = ContinuousClock.now
        if !force, let lastTick, now - lastTick < tickGap {
            return
        }
        lastTick = now
        player.gain = KeySoundVolume.gain
        Task {
            await withCheckedContinuation { ready in
                player.load(pack: pack, from: keyboardBundle) { ready.resume() }
            }
            player.play(.down, bigKey: false)
            try? await Task.sleep(for: hold)
            player.play(.up, bigKey: false)
        }
    }

    // MARK: - 主題頁的 3D 鍵盤預覽：手指按一下播一下（用同一個播放器）

    /// 預覽露出來時先把選的那套聲音包在背景讀好，按第一下才有聲音
    static func warmUp() {
        guard let keyboardBundle, let pack = KeySoundStyle.saved.pack else { return }
        player.load(pack: pack, from: keyboardBundle)
    }

    /// 預覽看不到了：播放器停掉，不在背景空轉。設定頁要試聽時 play 會自己再開
    static func rest() {
        player.stop()
    }

    /// 手指碰到鍵帽的那一下，照設定頁選的按鍵聲播；選「關閉」不出聲。
    /// 「跟隨 iPhone 設定」在鍵盤上是 playInputClick，那個只有鍵盤裡叫得動，App 裡改播系統鍵盤的字母鍵聲。
    /// 聲音包還沒讀好的那一下不出聲（鍵盤上是退回系統按鍵聲，App 裡沒有那個可以退）
    static func keyDown(bigKey: Bool, isDelete: Bool) {
        let style = KeySoundStyle.saved
        if let pack = style.pack {
            guard let keyboardBundle else { return }
            // 剛在設定頁換了一套的話這裡會在背景讀；已經是這一套就什麼都不做
            player.gain = KeySoundVolume.gain
            player.load(pack: pack, from: keyboardBundle)
            player.play(.down, bigKey: bigKey)
        } else if style == .distinct {
            // 跟鍵盤一樣：字母 1104、刪除 1155、空白與功能鍵 1156
            let big: SystemSoundID = isDelete ? 1155 : 1156
            AudioServicesPlaySystemSound(bigKey ? big : 1104)
        } else if style == .system {
            AudioServicesPlaySystemSound(1104)
        }
    }

    /// 手指離開鍵帽：機械鍵盤聲音包播彈回聲；其他按鍵聲放開不出聲，沒有彈回聲的那幾套找不到音檔也不出聲
    static func keyUp(bigKey: Bool) {
        guard KeySoundStyle.saved.pack != nil else { return }
        player.play(.up, bigKey: bigKey)
    }
}
