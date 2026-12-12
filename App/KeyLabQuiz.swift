import Foundation

/// 觸覺實驗室「二選一配一把軸」的五題（2026-12-13 多米選了改版設計稿方向 C）。
/// 像配眼鏡問「1 比較清楚還是 2」：每題 A、B 兩組（震動＋按鍵聲）只差一件事，各按幾下、選喜歡的那邊，五題配出一把軸。
/// 還沒答的題目先用「差不多，都可以」那一檔，所以每一題的 A、B 除了這題問的，其他都一樣。
///
/// 數值都從七種軸（MechSwitch.tuning）推出來，組法跟七種軸一樣走 MechSwitch.mechanical
/// （大鍵比字鍵重 0.1、悶 0.1、帶 15 毫秒尾巴，連刪是字鍵力道的六成）。每題調的參數：
/// 1. 力道：字鍵觸底的力道（大鍵、連刪跟著動）。
///    輕 0.8（比最輕的翡翠軸 0.85 再輕一格，跟重的差 0.2 才摸得出來）、重 1（紅軸、奶油軸）、
///    都可以 0.9（黑軸、紫軸、青軸）
/// 2. 段落：觸底前多不多一下。直接到底＝線性軸（紅、黑、奶油）；先過一下＝段落軸、有聲軸。
///    是凸點還是喀看第 3 題：凸點 力道 0.45、銳利度 0.15、隔 20 毫秒（茶軸 0.35／18 和紫軸 0.5／22 的中間）；
///    喀 力道 0.65、銳利度 1、隔 15 毫秒（青軸 0.6、翡翠軸 0.75 的中間，兩軸都隔 15）。
///    都可以＝直接到底（預設的黑軸是線性）
/// 3. 悶或脆：字鍵觸底的銳利度和尾巴、放開那一下的銳利度；有段落的話，前面那一下換成凸點或喀。
///    悶 銳利度 0.3、尾巴 10 毫秒、放開 0.35（奶油軸）；脆 0.55、沒尾巴、放開 0.6（紅軸）；
///    都可以 0.5、沒尾巴、放開 0.6（黑、茶、青軸）。前面那一下：悶是凸點、脆是喀、都可以是凸點
/// 4. 放開回彈：放開那一下的力道；有段落的話，回頂前也多一下。
///    不震：力道 0、回頂前沒有（七種軸放開都有一下，這是再往下一檔，像以前配綿密聲音那張）；
///    彈一下：力道 0.35（黑軸），回頂前 凸點 0.3／隔 18（紫軸）或喀 0.45／隔 12（青軸 0.3、翡翠軸 0.6 的中間）；
///    都可以：力道 0.25（紅、茶、紫、青軸），回頂前 凸點 0.2／隔 15（茶軸）或喀 0.3／隔 12（青軸）
/// 5. 按鍵聲：兩邊震動都照前四題，A 是震動最接近的那一軸配的聲音，B 是第二接近那一軸配的。都可以＝A。
///    前四題兩邊用同一套聲音（現在選的那套；關閉的話用預設黑軸的低沉），只比震動
struct KeyLabQuiz: Equatable {
    enum Question: Int, CaseIterable, Identifiable {
        case weight
        case travel
        case tone
        case rebound
        case sound

        var id: Int {
            rawValue
        }

        var title: String {
            switch self {
            case .weight: "力道"
            case .travel: "段落"
            case .tone: "悶或脆"
            case .rebound: "放開回彈"
            case .sound: "按鍵聲"
            }
        }
    }

    /// 選了哪一邊
    enum Pick: Equatable {
        case a
        case b
        /// 差不多，都可以
        case either
    }

    private static let bump = KeyHapticTuning.Pre(kind: .bump, intensity: 0.45, sharpness: 0.15, gapMs: 20)
    private static let click = KeyHapticTuning.Pre(kind: .click, intensity: 0.65, sharpness: 1, gapMs: 15)

    private var picks: [Question: Pick] = [:]
    /// 最後一題選到的聲音。存聲音不存 A、B：回去改前面的題目，A、B 對到的聲音會跟著變
    private var chosenSound: KeySoundStyle?
    /// 前四題兩邊都用這套聲音
    private let trialSound: KeySoundStyle

    init() {
        let saved = KeySoundStyle.saved
        trialSound = saved.pack == nil ? MechSwitch.standard.sound : saved
    }

    /// 下一題：照順序第一題還沒答的；都答完是 nil
    var nextQuestion: Question? {
        Question.allCases.first { picks[$0] == nil }
    }

