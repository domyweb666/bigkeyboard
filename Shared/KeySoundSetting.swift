import Foundation

/// 按鍵聲要哪一種，在 App 設定頁選。
/// 存在 App Group，鍵盤要開完全取用才讀得到；讀不到就是跟隨 iPhone 設定
enum KeySoundStyle: String, CaseIterable, Identifiable {
    /// 系統的按鍵聲：iPhone 的「設定 → 聲音與觸覺 → 鍵盤回饋 → 聲音」開著才響，關著就不出聲。
    /// 選單上原本叫「系統預設」，2026-11-17 多米選了它卻沒聲音，改成看名字就知道是跟著 iPhone 的開關
    case system
    /// 字母、刪除、功能鍵各一種（系統鍵盤的那三種聲音）
    case distinct
    /// 下面九套是 Mechvibes 社群聲音包（docs/make_mechvibes_keysounds.py 切的；
    /// 來源、授權見 CREDITS-KeySounds.txt）。2026-12-09 多米聽過試聽頁，九套都加、
    /// 原本的清脆／厚實／復古拿掉。名字照聲音的感覺取，不寫廠牌、軸的名字
    case thocky
    case asmr
    case creamy
    case blue
    case firstclick
    case mad
    case verve
    case mini
    /// 1985 年家用電腦的按鍵提示音，電子嗶聲，不是機械聲
    case beep
    /// 下面四套是 ElevenLabs 生成的（docs/make_ai_keysounds.py），只有按下聲、沒有彈回聲：
    /// 豆子一顆一顆掉進瓷碗
    case beans
    /// 輕敲木魚
    case woodblock
    /// 老式手動打字機
    case typewriter
    /// 筆電的薄鍵盤，比較安靜
    case laptop
    /// 不出聲
    case off

    static let storageKey = "keySoundStyle"

    var id: String {
        rawValue
    }

    /// 選單上的名字。聲音包照聽起來的感覺取名：不知道錄的是哪家的軸，也不拿別人的商標當選項名
    var title: String {
        switch self {
        case .system: "跟隨 iPhone 設定"
        case .distinct: "三種按鍵聲"
        case .thocky: "機械鍵盤・低沉"
        case .asmr: "機械鍵盤・奶油"
        case .creamy: "機械鍵盤・綿密"
        case .blue: "機械鍵盤・喀噠"
        case .firstclick: "機械鍵盤・輕脆"
        case .mad: "機械鍵盤・爽脆"
        case .verve: "機械鍵盤・啵啵"
        case .mini: "機械鍵盤・喀啦"
        case .beep: "老電腦嗶聲"
        case .beans: "豆子落碗"
        case .woodblock: "木魚"
        case .typewriter: "打字機"
        case .laptop: "筆電鍵盤"
        case .off: "關閉"
        }
    }

    /// 聲音包的音檔檔名用哪個字（keysound-<這個字>-01.wav，跟 rawValue 一樣）；
    /// 不是聲音包為 nil。除了下面三個，其餘都是聲音包：
    /// 新加一種不是聲音包的選項，要加到 nil 那一行
    var pack: String? {
        switch self {
        case .system, .distinct, .off: nil
        default: rawValue
        }
    }

    /// 2026-12-09 拿掉的三套 → 換成聲音最接近的那一套：
    /// 清脆（clicky）→ 爽脆、厚實（tactile）→ 低沉、
    /// 復古（1986 年老鍵盤，喀一聲很響）→ 喀噠。
    /// 不換的話舊選擇讀不出來，會默默變回「跟隨 iPhone 設定」
    private static let retired: [String: KeySoundStyle] = ["crisp": .mad, "thick": .thocky, "vintage": .blue]

    static var saved: KeySoundStyle {
        guard let defaults = SpaceKeySetting.defaults, let raw = defaults.string(forKey: storageKey) else {
            return .system
        }
        if let style = KeySoundStyle(rawValue: raw) {
            return style
        }
        guard let replacement = retired[raw] else { return .system }
        // 寫回去，設定頁的選單（直接讀這個鍵）也跟著顯示新的那套
        defaults.set(replacement.rawValue, forKey: storageKey)
        return replacement
    }
}
