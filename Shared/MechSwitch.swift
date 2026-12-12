import Foundation

/// 機械軸：一種軸綁一組震動＋一套按鍵聲，設定頁「選擇機械軸」只選軸。
/// 2026-12-13 多米：按鍵震動、觸覺實驗室、按鍵聲合成一個「選擇機械軸」，震動手感和聲音直接綁定，讓人選機械軸就好。
/// 不另外存「選了哪一軸」：鍵盤照舊只讀按鍵震動開關、震動參數、按鍵聲三樣，
/// 選一軸就把三樣寫成那一軸的；現在是哪一軸由這三樣倒推（對上我的軸就顯示它的名字，都對不上顯示「自訂」）
enum MechSwitch: String, CaseIterable, Identifiable {
    case red
    case black
    case cream
    case brown
    case purple
    case blue
    case jade

    /// 沒選過的人用哪一軸：黑軸配的聲音是原本的預設（機械鍵盤・低沉），換過來聲音不變
    static let standard = MechSwitch.black

    var id: String {
        rawValue
    }

    var title: String {
        switch self {
        case .red: "紅軸"
        case .black: "黑軸"
        case .cream: "奶油軸"
        case .brown: "茶軸"
        case .purple: "紫軸"
        case .blue: "青軸"
        case .jade: "翡翠軸"
        }
    }

    var detail: String {
        switch self {
        case .red: "輕線性：沒有段落，觸底一下、回頂一下"
        case .black: "重線性：觸底輕一點、回頂比紅軸用力"
        case .cream: "全 POM 線性：悶、滑，帶一點餘震"
        case .brown: "輕段落：觸底前先過一個小凸點"
        case .purple: "強段落：凸點更明顯、更早"
        case .blue: "有聲：觸底前一聲喀，回程小小一聲"
        case .jade: "點擊條：按下、放開都是清楚的喀"
        }
    }

    /// 綁的按鍵聲：照聲音量出來的特性配（.vibe/手感對照-2026-12-10-震動/聲音量測.md）。
    /// 線性軸配沒有前一聲喀的：紅軸輕而俐落（爽脆）、黑軸悶而厚（低沉）、奶油軸偏悶偏軟（綿密）；
    /// 段落軸：茶軸收斂（奶油）、紫軸短而彈（啵啵）；
    /// 有聲軸配量得到觸底前喀一聲的：青軸（喀噠）、翡翠軸按下放開都喀（喀啦）。
    /// 八套裡只有輕脆沒配到，2026-12-13 拿掉
    var sound: KeySoundStyle {
        switch self {
        case .red: .mad
        case .black: .thocky
        case .cream: .creamy
        case .brown: .asmr
        case .purple: .verve
        case .blue: .blue
        case .jade: .mini
        }
    }

    /// 綁的震動：照機械軸按下去的順序做（2026-12-10 多米：要照道理模仿機械軸）：
    /// 按下 → 段落軸先過凸點、有聲軸先「喀」→ 觸底；放開 → 回程可能再過一下 → 彈回頂。
    /// - 線性軸（紅、黑、奶油）沒有前面那一下，差在觸底、回頂的輕重和悶脆
    /// - 段落軸（茶、紫）觸底前一個悶的凸點，紫軸更明顯、更早
    /// - 有聲軸（青、翡翠）觸底前一聲脆的喀；翡翠軸是點擊條，放開也喀得很清楚
    /// 觸底力道比 12-10 那版各加 0.3（最多到 1）：12-12 多米說震動不夠強、不夠即時，
    /// 軸跟軸之間的輕重差不變
    var tuning: KeyHapticTuning {
        switch self {
        case .red:
            Self.mechanical(bottom: (1, 0.55), top: (0.25, 0.6))
        case .black:
            Self.mechanical(bottom: (0.9, 0.5), top: (0.35, 0.6))
        case .cream:
            Self.mechanical(bottom: (1, 0.3), bottomTailMs: 10, top: (0.2, 0.35))
        case .brown:
            Self.mechanical(
                pre: .init(kind: .bump, intensity: 0.35, sharpness: 0.15, gapMs: 18),
                bottom: (0.95, 0.5),
                releasePre: .init(kind: .bump, intensity: 0.2, sharpness: 0.15, gapMs: 15),
                top: (0.25, 0.6)
            )
        case .purple:
            Self.mechanical(
                pre: .init(kind: .bump, intensity: 0.5, sharpness: 0.2, gapMs: 22),
                bottom: (0.9, 0.45),
                releasePre: .init(kind: .bump, intensity: 0.3, sharpness: 0.2, gapMs: 18),
                top: (0.25, 0.55)
            )
        case .blue:
            Self.mechanical(
                pre: .init(kind: .click, intensity: 0.6, sharpness: 1, gapMs: 15),
                bottom: (0.9, 0.5),
                releasePre: .init(kind: .click, intensity: 0.3, sharpness: 1, gapMs: 12),
                top: (0.25, 0.6)
            )
        case .jade:
            Self.mechanical(
                pre: .init(kind: .click, intensity: 0.75, sharpness: 1, gapMs: 15),
                bottom: (0.85, 0.5),
                releasePre: .init(kind: .click, intensity: 0.6, sharpness: 1, gapMs: 12),
                top: (0.2, 0.6)
            )
        }
    }

