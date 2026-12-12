import AVFoundation
import Foundation

/// 按鍵聲到底有沒有播出來（2026-12-09 多米真機錄影：叫出紀錄說聲音包 9～15 毫秒就能播，打字卻整段沒聲音，
/// 原因看不出來，先量）。鍵盤每叫出一次記一筆，收起時存：
/// 交給播放器幾聲、按下聲播不出來幾下（分原因）、播放器卡住幾次、收到幾次音訊被打斷／音訊設定改變、
/// 自己重建播放器幾次，以及開音訊那時的音訊狀態。只記次數，不記按了哪顆鍵。
/// 存在 App Group（要開完全取用才寫得進去），跟叫出紀錄一起在 App 設定頁最下面長按版本號複製。主執行緒用
struct KeySoundStats: Codable {
    enum Failure {
        /// 播放器還沒準備好（鍵盤改播系統按鍵聲）
        case notReady
        /// 準備好了，但播放器沒在跑
        case notRunning
        /// 這一套沒有這一聲
        case noSound
    }

    var at = Date()
    var pack = ""
    /// 交給播放器幾聲（按下、彈回都算）
    var scheduled = 0
    /// 按下時發現播放器說在跑、輸出端的時間卻停著沒走（卡住了）的次數。有這個就是「以為在播、其實沒出聲」
    var stalled = 0
    /// 按下聲播不出來的次數
    var notReady = 0
    var notRunning = 0
    var noSound = 0
    var interruptBegan = 0
    var interruptEnded = 0
    var configChanged = 0
    /// 偵測到不對、整個播放器拆掉重建幾次（每次叫出的那一次不算）
    var rebuilt = 0
    /// 開音訊那時：別的 App 在出聲、系統建議次要聲音靜音、輸出到哪、取樣率
    var otherAudio = false
    var silenceHint = false
    var route = ""
    var sampleRate = 0.0
    /// 2026-12-13 多米：開著按鍵聲，還是一開始很大聲、後面很小聲（12-12 拿掉退回系統聲後第二次沒修好）。
    /// 播放器裡沒有越播越小的地方，懷疑在系統那一層，先量：這次叫出的按鍵震動開著沒有、
    /// 前 pressLimit 下按下聲各在準備好後多久播、播放器給的音量、那時手機的媒體音量；
    /// 還有幾下因為疊在一起被壓小（ducked）
    var haptics = false
    var presses: [Press] = []
    var ducked = 0

    /// 一下按下聲
    struct Press: Codable {
        /// 準備好之後幾毫秒
        var ms: Int
        /// 播放器給這一聲的音量（dB，含設定頁的按鍵聲音量）
        var db: Double
        /// 手機的媒體音量（0～100）
        var media: Int
    }

    static let pressLimit = 30

    static let storageKey = "keySoundStats"
    private static let keep = 20

    init(pack: String) {
        self.pack = pack
    }

    mutating func note(_ failure: Failure) {
        switch failure {
        case .notReady: notReady += 1
        case .notRunning: notRunning += 1
        case .noSound: noSound += 1
        }
    }

    /// 記一下按下聲（只記前 pressLimit 下）
    mutating func note(ms: Double, volume: Float, media: Float) {
        guard presses.count < Self.pressLimit else { return }
        let db = volume > 0 ? 20 * log10(Double(volume)) : -99
        presses.append(Press(ms: Int(ms.rounded()), db: (db * 10).rounded() / 10, media: Int((media * 100).rounded())))
    }

    /// 收到音訊被打斷、音訊設定改變的通知
    mutating func note(_ notification: Notification) {
        if notification.name == .AVAudioEngineConfigurationChange {
            configChanged += 1
            return
        }
        let kind = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        if kind == AVAudioSession.InterruptionType.began.rawValue {
            interruptBegan += 1
        } else {
            interruptEnded += 1
        }
    }

    /// 開音訊那一刻的狀態（背景執行緒叫也可以：只讀系統的值）
    static func snapshot() -> (otherAudio: Bool, silenceHint: Bool, route: String, sampleRate: Double) {
        let session = AVAudioSession.sharedInstance()
        let route = session.currentRoute.outputs.map(\.portType.rawValue).joined(separator: "+")
        return (session.isOtherAudioPlaying, session.secondaryAudioShouldBeSilencedHint, route, session.sampleRate)
    }

