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

    /// 讀檔時把 40 毫秒後的低頻尾巴淡掉、80 毫秒截掉（KeySoundPlayer.trim）：機械鍵盤八套。
    /// 老電腦嗶聲本來就只有 48 毫秒；豆子、木魚、打字機、筆電鍵盤是另外生成的，尾音就是那個聲音，
    /// 2026-12-09 也沒量到它們的問題，不動
    var shortensTail: Bool {
        switch self {
        case .thocky, .asmr, .creamy, .blue, .firstclick, .mad, .verve, .mini: true
        default: false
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

/// 按鍵聲音量：聲音包每一聲乘上多少（dB，0 是音檔對齊後原本的大小），在 App 設定頁「按鍵聲」底下拉。
/// 存在 App Group，鍵盤每次叫出來時讀；讀不到（沒開完全取用、或沒拉過）就是預設值。
/// 只管聲音包：「跟隨 iPhone 設定」「三種按鍵聲」是系統的聲音，豆鍵調不動
enum KeySoundVolume {
    static let storageKey = "keySoundVolume"
    /// 預設 -12 dB。2026-12-09 多米錄影：沒壓的時候一聲峰值 -1.4 dBFS、快打就削頂破音，
    /// 另一個鍵盤小 50 dB 以上。先壓 12 dB，剩下的讓多米自己拉
    static let defaultDecibels = -12.0
    /// 滑桿的範圍與一格多少。最小 -40 dB 比預設再小 28 dB，還不夠小再往下開。
    /// 最大只到 -6 dB，不開到 0 dB（2026-12-09 以前的大小）：0 dB 時單獨一聲就到 -0.4 dBFS，
    /// 兩聲同時開始就可能超過滿刻度，KeySoundPlayer 為了不削頂只能把後面那聲壓小，快打時會有鍵像沒聲音。
    /// 電腦模擬每秒 10～20 下、八套機械鍵盤：-6 dB 兩萬聲裡壓到 51 聲（0.26%），-4 dB 就壓到 2.3%、有的整聲不見
    static let range: ClosedRange<Double> = -40 ... -6
    static let step = 2.0

    static var defaultGain: Float {
        linear(defaultDecibels)
    }

    static var decibels: Double {
        guard let value = SpaceKeySetting.defaults?.object(forKey: storageKey) as? Double else {
            return defaultDecibels
        }
        return min(max(value, range.lowerBound), range.upperBound)
    }

    /// 乘在聲音上的倍數
    static var gain: Float {
        linear(decibels)
    }

    private static func linear(_ decibels: Double) -> Float {
        Float(pow(10, decibels / 20))
    }
}
