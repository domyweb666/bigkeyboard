import CoreHaptics
import UIKit

/// 照 KeyHapticTuning 震。鍵盤、App（操控台的試打區、主題頁的 3D 鍵盤）共用。主執行緒用。
///
/// 細調走 Core Haptics：每一種震法先做成一個播放器，按下去直接播，不用每次重建。
/// 引擎只放震動、不碰聲音（playsHapticsOnly），跟按鍵聲的音訊各走各的。
/// Core Haptics 在鍵盤擴充裡會被系統默默停掉（別人的鍵盤回報過打一陣子就不震），所以：
/// - 被停掉、被重置都記下來，下一下按鍵時再開；開好之前那幾下改用系統輕點震，不會整段沒震動。
/// - 這次叫出鍵盤連續開不起來 3 次，就整段改用系統輕點。
/// - 手機不支援 Core Haptics 也是系統輕點。
/// 震了幾下、退回幾下、被停掉的原因，記在 KeyHapticStats（只記次數），跟叫出紀錄一起複製。
final class KeyHapticPlayer {
    /// 鍵盤上的哪一下
    enum Kind {
        /// 按下：大鍵是空白、刪除、換行、切換那些
        case press(big: Bool)
        /// 手指離開
        case release
        /// 按住刪除鍵連刪的每一下
        case repeatTick
    }

    /// 開不起來幾次就放棄細調（這次叫出鍵盤）
    private static let maxStartFailures = 3

    private(set) var tuning: KeyHapticTuning
    var stats = KeyHapticStats()
    /// 鍵盤用的那一個才記
    private let recordsStats: Bool
    private var engine: CHHapticEngine?
    private var running = false
    private var starting = false
    private var startFailures = 0
    private var players: [Slot: CHHapticPatternPlayer] = [:]
    private var generators: [KeyHapticTuning.Style: UIImpactFeedbackGenerator] = [:]
    /// App 那邊改了設定（收到跨行程通知）時叫，鍵盤設成重讀設定
    var onExternalChange: (() -> Void)?

    private enum Slot: Hashable {
        case letter
        case big
        case release
        case repeatTick
    }

    init(tuning: KeyHapticTuning, recordsStats: Bool) {
        self.tuning = tuning
        self.recordsStats = recordsStats
    }

    private static var supportsFine: Bool {
        CHHapticEngine.capabilitiesForHardware().supportsHaptics
    }

    /// 換一組參數（操控台每拉一下、鍵盤每次叫出來都會叫）。要震之前記得 warmUp
    func apply(_ new: KeyHapticTuning) {
        guard new != tuning else { return }
        tuning = new
        players = [:]
    }

    /// 鍵盤叫出來：這一次重新記
    func beginStats() {
        stats = KeyHapticStats()
        if tuning.engine == .system {
            stats.engine = "系統輕點・\(tuning.style.title)"
        } else {
            stats.engine = Self.supportsFine ? "細調" : "細調（手機不支援，用系統輕點）"
        }
    }

    /// 先叫醒：細調開引擎，系統輕點叫醒馬達。下一下才不會慢半拍
    func warmUp() {
        if usesFine {
            startEngineIfNeeded()
        }
        generator.prepare()
    }

    /// 鍵盤收起：引擎關掉不空轉，下次叫出來再開；紀錄歸零由呼叫的人存完再清
    func stop() {
        engine?.stop()
        engine = nil
        running = false
        starting = false
        players = [:]
        startFailures = 0
    }

    func play(_ kind: Kind) {
        let hit = tap(for: kind)
        // 放開的力道是 0、但回頂前那一下有開：細調還是要震（只震前面那一下）
        guard hit.intensity > 0 || (usesFine && pre(for: kind).isActive) else { return }
        if usesFine, let player = readyPlayer(for: slot(for: kind)) {
            do {
                try player.start(atTime: CHHapticTimeImmediate)
                count { $0.fine += 1 }
                return
            } catch {
                // 引擎說在跑、播放器卻開不了：多半是被停掉還沒收到通知。這一下用系統輕點，
                // 引擎下一下再開；這個播放器也不留，下一下重做（不然壞掉的會一直被拿出來用）
                running = false
                players[slot(for: kind)] = nil
                count { $0.playFailed += 1 }
            }
        }
        // 系統輕點一次只能震一下：只震觸底（回頂）那一下，前面那一下沒辦法
        guard hit.intensity > 0 else { return }
        if usesFine {
            count { $0.fallback += 1 }
        } else {
            count { $0.system += 1 }
        }
        generator.impactOccurred(intensity: CGFloat(hit.intensity))
        generator.prepare()
    }

    // MARK: - 跨行程通知

