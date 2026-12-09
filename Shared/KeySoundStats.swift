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
    }
}