    mutating func apply(_ state: (otherAudio: Bool, silenceHint: Bool, route: String, sampleRate: Double)) {
        otherAudio = state.otherAudio
        silenceHint = state.silenceHint
        route = state.route
        sampleRate = state.sampleRate
    }

    /// 存起來。沒打字（一聲都沒播、也沒播失敗）的那次不存，免得把有用的擠掉
    func save() {
        guard scheduled + notReady + notRunning + noSound > 0, let defaults = SpaceKeySetting.defaults else { return }
        guard let data = try? JSONEncoder().encode(Array((Self.saved + [self]).suffix(Self.keep))) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    private static var saved: [KeySoundStats] {
        guard let data = SpaceKeySetting.defaults?.data(forKey: storageKey) else { return [] }
        return (try? JSONDecoder().decode([KeySoundStats].self, from: data)) ?? []
    }

    /// 給人看的：一次一行，新的在上。沒有紀錄就是空字串
    static var report: String {
        let lines = saved.reversed().map(\.line)
        return lines.isEmpty ? "" : "\n\n按鍵聲（叫出一次一行，新的在上）\n" + lines.joined(separator: "\n")
    }

    private var line: String {
        let time = at.formatted(.dateTime.month().day().hour().minute().second())
        return "\(time)｜\(pack)｜排進 \(scheduled)"
            + "｜按下沒播：沒準備好 \(notReady)、沒在跑 \(notRunning)、沒這聲 \(noSound)、卡住 \(stalled)"
            + "｜打斷 開始 \(interruptBegan)、結束 \(interruptEnded)｜音訊設定變 \(configChanged)｜重建 \(rebuilt)"
            + "｜別的聲音 \(otherAudio ? "有" : "無")、建議靜音 \(silenceHint ? "是" : "否")"
            + "｜輸出 \(route.isEmpty ? "?" : route) \(Int(sampleRate)) Hz"
            + "｜震動 \(haptics ? "開" : "關")｜壓小 \(ducked)"
            + (presses.isEmpty ? "" : "｜前 \(presses.count) 下（毫秒/dB/媒體音量）："
                + presses.map { "\($0.ms)/\($0.db)/\($0.media)" }.joined(separator: " "))
    }
}

extension KeySoundStats {
    /// 從存的 JSON 讀：沒有的欄位用預設值。2026-12-13 加了 haptics、presses、ducked，
    /// 之前存的沒有這三個；自動產生的讀法缺一個就整組讀不出來，舊紀錄會全部不見、下次存時被蓋掉
    init(from decoder: Decoder) throws {
        self.init(pack: "")
        let container = try decoder.container(keyedBy: CodingKeys.self)
        at = try container.decodeIfPresent(Date.self, forKey: .at) ?? at
        pack = try container.decodeIfPresent(String.self, forKey: .pack) ?? pack
        scheduled = try container.decodeIfPresent(Int.self, forKey: .scheduled) ?? scheduled
        stalled = try container.decodeIfPresent(Int.self, forKey: .stalled) ?? stalled
        notReady = try container.decodeIfPresent(Int.self, forKey: .notReady) ?? notReady
        notRunning = try container.decodeIfPresent(Int.self, forKey: .notRunning) ?? notRunning
        noSound = try container.decodeIfPresent(Int.self, forKey: .noSound) ?? noSound
        interruptBegan = try container.decodeIfPresent(Int.self, forKey: .interruptBegan) ?? interruptBegan
        interruptEnded = try container.decodeIfPresent(Int.self, forKey: .interruptEnded) ?? interruptEnded
        configChanged = try container.decodeIfPresent(Int.self, forKey: .configChanged) ?? configChanged
        rebuilt = try container.decodeIfPresent(Int.self, forKey: .rebuilt) ?? rebuilt
        otherAudio = try container.decodeIfPresent(Bool.self, forKey: .otherAudio) ?? otherAudio
        silenceHint = try container.decodeIfPresent(Bool.self, forKey: .silenceHint) ?? silenceHint
        route = try container.decodeIfPresent(String.self, forKey: .route) ?? route
        sampleRate = try container.decodeIfPresent(Double.self, forKey: .sampleRate) ?? sampleRate
        haptics = try container.decodeIfPresent(Bool.self, forKey: .haptics) ?? haptics
        presses = try container.decodeIfPresent([Press].self, forKey: .presses) ?? presses
        ducked = try container.decodeIfPresent(Int.self, forKey: .ducked) ?? ducked
    }
}