    /// 開始聽 App 那邊「震動設定改了」的通知。鍵盤用的那個是整個行程共用的，不用停聽
    func listenForChanges() {
        let observer = Unmanaged.passUnretained(self).toOpaque()
        CFNotificationCenterAddObserver(
            CFNotificationCenterGetDarwinNotifyCenter(),
            observer,
            { _, observer, _, _, _ in
                guard let observer else { return }
                let player = Unmanaged<KeyHapticPlayer>.fromOpaque(observer).takeUnretainedValue()
                DispatchQueue.main.async {
                    player.onExternalChange?()
                }
            },
            KeyHapticTuning.changedNotification as CFString,
            nil,
            .deliverImmediately
        )
    }

    // MARK: - 細調

    private var usesFine: Bool {
        tuning.engine == .fine && Self.supportsFine && startFailures < Self.maxStartFailures
    }

    private func tap(for kind: Kind) -> KeyHapticTuning.Tap {
        switch kind {
        case let .press(big): big ? tuning.big : tuning.letter
        case .release: tuning.release
        case .repeatTick: repeatTap
        }
    }

    /// 觸底前、回頂前那一下。連刪沒有（手指沒抬起來，不會再過一次凸點）
    private func pre(for kind: Kind) -> KeyHapticTuning.Pre {
        switch kind {
        case .press: tuning.pre
        case .release: tuning.releasePre
        case .repeatTick: KeyHapticTuning.Pre()
        }
    }

    /// 連刪的那一下：銳利度跟字鍵一樣、不帶尾巴
    private var repeatTap: KeyHapticTuning.Tap {
        KeyHapticTuning.Tap(intensity: tuning.repeatIntensity, sharpness: tuning.letter.sharpness, tailMs: 0)
    }

    private func slot(for kind: Kind) -> Slot {
        switch kind {
        case let .press(big): big ? .big : .letter
        case .release: .release
        case .repeatTick: .repeatTick
        }
    }

    /// 引擎在跑就拿（沒有就做）這一種的播放器；引擎沒在跑就去開，這一下回傳 nil
    private func readyPlayer(for slot: Slot) -> CHHapticPatternPlayer? {
        guard running, let engine else {
            startEngineIfNeeded()
            return nil
        }
        if let player = players[slot] {
            return player
        }
        let slotKind = kind(of: slot)
        guard let pattern = try? tap(for: slotKind).pattern(after: pre(for: slotKind)),
              let player = try? engine.makePlayer(with: pattern)
        else {
            return nil
        }
        players[slot] = player
        return player
    }

    private func kind(of slot: Slot) -> Kind {
        switch slot {
        case .letter: .press(big: false)
        case .big: .press(big: true)
        case .release: .release
        case .repeatTick: .repeatTick
        }
    }

    /// 開引擎（背景開，不卡主執行緒）。被系統停掉、重置之後也走這裡
    private func startEngineIfNeeded() {
        guard !running, !starting, usesFine else { return }
        if engine == nil {
            engine = makeEngine()
        }
        guard let engine else { return }
        starting = true
        engine.start { [weak self] error in
            DispatchQueue.main.async { [weak self] in
                guard let self, self.engine === engine else { return }
                starting = false
                if let error {
                    startFailures += 1
                    count {
                        $0.startFailed += 1
                        $0.lastError = (error as NSError).code.description
                    }
                } else {
                    running = true
                    startFailures = 0
                }
            }
        }
    }

    private func makeEngine() -> CHHapticEngine? {
        do {
            let engine = try CHHapticEngine()
            engine.playsHapticsOnly = true
            engine.isAutoShutdownEnabled = false
            engine.stoppedHandler = { [weak self, weak engine] reason in
                DispatchQueue.main.async { [weak self] in
                    // engine 也要還在：收起鍵盤 stop() 之後兩邊都是 nil，=== 會當成同一個
                    guard let self, let engine, self.engine === engine else { return }
                    running = false
                    count { $0.stopped.append(reason.rawValue) }
                }
            }
            engine.resetHandler = { [weak self, weak engine] in
                DispatchQueue.main.async { [weak self] in
                    // 收起鍵盤之後才排到的重置不理：不然會在背景再開一個引擎空轉
                    guard let self, let engine, self.engine === engine else { return }
                    // 重置後舊的播放器都不能用了，引擎要重開
                    running = false
                    players = [:]
                    count { $0.reset += 1 }
                    startEngineIfNeeded()
                }
            }
            return engine
        } catch {
            startFailures += 1
            count {
                $0.startFailed += 1
                $0.lastError = (error as NSError).code.description
            }
            return nil
        }
    }

    // MARK: - 系統輕點

    private var generator: UIImpactFeedbackGenerator {
        if let made = generators[tuning.style] {
            return made
        }
        let made = UIImpactFeedbackGenerator(style: tuning.style.feedbackStyle)
        generators[tuning.style] = made
        return made
    }

    private func count(_ change: (inout KeyHapticStats) -> Void) {
        guard recordsStats else { return }
        change(&stats)
    }
}

