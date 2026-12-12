import Foundation

/// 按鍵震動怎麼震（2026-12-10 多米：打字體感不好，很大一部分是震動沒調好，要能在 App 裡調參數找手感）。
/// 在 App 設定頁「觸覺實驗室」調，存在 App Group（鍵盤要開完全取用才讀得到；讀不到就用 standard）。
/// 鍵盤每次叫出來讀一次；App 改了會發一個跨行程的通知（changedNotification），鍵盤開著也馬上換。
///
/// 兩種震法：
/// - 細調（Core Haptics）：力道、銳利度、尾巴都能調。銳利度低是悶悶的「咚」，高是乾脆的「喀」。
/// - 系統輕點（UIImpactFeedbackGenerator）：只能選五種樣式加力道，就是 2026-11-16 起鍵盤一直用的那種。
///
/// 預設（standard）2026-12-12 起是細調、力道拉滿、偏脆；之前的預設留在 legacy
struct KeyHapticTuning: Codable, Equatable {
    enum Engine: String, Codable, CaseIterable, Identifiable {
        case fine
        case system

        var id: String {
            rawValue
        }

        var title: String {
            switch self {
            case .fine: "細調"
            case .system: "系統輕點"
            }
        }
    }

    /// 系統輕點的五種樣式（UIImpactFeedbackGenerator.FeedbackStyle）
    enum Style: String, Codable, CaseIterable, Identifiable {
        case light
        case medium
        case heavy
        case soft
        case rigid

        var id: String {
            rawValue
        }

        var title: String {
            switch self {
            case .light: "輕"
            case .medium: "中"
            case .heavy: "重"
            case .soft: "軟"
            case .rigid: "硬"
            }
        }
    }

    /// 一下震動
    struct Tap: Codable, Equatable {
        /// 力道 0～1。放開那一下是 0 就不震
        var intensity: Double
        /// 銳利度 0～1：低是悶的、高是脆的（只有細調用得到）
        var sharpness: Double
        /// 尾巴（毫秒）：點一下之後接一小段慢慢變弱的餘震，像鍵帽撞到底的厚度。0 就只有那一點（只有細調用得到）
        var tailMs: Double

        /// 滑桿一格 0.05 是累加出來的，拉回原位可能差一點點（0.55 變 0.5500000001）：
        /// 差不到半格就算一樣，推薦卡才會亮框、「改過」才會消失
        static func == (a: Tap, b: Tap) -> Bool {
            KeyHapticTuning.near(a.intensity, b.intensity) && KeyHapticTuning.near(a.sharpness, b.sharpness)
                && abs(a.tailMs - b.tailMs) < KeyHapticTuning.tailStep / 2
        }
    }

    /// 觸底（或回頂）之前多一下（2026-12-10 多米：要照機械軸的道理模仿手感）。
    /// 機械軸按下去：段落軸先過一個凸點、有聲軸先「喀」一聲，然後才撞到底；放開時回程也可能先過一下，再彈回頂。
    /// 原本一次按鍵只有一下，這裡補上前面那一下。只有細調用得到
    struct Pre: Codable, Equatable {
        enum Kind: String, Codable, CaseIterable, Identifiable {
            /// 沒有：線性軸，直接觸底
            case none
            /// 凸點：悶悶的一小段，先升再降（段落軸，像茶軸）
            case bump
            /// 喀：很短、很脆的一點（有聲軸，像青軸）
            case click

            var id: String {
                rawValue
            }

            var title: String {
                switch self {
                case .none: "無"
                case .bump: "凸點"
                case .click: "喀"
                }
            }
        }

        var kind = Kind.none
        /// 力道 0～1
        var intensity = 0.35
        /// 銳利度 0～1：凸點低一點像、喀高一點像
        var sharpness = 0.2
        /// 這一下到觸底（或回頂）那一下隔多久（毫秒）
        var gapMs = 18.0

        /// 真的會多震這一下（選了凸點或喀、力道不是 0）
        var isActive: Bool {
            kind != .none && intensity > 0
        }

        /// 選「無」的時候其他幾條不用比（藏起來了）；其餘跟 Tap 一樣差不到半格算一樣
        static func == (a: Pre, b: Pre) -> Bool {
            guard a.kind == b.kind else { return false }
            guard a.kind != .none else { return true }
            return KeyHapticTuning.near(a.intensity, b.intensity) && KeyHapticTuning.near(a.sharpness, b.sharpness)
                && abs(a.gapMs - b.gapMs) < KeyHapticTuning.gapStep / 2
        }
    }

    static func == (a: KeyHapticTuning, b: KeyHapticTuning) -> Bool {
        a.engine == b.engine && a.style == b.style && a.pre == b.pre && a.letter == b.letter && a.big == b.big
            && a.releasePre == b.releasePre && a.release == b.release
            && near(a.repeatIntensity, b.repeatIntensity)
    }

    private static func near(_ a: Double, _ b: Double) -> Bool {
        abs(a - b) < step / 2
    }

    // 照一次按鍵的先後排：觸底前 → 觸底（字鍵、大鍵）→ 回頂前 → 回頂（放開）。
    // 新加的欄位舊版存的資料裡沒有，讀的時候要給預設值（檔案最下面的 init(from:)）