    /// 現在選的是什麼：某一軸、我的軸（觸覺實驗室配好存起來的）、關閉（震動、聲音都關），
    /// 或在進階細調拉過、對不上任何一把（自訂）
    enum Choice: Equatable {
        case mech(MechSwitch)
        case mine(KeyHapticSavedFeel)
        case off
        case custom

        var title: String {
            switch self {
            case let .mech(mech): mech.title
            case let .mine(feel): feel.name
            case .off: "關閉"
            case .custom: "自訂"
            }
        }

        /// 選的是哪一把我的軸（不是我的軸為 nil）
        var mineID: UUID? {
            if case let .mine(feel) = self {
                return feel.id
            }
            return nil
        }
    }

    /// 從存著的三樣倒推現在是哪一軸
    static var current: Choice {
        choice(haptics: KeyHapticSetting.isOn, tuning: .saved, sound: .saved)
    }

    static func choice(haptics: Bool, tuning: KeyHapticTuning, sound: KeySoundStyle) -> Choice {
        if !haptics, sound == .off {
            return .off
        }
        guard haptics else {
            return .custom
        }
        if let mech = allCases.first(where: { $0.tuning == tuning && $0.sound == sound }) {
            return .mech(mech)
        }
        // 我的軸照排的順序找第一把對得上的。七種軸先比：存了一把跟紅軸一模一樣的，顯示紅軸
        if let feel = KeyHapticSavedFeel.load().first(where: { $0.tuning == tuning && $0.keySound == sound }) {
            return .mine(feel)
        }
        return .custom
    }

    /// 最接近哪一軸（觸覺實驗室配好了寫「最接近茶軸」、舊的手感沒存聲音時配聲音用）
    static func nearest(to tuning: KeyHapticTuning, sound: KeySoundStyle?) -> MechSwitch {
        ranked(by: tuning, sound: sound).first ?? standard
    }

    /// 七種軸照跟這組震動（給了聲音的話連聲音）多像排，最像的在前面
    static func ranked(by tuning: KeyHapticTuning, sound: KeySoundStyle?) -> [MechSwitch] {
        allCases.sorted { distance($0, tuning, sound) < distance($1, tuning, sound) }
    }

    /// 差多少：字鍵觸底的力道、銳利度、尾巴（60 毫秒算 1），放開的力道，
    /// 觸底前那一下、回頂前那一下（回頂前算一半），聲音不一樣多 0.3
    private static func distance(_ mech: MechSwitch, _ tuning: KeyHapticTuning, _ sound: KeySoundStyle?) -> Double {
        let target = mech.tuning
        let letter = abs(target.letter.intensity - tuning.letter.intensity)
            + abs(target.letter.sharpness - tuning.letter.sharpness)
            + abs(target.letter.tailMs - tuning.letter.tailMs) / KeyHapticTuning.tailRange.upperBound
        let release = abs(target.release.intensity - tuning.release.intensity)
        let pres = preDistance(target.pre, tuning.pre) + preDistance(target.releasePre, tuning.releasePre) / 2
        let voice = sound.map { $0 == mech.sound ? 0 : 0.3 } ?? 0
        return letter + release + pres + voice
    }

    /// 前面那一下差多少：一邊有、一邊沒有，或一邊凸點一邊喀，算差 1（比力道差一整條還多，段落感最先分得出來）；
    /// 同一種就比力道和間隔（40 毫秒算 1）
    private static func preDistance(_ a: KeyHapticTuning.Pre, _ b: KeyHapticTuning.Pre) -> Double {
        let aKind = a.isActive ? a.kind : .none
        let bKind = b.isActive ? b.kind : .none
        guard aKind == bKind else { return 1 }
        guard aKind != .none else { return 0 }
        return abs(a.intensity - b.intensity) + abs(a.gapMs - b.gapMs) / KeyHapticTuning.gapRange.upperBound
    }

    /// 選這一軸：按鍵震動打開、震動參數和按鍵聲換成這一軸的，通知開著的鍵盤
    func apply() {
        let defaults = SpaceKeySetting.defaults
        defaults?.set(true, forKey: KeyHapticSetting.storageKey)
        defaults?.set(sound.rawValue, forKey: KeySoundStyle.storageKey)
        // save 會通知開著的鍵盤（震動、按鍵聲、鍵帽一起重讀）
        tuning.save()
    }

    /// 選「關閉」：震動、按鍵聲都關。震動參數留著，之後再選軸會整組換掉
    static func turnOff() {
        let defaults = SpaceKeySetting.defaults
        defaults?.set(false, forKey: KeyHapticSetting.storageKey)
        defaults?.set(KeySoundStyle.off.rawValue, forKey: KeySoundStyle.storageKey)
        KeyHapticTuning.postChanged()
    }

    /// 一種機械軸。bottom、top 是（力道, 銳利度）：觸底是字鍵那一下、回頂是放開那一下（不帶尾巴）。
    /// 大鍵比字鍵重 0.1、悶 0.1，帶 15 毫秒尾巴（大鍵底下衛星軸的嗡）；
    /// 連刪是字鍵力道的六成（取到 0.05）。觸覺實驗室配軸的題目也用它組（KeyLabQuiz）
    static func mechanical(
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
}