private extension KeyHapticTuning.Style {
    var feedbackStyle: UIImpactFeedbackGenerator.FeedbackStyle {
        switch self {
        case .light: .light
        case .medium: .medium
        case .heavy: .heavy
        case .soft: .soft
        case .rigid: .rigid
        }
    }
}

private extension KeyHapticTuning.Tap {
    /// 前面那一下（凸點或喀，沒有就跳過）＋一點（transient）＋可有可無的尾巴
    /// （continuous，力道從一半慢慢降到 0，銳利度再低一點）。
    /// 有前面那一下時，觸底（回頂）那一點和尾巴整段往後挪 gapMs。
    /// 這一下力道是 0（放開不震）就只有前面那一下
    func pattern(after pre: KeyHapticTuning.Pre) throws -> CHHapticPattern {
        var events: [CHHapticEvent] = []
        var curves: [CHHapticParameterCurve] = []
        var start: TimeInterval = 0
        if pre.isActive {
            start = pre.gapMs / 1000
            events.append(pre.event(hitAt: start))
            if let curve = pre.curve(hitAt: start) {
                curves.append(curve)
            }
        }
        guard intensity > 0 else {
            return try CHHapticPattern(events: events, parameterCurves: curves)
        }
        let strength = Float(intensity)
        let edge = Float(sharpness)
        events.append(CHHapticEvent(
            eventType: .hapticTransient,
            parameters: [
                CHHapticEventParameter(parameterID: .hapticIntensity, value: strength),
                CHHapticEventParameter(parameterID: .hapticSharpness, value: edge),
            ],
            relativeTime: start
        ))
        if tailMs > 0 {
            let duration = tailMs / 1000
            events.append(CHHapticEvent(
                eventType: .hapticContinuous,
                parameters: [
                    CHHapticEventParameter(parameterID: .hapticIntensity, value: strength * 0.5),
                    CHHapticEventParameter(parameterID: .hapticSharpness, value: edge * 0.5),
                ],
                relativeTime: start,
                duration: duration
            ))
            curves.append(CHHapticParameterCurve(
                parameterID: .hapticIntensityControl,
                controlPoints: [
                    CHHapticParameterCurve.ControlPoint(relativeTime: 0, value: 1),
                    CHHapticParameterCurve.ControlPoint(relativeTime: duration, value: 0),
                ],
                relativeTime: start
            ))
        }
        return try CHHapticPattern(events: events, parameterCurves: curves)
    }
}

private extension KeyHapticTuning.Pre {
    /// 凸點那一小段最長多久、第幾秒升到最大
    static let bumpLength: TimeInterval = 0.012
    static let bumpPeak: TimeInterval = 0.004

    /// 凸點要做成一小段（先升再降）；喀、或間隔短到放不下凸點，就是很短的一點
    func isHump(hitAt hit: TimeInterval) -> Bool {
        kind == .bump && hit > Self.bumpPeak
    }

    /// hit：觸底（回頂）那一下從第幾秒開始
    func event(hitAt hit: TimeInterval) -> CHHapticEvent {
        let parameters = [
            CHHapticEventParameter(parameterID: .hapticIntensity, value: Float(intensity)),
            CHHapticEventParameter(parameterID: .hapticSharpness, value: Float(sharpness)),
        ]
        guard isHump(hitAt: hit) else {
            return CHHapticEvent(eventType: .hapticTransient, parameters: parameters, relativeTime: 0)
        }
        return CHHapticEvent(
            eventType: .hapticContinuous,
            parameters: parameters,
            relativeTime: 0,
            duration: min(Self.bumpLength, hit)
        )
    }

    /// 凸點的形狀：力道 0 → 4 毫秒到最大 → 12 毫秒回到 0，像一個鈍鈍的小山。
    /// 這條曲線管的是整個 pattern 同一時間的所有震動，不是只管凸點：
    /// 所以最後一定要在觸底那一下開始時回到 1，不然觸底那一下會被壓成 0 震不出來
    func curve(hitAt hit: TimeInterval) -> CHHapticParameterCurve? {
        guard isHump(hitAt: hit) else { return nil }
        let length = min(Self.bumpLength, hit)
        var points = [
            CHHapticParameterCurve.ControlPoint(relativeTime: 0, value: 0),
            CHHapticParameterCurve.ControlPoint(relativeTime: Self.bumpPeak, value: 1),
        ]
        // 間隔比凸點長：凸點先降回 0，空檔裡再升回 1（這段沒有東西在震）
        if length < hit {
            points.append(CHHapticParameterCurve.ControlPoint(relativeTime: length, value: 0))
        }
        points.append(CHHapticParameterCurve.ControlPoint(relativeTime: hit, value: 1))
        return CHHapticParameterCurve(parameterID: .hapticIntensityControl, controlPoints: points, relativeTime: 0)
    }
}