    var engine = Engine.system
    var style = Style.light
    /// 觸底之前那一下（字鍵、大鍵都用）
    var pre = Pre()
    /// 字鍵、注音、標點
    var letter = Tap(intensity: 0.7, sharpness: 0.6, tailMs: 0)
    /// 空白、刪除、換行、切換這些大鍵
    var big = Tap(intensity: 0.7, sharpness: 0.4, tailMs: 0)
    /// 放開後、回頂之前那一下
    var releasePre = Pre()
    /// 手指離開鍵的那一下（真的鍵盤彈回來也有一下）
    var release = Tap(intensity: 0, sharpness: 0.9, tailMs: 0)
    /// 按住刪除鍵連刪，每刪一下的力道（銳利度跟字鍵一樣）
    var repeatIntensity = 0.7

    static let storageKey = "keyHapticTuning"
    /// 跨行程通知的名字（Darwin 通知，不帶資料；收到的人自己去 App Group 讀）
    static let changedNotification = "org.domyweb.bigkeyboard.keyHapticTuningChanged"

    /// 預設的震法。2026-12-12 多米：震動感不強烈、按下沒有即時的感覺，要即時、強一點。
    /// 改成細調（Core Haptics，手指一碰到鍵就震，不用等系統輕點排隊）、力道拉滿、偏脆，放開不震
    static let standard = KeyHapticTuning(
        engine: .fine,
        letter: Tap(intensity: 1, sharpness: 0.7, tailMs: 0),
        big: Tap(intensity: 1, sharpness: 0.5, tailMs: 0),
        repeatIntensity: 0.6
    )
    /// 12-12 之前的預設（系統輕點・輕、力道 0.7）。存的跟它一樣的人（沒調過、按過「回到原本的震法」）換成新的預設
    static let legacy = KeyHapticTuning()

    static let range: ClosedRange<Double> = 0 ... 1
    static let step = 0.05
    static let tailRange: ClosedRange<Double> = 0 ... 60
    static let tailStep = 5.0
    static let gapRange: ClosedRange<Double> = 0 ... 40
    static let gapStep = 1.0

    /// App Group 裡存的；沒存過、讀不到、格式不對、跟舊的預設一樣都是 standard
    static var saved: KeyHapticTuning {
        guard let data = SpaceKeySetting.defaults?.data(forKey: storageKey),
              let tuning = try? JSONDecoder().decode(KeyHapticTuning.self, from: data),
              tuning != legacy
        else { return standard }
        return tuning
    }

    /// 存起來，通知開著的鍵盤重讀
    func save() {
        guard let data = try? JSONEncoder().encode(self) else { return }
        SpaceKeySetting.defaults?.set(data, forKey: Self.storageKey)
        Self.postChanged()
    }

    /// 告訴開著的鍵盤：震動設定改了（「按鍵震動」開關也走這個）
    static func postChanged() {
        CFNotificationCenterPostNotification(
            CFNotificationCenterGetDarwinNotifyCenter(),
            CFNotificationName(changedNotification as CFString),
            nil,
            nil,
            true
        )
    }

    /// 複製給人看、貼回對話的一行一行參數
    var summary: String {
        func tap(_ name: String, _ t: Tap) -> String {
            String(format: "%@：力道 %.2f、銳利度 %.2f、尾巴 %.0f 毫秒", name, t.intensity, t.sharpness, t.tailMs)
        }
        /// 選「無」就不寫這一行
        func preLine(_ name: String, _ p: Pre) -> String? {
            guard p.kind != .none else { return nil }
            return String(
                format: "%@：%@、力道 %.2f、銳利度 %.2f、隔 %.0f 毫秒",
                name,
                p.kind.title,
                p.intensity,
                p.sharpness,
                p.gapMs
            )
        }
        let lines: [String?] = [
            "震法：\(engine.title)" + (engine == .system ? "・\(style.title)" : ""),
            preLine("觸底前", pre),
            tap("字鍵", letter),
            tap("大鍵", big),
            preLine("回頂前", releasePre),
            tap("放開", release),
            String(format: "連刪：力道 %.2f", repeatIntensity),
        ]
        return lines.compactMap { $0 }.joined(separator: "\n")
    }
}

extension KeyHapticTuning {
    /// 從存的 JSON 讀：沒有的欄位用預設值。2026-12-10 加了觸底前、回頂前（pre、releasePre），
    /// 之前存的沒有這兩個；不這樣讀會整組讀不出來，現在的參數和自己存的手感都會默默變回原本的。
    /// 寫在 extension 裡，自動產生的逐欄 init（推薦手感用的）才不會不見
    init(from decoder: Decoder) throws {
        self.init()
        let container = try decoder.container(keyedBy: CodingKeys.self)
        engine = try container.decodeIfPresent(Engine.self, forKey: .engine) ?? engine
        style = try container.decodeIfPresent(Style.self, forKey: .style) ?? style
        pre = try container.decodeIfPresent(Pre.self, forKey: .pre) ?? pre
        letter = try container.decodeIfPresent(Tap.self, forKey: .letter) ?? letter
        big = try container.decodeIfPresent(Tap.self, forKey: .big) ?? big
        releasePre = try container.decodeIfPresent(Pre.self, forKey: .releasePre) ?? releasePre
        release = try container.decodeIfPresent(Tap.self, forKey: .release) ?? release
        repeatIntensity = try container.decodeIfPresent(Double.self, forKey: .repeatIntensity) ?? repeatIntensity
    }
}
