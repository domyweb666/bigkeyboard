import Foundation

/// 我的軸：自己配的一把軸，存名字、震動參數、按鍵聲。
/// 2026-12-13 多米選了觸覺實驗室改版「方向 C：二選一配一把軸」和「A3：選擇機械軸多了我的軸」：
/// 在觸覺實驗室配好、取名存起來，排在「選擇機械軸」七種軸下面，可以選、長按改名或刪除。
/// 原本是震動操控台「自己存的手感」，只存震動。沿用同一個型別和 App Group 的 key，舊的照樣讀得到；
/// 舊資料沒有按鍵聲（sound 是 nil），用最接近的那一軸配的聲音。
/// 「清除所有資料」一起清（DataSettingsSection 清 storageKey）
struct KeyHapticSavedFeel: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var tuning: KeyHapticTuning
    /// 按鍵聲（KeySoundStyle 的 rawValue）。存字串不存列舉：哪天拿掉一套聲音，整份清單也不會讀不出來
    var sound: String?

    static let storageKey = "keyHapticSavedFeels"
    /// 最多幾把（2026-12-13 代決：選擇機械軸頁兩欄排，10 把是 5 列，再多要捲很久才看得到底下的觸覺實驗室）
    static let limit = 10

    /// 這把軸的按鍵聲：沒存（舊資料）或認不得的，用最接近的那一軸配的
    var keySound: KeySoundStyle {
        sound.flatMap(KeySoundStyle.init(rawValue:)) ?? MechSwitch.nearest(to: tuning, sound: nil).sound
    }

    static func load() -> [KeyHapticSavedFeel] {
        guard let data = SpaceKeySetting.defaults?.data(forKey: storageKey) else { return [] }
        return (try? JSONDecoder().decode([KeyHapticSavedFeel].self, from: data)) ?? []
    }

    static func store(_ feels: [KeyHapticSavedFeel]) {
        guard let data = try? JSONEncoder().encode(feels) else { return }
        SpaceKeySetting.defaults?.set(data, forKey: storageKey)
    }

    /// 預設名字「我的軸 N」，N 從 1 找起、跳過已經有的（刪過一把再存不會撞名）
    static func nextName(in feels: [KeyHapticSavedFeel]) -> String {
        let names = Set(feels.map(\.name))
        let number = (1 ... feels.count + 1).first { !names.contains("我的軸 \($0)") } ?? feels.count + 1
        return "我的軸 \(number)"
    }

    /// 換成這把軸：按鍵震動打開、震動參數和按鍵聲換成這把的，通知開著的鍵盤（跟 MechSwitch.apply 一樣）
    func apply() {
        Self.use(tuning: tuning, sound: keySound)
    }

    /// 換成這組震動＋按鍵聲（觸覺實驗室配好了「直接用」「再細調」也走這裡，不用先存）
    static func use(tuning: KeyHapticTuning, sound: KeySoundStyle) {
        let defaults = SpaceKeySetting.defaults
        defaults?.set(true, forKey: KeyHapticSetting.storageKey)
        defaults?.set(sound.rawValue, forKey: KeySoundStyle.storageKey)
        // save 會通知開著的鍵盤（震動、按鍵聲、鍵帽一起重讀）
        tuning.save()
    }
}
