import SwiftUI

/// 觸覺實驗室的「按鍵聲」：選哪套、多大聲，改了通知開著的鍵盤（設定頁只選軸，這裡可以震動、聲音分開配）
struct KeySoundLabSection: View {
    @AppStorage(KeySoundStyle.storageKey, store: SpaceKeySetting.defaults)
    private var keySound = KeySoundStyle.defaultStyle
    @AppStorage(KeySoundVolume.storageKey, store: SpaceKeySetting.defaults)
    private var keySoundVolume = KeySoundVolume.defaultDecibels

    private static let footer = "按鍵聲跟著 iPhone 的媒體音量走（側邊音量鍵），靜音模式時不響。"

    var body: some View {
        DomySection("按鍵聲", footer: Self.footer) {
            KeySoundRows(keySound: $keySound, keySoundVolume: $keySoundVolume)
        }
        .onChange(of: keySound) { KeyHapticTuning.postChanged() }
        .onChange(of: keySoundVolume) { KeyHapticTuning.postChanged() }
    }
}

/// 按鍵聲選單＋音量滑桿（觸覺實驗室用）。音量只管聲音包，選「關閉」時不放滑桿
struct KeySoundRows: View {
    @Binding var keySound: KeySoundStyle
    @Binding var keySoundVolume: Double
    /// 設定頁還沒收到鍵盤資料時淡掉
    var dim = 1.0

    var body: some View {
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
        .opacity(dim)
        // 選了就先播給人聽，不用切去別的 App 打字才知道是什麼聲音
        .onChange(of: keySound) { _, style in
            KeySoundPreview.play(style)
            // 成就「試音」：聽過幾種
            Achievements.recordSound(style)
            // 觸覺實驗室「選按鍵聲時，震動跟著換」開著：震動換成這套聲音配好的手感
            if let tuning = KeyHapticFollowsSound.follow(style) {
                KeyHapticPlayer.app.apply(tuning)
            }
        }
        if keySound.pack != nil {
            DomyDivider()
            KeySoundVolumeRow(volume: $keySoundVolume, style: keySound)
                .opacity(dim)
        }
    }
}
