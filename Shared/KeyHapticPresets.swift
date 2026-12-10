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

    static let groups = [
        KeyHapticPresetGroup(title: recommendedTitle, presets: recommended),
        KeyHapticPresetGroup(title: "機械軸", presets: switches),
        KeyHapticPresetGroup(title: "配按鍵聲", presets: KeySoundStyle.allCases.compactMap(matched(for:))),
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

    // MARK: - 機械軸

    /// 照機械軸按下去的順序做（2026-12-10 多米：要照道理模仿機械軸）：
    /// 按下 → 段落軸先過凸點、有聲軸先「喀」→ 觸底；放開 → 回程可能再過一下 → 彈回頂。
    /// - 線性軸（紅、黑、奶油）沒有前面那一下，差在觸底、回頂的輕重和悶脆
    /// - 段落軸（茶、紫）觸底前一個悶的凸點，紫軸更明顯、更早
    /// - 有聲軸（青、翡翠）觸底前一聲脆的喀；翡翠軸是點擊條，放開也喀得很清楚
    private static let switches = [
        KeyHapticPreset(
            name: "紅軸",
            detail: "輕線性：沒有段落，觸底一下、回頂一下",
            tuning: mechanical(bottom: (0.7, 0.55), top: (0.25, 0.6))
        ),
        KeyHapticPreset(
            name: "黑軸",
            detail: "重線性：觸底輕一點、回頂比紅軸用力",
            tuning: mechanical(bottom: (0.6, 0.5), top: (0.35, 0.6))
        ),
        KeyHapticPreset(
            name: "奶油軸",
            detail: "全 POM 線性：悶、滑，帶一點餘震",
            tuning: mechanical(bottom: (0.7, 0.3), bottomTailMs: 10, top: (0.2, 0.35))
        ),
        KeyHapticPreset(
            name: "茶軸",
            detail: "輕段落：觸底前先過一個小凸點",
            tuning: mechanical(
                pre: .init(kind: .bump, intensity: 0.35, sharpness: 0.15, gapMs: 18),
                bottom: (0.65, 0.5),
                releasePre: .init(kind: .bump, intensity: 0.2, sharpness: 0.15, gapMs: 15),
                top: (0.25, 0.6)
            )
        ),
        KeyHapticPreset(
            name: "紫軸",
            detail: "強段落：凸點更明顯、更早",
            tuning: mechanical(
                pre: .init(kind: .bump, intensity: 0.5, sharpness: 0.2, gapMs: 22),
                bottom: (0.6, 0.45),
                releasePre: .init(kind: .bump, intensity: 0.3, sharpness: 0.2, gapMs: 18),
                top: (0.25, 0.55)
            )
        ),
        KeyHapticPreset(
            name: "青軸",
            detail: "有聲：觸底前一聲喀，回程小小一聲",
            tuning: mechanical(
                pre: .init(kind: .click, intensity: 0.6, sharpness: 1, gapMs: 15),
                bottom: (0.6, 0.5),
                releasePre: .init(kind: .click, intensity: 0.3, sharpness: 1, gapMs: 12),
                top: (0.25, 0.6)
            )
        ),
        KeyHapticPreset(
            name: "翡翠軸",
            detail: "點擊條：按下、放開都是清楚的喀",
            tuning: mechanical(
                pre: .init(kind: .click, intensity: 0.75, sharpness: 1, gapMs: 15),
                bottom: (0.55, 0.5),
                releasePre: .init(kind: .click, intensity: 0.6, sharpness: 1, gapMs: 12),
                top: (0.2, 0.6)
            )
        ),
    ]

    /// 一種機械軸。bottom、top 是（力道, 銳利度）：觸底是字鍵那一下、回頂是放開那一下（不帶尾巴）。
    /// 大鍵比字鍵重 0.1、悶 0.1，帶 15 毫秒尾巴（大鍵底下衛星軸的嗡）；
    /// 連刪是字鍵力道的六成（取到 0.05）
    private static func mechanical(
        pre: KeyHapticTuning.Pre = KeyHapticTuning.Pre(),
        bottom: (intensity: Double, sharpness: Double),
        bottomTailMs: Double = 0,
        releasePre: KeyHapticTuning.Pre = KeyHapticTuning.Pre(),
        top: (intensity: Double, sharpness: Double)
    ) -> KeyHapticTuning {
        KeyHapticTuning(
            engine: .fine,
            style: .light,
            pre: pre,
            letter: .init(intensity: bottom.intensity, sharpness: bottom.sharpness, tailMs: bottomTailMs),
            big: .init(intensity: snap(bottom.intensity + 0.1), sharpness: snap(bottom.sharpness - 0.1), tailMs: 15),
            releasePre: releasePre,
            release: .init(intensity: top.intensity, sharpness: top.sharpness, tailMs: 0),
            repeatIntensity: snap(bottom.intensity * 0.6)
        )
    }

    /// 對齊滑桿一格 0.05、夾在 0～1
    private static func snap(_ value: Double) -> Double {
        min(max((value / KeyHapticTuning.step).rounded() * KeyHapticTuning.step, 0), 1)
    }

    // MARK: - 配按鍵聲

    /// 配某一套按鍵聲的手感：數值從那套聲音量出來（docs/measure_keysound_haptics.py 量每一聲的起音、
    /// 兩段聲音隔多久、悶脆），量好再填。還沒量的回傳 nil，這一組就整組不顯示
    static func matched(for _: KeySoundStyle) -> KeyHapticPreset? {
        nil
    }
}
