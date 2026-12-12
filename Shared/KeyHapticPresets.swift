import Foundation

/// 操控台上的起點：先挑一個接近的，再一條一條拉
struct KeyHapticPreset: Identifiable {
    let name: String
    /// 一句話說它是什麼感覺
    let detail: String
    let tuning: KeyHapticTuning

    var id: String {
        name
    }

    /// 每一組的每一張攤平（看現在的參數是不是某一張卡用）
    static var all: [KeyHapticPreset] {
        KeyHapticPresetGroup.groups.flatMap(\.presets)
    }
}

/// 一組起點，操控台上各有一個小標：推薦、機械軸、配按鍵聲。沒有卡的組不顯示
struct KeyHapticPresetGroup: Identifiable {
    let title: String
    let presets: [KeyHapticPreset]

    var id: String {
        title
    }

    static let recommendedTitle = "推薦"
    /// 這一組底下多一個「震動跟著按鍵聲換」的開關
    static let soundTitle = "配按鍵聲"

    static let groups = [
        KeyHapticPresetGroup(title: recommendedTitle, presets: recommended),
        KeyHapticPresetGroup(
            title: "機械軸",
            presets: MechSwitch.allCases.map { KeyHapticPreset(name: $0.title, detail: $0.detail, tuning: $0.tuning) }
        ),
        KeyHapticPresetGroup(
            title: soundTitle,
            presets: KeySoundStyle.allCases.compactMap { KeyHapticPreset.matched(for: $0) }
        ),
    ].filter { !$0.presets.isEmpty }

    // MARK: - 推薦

    /// 推薦的三種手感（2026-12-10 多米：先給三個覺得可能好的，再從裡面改或新增）。
    /// 都用細調，從輕到重排：
    /// - 輕脆：像 iPhone 原生鍵盤，短、偏脆、不搶戲。打字快的人最不容易膩
    /// - 清脆：銳利度拉滿的「喀」，每一下最分明，快打也一下一下分得開
    /// - 扎實：字鍵帶一點點餘震、大鍵更悶更厚，放開再輕一下，最接近實體機械鍵盤
    private static let recommended = [
        KeyHapticPreset(
            name: "輕脆",
            detail: "像 iPhone 原生鍵盤：短、偏脆、不搶戲",
            tuning: fine(
                letter: .init(intensity: 0.55, sharpness: 0.7, tailMs: 0),
                big: .init(intensity: 0.7, sharpness: 0.45, tailMs: 0),
                repeatIntensity: 0.4
            )
        ),
        KeyHapticPreset(
            name: "清脆",
            detail: "很乾的「喀」，快打也一下一下分得開",
            tuning: fine(
                letter: .init(intensity: 0.6, sharpness: 1, tailMs: 0),
                big: .init(intensity: 0.7, sharpness: 0.75, tailMs: 0),
                repeatIntensity: 0.35
            )
        ),
        KeyHapticPreset(
            name: "扎實",
            detail: "按下厚一點、放開再輕一下，像實體機械鍵盤",
            tuning: fine(
                letter: .init(intensity: 0.7, sharpness: 0.45, tailMs: 5),
                big: .init(intensity: 0.85, sharpness: 0.25, tailMs: 20),
                release: .init(intensity: 0.3, sharpness: 0.85, tailMs: 0),
                repeatIntensity: 0.45
            )
        ),
    ]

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
}

// MARK: - 配按鍵聲

extension KeyHapticPreset {
    /// 配某一套按鍵聲的手感，卡片名字就是那套聲音的名字。系統的聲音、關閉沒有（nil）
    static func matched(for style: KeySoundStyle) -> KeyHapticPreset? {
        guard let feel = soundFeels[style] else { return nil }
        return KeyHapticPreset(name: style.title, detail: feel.detail, tuning: feel.tuning)
    }

