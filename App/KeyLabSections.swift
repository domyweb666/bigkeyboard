import SwiftUI

/// 觸覺實驗室上面兩塊：鍵帽的樣子、按鍵聲。
/// 2026-12-12 多米：鍵帽立體很醜、要不要描邊開放選擇，鍵盤弄成他可以調整的，他要測試。
/// 每改一下就通知開著的鍵盤（跟震動同一個通知），在「用真的豆鍵打打看」就看得到、聽得到新的
struct KeyCapLookSection: View {
    @AppStorage(KeyDepthSetting.storageKey, store: SpaceKeySetting.defaults)
    private var raised = false
    @AppStorage(KeyDepthSetting.edgeHeightKey, store: SpaceKeySetting.defaults)
    private var edgeHeight = KeyDepthSetting.defaultEdgeHeight
    @AppStorage(KeyDepthSetting.outlineKey, store: SpaceKeySetting.defaults)
    private var outlined = false
    @AppStorage(KeyDepthSetting.outlineWidthKey, store: SpaceKeySetting.defaults)
    private var outlineWidth = KeyDepthSetting.defaultOutlineWidth

    private static let footer = "立體和描邊可以一起開。兩個都關是原本平的鍵帽。"

    var body: some View {
        DomySection("鍵帽的樣子", footer: Self.footer) {
            VeggieToggleRow(icon: "square.stack.3d.up", title: "立體", isOn: $raised)
            if raised {
                DomyDivider()
                TuningSlider(
                    title: "側邊高度",
                    value: $edgeHeight,
                    range: KeyDepthSetting.edgeHeightRange,
                    step: 0.5,
                    format: { String(format: "%.1f 點", $0) },
                    sample: {}
                )
            }
            DomyDivider()
            VeggieToggleRow(icon: "square.dashed", title: "描邊", isOn: $outlined)
            if outlined {
                DomyDivider()
                TuningSlider(
                    title: "描邊粗細",
                    value: $outlineWidth,
                    range: KeyDepthSetting.outlineWidthRange,
                    step: 0.25,
                    format: { String(format: "%.2f 點", $0) },
                    sample: {}
                )
            }
        }
        .onChange(of: raised) { KeyHapticTuning.postChanged() }
        .onChange(of: edgeHeight) { KeyHapticTuning.postChanged() }
        .onChange(of: outlined) { KeyHapticTuning.postChanged() }
        .onChange(of: outlineWidth) { KeyHapticTuning.postChanged() }
    }
}

/// 觸覺實驗室的「按鍵聲」：選哪套、多大聲，跟設定頁那兩列一樣，改了通知開著的鍵盤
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

/// 按鍵聲選單＋音量滑桿（設定頁、觸覺實驗室共用）。音量只管聲音包，選「關閉」時不放滑桿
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
