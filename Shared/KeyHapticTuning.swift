import Foundation

/// 按鍵震動怎麼震（2026-12-10 多米：打字體感不好，很大一部分是震動沒調好，要能在 App 裡調參數找手感）。
/// 在 App 設定頁「震動操控台」調，存在 App Group（鍵盤要開完全取用才讀得到；讀不到就用 standard）。
/// 鍵盤每次叫出來讀一次；App 改了會發一個跨行程的通知（changedNotification），鍵盤開著也馬上換。
///
/// 兩種震法：
/// - 細調（Core Haptics）：力道、銳利度、尾巴都能調。銳利度低是悶悶的「咚」，高是乾脆的「喀」。
/// - 系統輕點（UIImpactFeedbackGenerator）：只能選五種樣式加力道，就是 2026-11-16 起鍵盤一直用的那種。
///
/// 預設（standard）跟改版前完全一樣（系統輕點・輕、力道 0.7），不調就不會變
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
    }

    var engine = Engine.system
    var style = Style.light
    /// 字鍵、注音、標點
    var letter = Tap(intensity: 0.7, sharpness: 0.6, tailMs: 0)
    /// 空白、刪除、換行、切換這些大鍵
    var big = Tap(intensity: 0.7, sharpness: 0.4, tailMs: 0)
    /// 手指離開鍵的那一下（真的鍵盤彈回來也有一下）
    var release = Tap(intensity: 0, sharpness: 0.9, tailMs: 0)
    /// 按住刪除鍵連刪，每刪一下的力道（銳利度跟字鍵一樣）
    var repeatIntensity = 0.7

    static let storageKey = "keyHapticTuning"
    /// 跨行程通知的名字（Darwin 通知，不帶資料；收到的人自己去 App Group 讀）
    static let changedNotification = "org.domyweb.bigkeyboard.keyHapticTuningChanged"

    /// 改版前的震法
    static let standard = KeyHapticTuning()

    static let range: ClosedRange<Double> = 0 ... 1
    static let step = 0.05
    static let tailRange: ClosedRange<Double> = 0 ... 60
    static let tailStep = 5.0

    /// App Group 裡存的；沒存過、讀不到、格式不對都是 standard
    static var saved: KeyHapticTuning {
        guard let data = SpaceKeySetting.defaults?.data(forKey: storageKey),
              let tuning = try? JSONDecoder().decode(KeyHapticTuning.self, from: data)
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
        return [
            "震法：\(engine.title)" + (engine == .system ? "・\(style.title)" : ""),
            tap("字鍵", letter),
            tap("大鍵", big),
            tap("放開", release),
            String(format: "連刪：力道 %.2f", repeatIntensity),
        ].joined(separator: "\n")
    }
}

/// 操控台上的起點：先挑一個接近的，再一條一條拉
struct KeyHapticPreset: Identifiable {
    let name: String
    /// 一句話說它是什麼感覺
    let detail: String
    let tuning: KeyHapticTuning

    var id: String {
        name
    }

    private static func fine(
        letter: KeyHapticTuning.Tap,
        big: KeyHapticTuning.Tap,
        release: KeyHapticTuning.Tap = KeyHapticTuning.Tap(intensity: 0, sharpness: 0.9, tailMs: 0),
        repeatIntensity: Double
    ) -> KeyHapticTuning {
        KeyHapticTuning(
            engine: .fine,
            style: .light,
            letter: letter,
            big: big,
            release: release,
            repeatIntensity: repeatIntensity
        )
    }

    static let all = [
        KeyHapticPreset(name: "原本的", detail: "改版前一直用的：系統輕點・輕", tuning: .standard),
        KeyHapticPreset(
            name: "貼近原生",
            detail: "短、偏脆、不搶戲；大鍵稍微悶一點",
            tuning: fine(
                letter: .init(intensity: 0.55, sharpness: 0.65, tailMs: 0),
                big: .init(intensity: 0.65, sharpness: 0.45, tailMs: 0),
                repeatIntensity: 0.4
            )
        ),
        KeyHapticPreset(
            name: "清脆",
            detail: "很乾很短的「喀」，快打也不糊",
            tuning: fine(
                letter: .init(intensity: 0.5, sharpness: 0.95, tailMs: 0),
                big: .init(intensity: 0.6, sharpness: 0.8, tailMs: 0),
                repeatIntensity: 0.35
            )
        ),
        KeyHapticPreset(
            name: "厚實",
            detail: "悶悶的「咚」，帶一點餘震",
            tuning: fine(
                letter: .init(intensity: 0.75, sharpness: 0.25, tailMs: 10),
                big: .init(intensity: 0.9, sharpness: 0.15, tailMs: 25),
                repeatIntensity: 0.5
            )
        ),
        KeyHapticPreset(
            name: "機械鍵盤",
            detail: "按下一下、放開再輕一下",
            tuning: fine(
                letter: .init(intensity: 0.65, sharpness: 0.6, tailMs: 0),
                big: .init(intensity: 0.75, sharpness: 0.4, tailMs: 10),
                release: .init(intensity: 0.3, sharpness: 0.9, tailMs: 0),
                repeatIntensity: 0.45
            )
        ),
        KeyHapticPreset(
            name: "極輕",
            detail: "幾乎只是提醒手指有按到",
            tuning: fine(
                letter: .init(intensity: 0.3, sharpness: 0.75, tailMs: 0),
                big: .init(intensity: 0.4, sharpness: 0.6, tailMs: 0),
                repeatIntensity: 0.2
            )
        ),
    ]
}