    /// 數值從每套聲音量出來（docs/measure_keysound_haptics.py，方法和量到的在
    /// .vibe/手感對照-2026-12-10-震動/聲音量測.md）：撞到底那一下的頻率高低換成銳利度、
    /// 聲音多飽換成力道、拖多久換成尾巴，喀噠、喀啦量到觸底前早 6～7 毫秒有一聲喀。
    /// 量完再手調過（2026-12-10）：
    /// - 大鍵至少比字鍵重 0.05（量出來有的比字鍵輕，打起來分不出大鍵）
    /// - 放開乘 0.6，對齊彈回聲播放時的大小
    /// 沒寫前一下的就是沒有；放開力道沒寫的是那套沒有彈回聲，放開不震
    private static let soundFeels: [KeySoundStyle: (detail: String, tuning: KeyHapticTuning)] = [
        .thocky: ("悶而厚，觸底帶一點餘震，放開輕輕一下", sound(
            letter: tap(0.75, 0.45, 10), big: tap(0.8, 0.25, 15), release: tap(0.2, 0.7, 5), repeatIntensity: 0.45
        )),
        .asmr: ("輕、乾淨，按下放開都很收斂", sound(
            letter: tap(0.5, 0.55, 0), big: tap(0.6, 0.45, 0), release: tap(0.15, 0.6, 0), repeatIntensity: 0.3
        )),
        .creamy: ("偏悶偏軟，放開不震", sound(
            letter: tap(0.65, 0.35, 0), big: tap(0.7, 0.35, 5), repeatIntensity: 0.4
        )),
        .blue: ("觸底前先一聲小小的喀", sound(
            pre: click(0.2, gapMs: 7),
            letter: tap(0.6, 0.65, 0), big: tap(0.65, 0.55, 0), release: tap(0.2, 0.6, 5), repeatIntensity: 0.35
        )),
        .mad: ("輕、乾，一下一下很俐落", sound(
            letter: tap(0.5, 0.5, 0), big: tap(0.55, 0.5, 0), release: tap(0.15, 0.55, 0), repeatIntensity: 0.3
        )),
        .verve: ("很脆很短，大鍵更亮", sound(
            letter: tap(0.55, 0.8, 0), big: tap(0.6, 0.9, 0), release: tap(0.15, 0.55, 0), repeatIntensity: 0.3
        )),
        .mini: ("按下、放開都先喀一聲", sound(
            pre: click(0.45, gapMs: 7),
            letter: tap(0.7, 0.7, 5), big: tap(0.75, 0.85, 10),
            releasePre: click(0.2, gapMs: 6), release: tap(0.2, 0.7, 10), repeatIntensity: 0.4
        )),
    ]

    private static func tap(_ intensity: Double, _ sharpness: Double, _ tailMs: Double) -> KeyHapticTuning.Tap {
        KeyHapticTuning.Tap(intensity: intensity, sharpness: sharpness, tailMs: tailMs)
    }

    /// 喀：銳利度都是 1
    private static func click(_ intensity: Double, gapMs: Double) -> KeyHapticTuning.Pre {
        KeyHapticTuning.Pre(kind: .click, intensity: intensity, sharpness: 1, gapMs: gapMs)
    }

    private static func sound(
        pre: KeyHapticTuning.Pre = KeyHapticTuning.Pre(),
        letter: KeyHapticTuning.Tap,
        big: KeyHapticTuning.Tap,
        releasePre: KeyHapticTuning.Pre = KeyHapticTuning.Pre(),
        release: KeyHapticTuning.Tap = KeyHapticTuning.Tap(intensity: 0, sharpness: 0.9, tailMs: 0),
        repeatIntensity: Double
    ) -> KeyHapticTuning {
        KeyHapticTuning(
            engine: .fine,
            pre: pre,
            letter: letter,
            big: big,
            releasePre: releasePre,
            release: release,
            repeatIntensity: repeatIntensity
        )
    }
}

/// 「選按鍵聲時，震動跟著換」（2026-12-10 多米）：開著的話，在設定頁換按鍵聲，
/// 震動就換成那套聲音配好的手感（沒有配的不換）。存在 App Group，預設關；「清除所有資料」一起清
enum KeyHapticFollowsSound {
    static let storageKey = "keyHapticFollowsSound"

    static var isOn: Bool {
        SpaceKeySetting.defaults?.bool(forKey: storageKey) ?? false
    }

    /// 開著、這套聲音有配好的手感：存成現在的震動（save 會通知開著的鍵盤），回傳它讓 App 的播放器也換。
    /// 沒開或沒有配的回傳 nil，什麼都不動
    static func follow(_ style: KeySoundStyle) -> KeyHapticTuning? {
        guard isOn, let preset = KeyHapticPreset.matched(for: style) else { return nil }
        preset.tuning.save()
        return preset.tuning
    }
}