    func isAnswered(_ question: Question) -> Bool {
        picks[question] != nil
    }

    mutating func answer(_ question: Question, _ pick: Pick) {
        if question == .sound {
            chosenSound = sound(for: pick, of: .sound)
        }
        picks[question] = pick
    }

    // MARK: - 每一題的兩邊

    /// 這一題選這一邊的震動：答過的照答的，這題換成這一邊，沒答的用都可以
    func tuning(for side: Pick, of question: Question) -> KeyHapticTuning {
        var trial = picks
        trial[question] = side
        return Self.build(trial)
    }

    /// 這一題選這一邊的按鍵聲（只有最後一題兩邊不一樣）
    func sound(for side: Pick, of question: Question) -> KeySoundStyle {
        guard question == .sound else { return trialSound }
        let ranked = MechSwitch.ranked(by: Self.build(picks), sound: nil)
        let index = side == .b ? 1 : 0
        return ranked.indices.contains(index) ? ranked[index].sound : trialSound
    }

    /// 這一題 A、B 兩邊的名字
    func label(for side: Pick, of question: Question) -> String {
        let isA = side != .b
        return switch question {
        case .weight: isA ? "輕一點" : "重一點"
        case .travel: isA ? "直接到底" : "先過一下"
        case .tone: isA ? "悶一點" : "脆一點"
        case .rebound: isA ? "放開不震" : "放開彈一下"
        case .sound: sound(for: side, of: .sound).shortTitle
        }
    }

    /// 這一題答了什麼（「到目前為止」「你選的」用）；還沒答是 nil
    func answerText(of question: Question) -> String? {
        guard let pick = picks[question] else { return nil }
        switch question {
        case .weight:
            return [Pick.a: "輕一點", .b: "重一點", .either: "中等"][pick]
        case .travel:
            guard pick == .b else { return "直接到底" }
            guard let tone = picks[.tone] else { return "先過一下" }
            return tone == .b ? "先喀一聲" : "先過凸點"
        case .tone:
            return [Pick.a: "悶一點", .b: "脆一點", .either: "中間"][pick]
        case .rebound:
            return [Pick.a: "不震", .b: "彈一下", .either: "輕輕一下"][pick]
        case .sound:
            return resultSound.shortTitle
        }
    }

    // MARK: - 配好的那一把

    var resultTuning: KeyHapticTuning {
        Self.build(picks)
    }

    var resultSound: KeySoundStyle {
        chosenSound ?? sound(for: .either, of: .sound)
    }

    /// 最接近哪一種現成的軸
    var nearest: MechSwitch {
        MechSwitch.nearest(to: resultTuning, sound: resultSound)
    }

    /// 照答案組出震動（數值的來由寫在這個型別最上面）
    private static func build(_ picks: [Question: Pick]) -> KeyHapticTuning {
        let tone = picks[.tone] ?? .either
        let rebound = picks[.rebound] ?? .either
        let tactile = picks[.travel] == .b
        let clicks = tone == .b
        let intensity: Double = switch picks[.weight] ?? .either {
        case .a: 0.8
        case .b: 1
        case .either: 0.9
        }
        let sharpness: Double = switch tone {
        case .a: 0.3
        case .b: 0.55
        case .either: 0.5
        }
        let releaseIntensity: Double = switch rebound {
        case .a: 0
        case .b: 0.35
        case .either: 0.25
        }
        var releasePre = KeyHapticTuning.Pre()
        if tactile, rebound != .a {
            let strong = rebound == .b
            releasePre = clicks
                ? .init(kind: .click, intensity: strong ? 0.45 : 0.3, sharpness: 1, gapMs: 12)
                : .init(kind: .bump, intensity: strong ? 0.3 : 0.2, sharpness: 0.15, gapMs: strong ? 18 : 15)
        }
        return MechSwitch.mechanical(
            pre: tactile ? (clicks ? click : bump) : KeyHapticTuning.Pre(),
            bottom: (intensity, sharpness),
            bottomTailMs: tone == .a ? 10 : 0,
            releasePre: releasePre,
            top: (releaseIntensity, tone == .a ? 0.35 : 0.6)
        )
    }
}

extension KeySoundStyle {
    /// 不帶「機械鍵盤・」的短名字（爽脆、低沉…），題目兩邊、我的軸卡片上用
    var shortTitle: String {
        title.replacingOccurrences(of: "機械鍵盤・", with: "")
    }
}
