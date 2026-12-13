import AVFoundation
import Foundation

/// 按鍵聲音包：一套是幾個到二十個單鍵錄音。
/// 機械鍵盤那幾套每個錄音切成「按下去」和「彈回來」兩聲，
/// 手指碰到鍵播按下那聲、手指離開播彈回那聲，兩聲隔多久跟著手指走（整個錄音一次播完的話，
/// 彈回聲永遠隔一樣久，聽起來像罐頭）。每一聲都從那一類隨機挑一個，不連續播同一個（不然像機關槍）。
///
/// 檔名（都在鍵盤擴充的 Resources/KeySounds，
/// 用 docs/make_mechvibes_keysounds.py、make_ai_keysounds.py 產生；App 試聽時從擴充借）：
/// keysound-<套>-<編號>.wav 一般鍵按下、keysound-<套>-up-<編號>.wav 一般鍵彈回；
/// 中間多一個 fn 的是空白、刪除、換行這些大鍵用的
/// （Mechvibes 那幾套是包裡另外錄的大鍵聲，AI 生成的是降音做的）。
/// 有的套沒有彈回聲、或沒有大鍵聲：大鍵沒有就用一般鍵的，彈回沒有就不出聲。
///
/// 用 AVAudioEngine 播，不用系統音效（2026-11-22 多米：敲快時有些鍵沒聲音、聲音聽起來怪）。
/// 系統音效每一聲都交給系統排隊，快打時會被吃掉，每一聲晚多少也不一定；按下、彈回兩聲一起排，掉得更多。
/// 這裡先把音檔全讀進記憶體，幾個播放器輪流播：上一聲還沒收尾，下一聲照樣疊上去，每一聲走同一條路、晚一樣多。
/// 讀音檔、開音訊都在背景做（2026-11-25 手感審查：在主執行緒做的話，叫出鍵盤要多等一百多毫秒）。
/// 還沒好的時候 play 回傳 false，呼叫的人改播系統按鍵聲；音檔讀一次就留著，同一套不重讀。
/// 音訊類別用 ambient：跟別的 App 正在放的音樂混著放、不打斷；手機切靜音就不響。
/// 音量跟著手機的媒體音量（以前用系統音效時跟著鈴聲音量），再乘上設定頁的「按鍵聲音量」（gain）。
///
/// 2026-12-09 多米錄影對照另一個鍵盤：豆鍵每一聲峰值 -1.4 dBFS、有削頂，比另一個鍵盤大 50 dB 以上
/// （.vibe/手感對照-2026-12-09/豆鍵對嗒奇-影片分析.md；那段是已經拿掉的「復古」）。改了四件事：
/// 1. 總音量預設 -12 dB（KeySoundVolume），設定頁可以拉。
/// 2. 疊在一起不超過滿刻度：每一聲開播前，先算其他還在響的那幾聲現在最大可能多大聲，
///    這一聲只拿剩下的空間（allowedVolume(for:wanted:replacing:at:)）。
/// 3. 機械鍵盤八套讀檔時把 40 毫秒後的低頻尾巴淡掉，80 毫秒截掉（trim）。
/// 4. 彈回聲再小 4 dB（releaseGain）。
final class KeySoundPlayer {
    /// 讀進來的一聲
    private struct Sound {
        let buffer: AVAudioPCMBuffer
        /// 第 k 格是「從第 k 個 tailBlock 開始到結尾」最大的峰值：算這一聲播到一半時最多還會多大聲用的
        let tail: [Float]
    }

    /// 一個播放器正在響的那一聲
    private struct Sounding {
        let start: CFTimeInterval
        let volume: Float
        let tail: [Float]

        /// 現在起這一聲最多還會多大聲（已經乘上音量）
        func peak(at now: CFTimeInterval) -> Float {
            // 開播的時間點只抓得到排進去的那一刻，真的被混音要再晚一點：少算經過的時間，寧可估大聲
            let elapsed = now - start - KeySoundPlayer.renderSlack
            let block = elapsed > 0 ? Int(elapsed / KeySoundPlayer.tailBlock) : 0
            return block < tail.count ? volume * tail[block] : 0
        }
    }

    /// 已經開好、可以播的東西
    private struct Playable {
        let voices: [AVAudioPlayerNode]
        let sounds: [Pool: [Sound]]
    }

    /// 一下按鍵的兩聲
    enum Stroke {
        /// 手指碰到鍵
        case down
        /// 手指離開鍵
        case up
    }

    private enum Pool {
        case key
        case keyUp
        case bigKey
        case bigKeyUp
    }

    /// 同時最多幾聲疊在一起。一聲最長約 0.4 秒，一秒打 10 下（按下、彈回各一聲）也只疊 8 聲
    private static let voiceCount = 8
    /// 每一聲隨機小聲 0～1.5 dB：對齊成一模一樣大聲反而假，留一點點差
    private static let volumeJitter: ClosedRange<Float> = 0.84 ... 1
    /// 量多大聲時只看開頭這麼長（秒）：按鍵聲的份量都在撞擊後這一小段，尾巴長短不該算進去
    private static let loudnessWindow = 0.03
    /// 小聲的放大時，峰值最多到多少（-0.4 dBFS）。
    /// 2026-12-09 檢討過、不改：削頂是總音量沒壓、疊加沒擋，跟這裡無關。現在一聲的峰值再大，
    /// 也會先乘上 gain（預設 -12 dB），疊加時 allowedVolume(for:wanted:replacing:at:) 也是拿對齊後的真實峰值算。
    /// 改成 -3 dBFS（音檔原本的峰值、不准放大）的話，同一套裡大小聲的差會從 2 dB 內變成最多 4.5 dB，
    /// 又回到忽大忽小
    private static let peakLimit: Float = 0.95
    /// 彈回聲再小 4 dB（音檔裡已經比按下聲小 6 dB）：多米嫌糊，按下那一聲才是主角
    private static let releaseGain: Float = 0.631
    /// 幾聲疊在一起時，加起來的峰值最多到這裡（-1 dBFS）。不抓滿刻度：
    /// 音檔是 44.1 kHz，手機喇叭多半是 48 kHz，混音器換取樣率時尖峰會比取樣點高一點點
    private static let ceiling: Float = 0.89
    /// 算「還剩多大聲」時一格多長（秒）
    private static let tailBlock = 0.005
    /// 排進去到真的被混音，最多晚這麼久（秒）。比 ioBufferSeconds 大很多：系統不一定照給
    private static let renderSlack = 0.02
    /// 切尾巴：開頭這麼長照原樣（秒），之後淡出，到 trimEnd 整個沒聲音、截掉
    private static let trimHold = 0.04
    private static let trimEnd = 0.08
    /// 聲音從送出到喇叭的緩衝（秒）：越短越跟手。系統不一定照給，給多少用多少
    private static let ioBufferSeconds = 0.005
    /// 開好播放器後每個聲道先播多長的靜音（秒），見 start
    private static let primeSeconds = 0.01
    /// 兩次按下隔多久以上（秒），輸出端的時間一格都沒走才算卡住。
    /// 播放器在跑時每 5～20 毫秒就走一段
    private static let stallGap = 0.25

    /// 設定頁的「按鍵聲音量」，乘在每一聲上（主執行緒用）。叫出鍵盤、試聽前由呼叫的人設好。
    /// 鍵盤開著時在 App 拉了滑桿：已經開好的聲道也先換成新的音量（理由見 start）
    var gain = KeySoundVolume.defaultGain {
        didSet {
            playable?.voices.forEach { $0.volume = gain }
        }
    }

    // 主執行緒用的。playable 有東西時背景一定沒在動播放器，主執行緒才可以碰它
    private var playable: Playable?
    private var preparing = false
    /// load 之後、stop 之前：收起來的鍵盤不自己把播放器開回來
    private var active = false
    /// 第幾次準備：背景做完時已經換了一套、或鍵盤收起了，那次的結果就不要
    private var turn = 0
    private var wantedPack: String?
    private var wantedBundle = Bundle.main
    private var nextVoice = 0
    private var lastIndex: [Pool: Int] = [:]
    /// 每個播放器上一次播的那一聲（跟 voices 同一個順序）
    private var sounding = [Sounding?](repeating: nil, count: KeySoundPlayer.voiceCount)
    private var observers: [NSObjectProtocol] = []
    /// 鍵盤用的才記按鍵聲紀錄（KeySoundStats），App 試聽不記
    private let recordsStats: Bool
    /// 這次叫出的按鍵聲紀錄，收起時存
    private var stats: KeySoundStats?
    /// 音訊被打斷、或發現播放器卡住：下一次開播放器時整個拆掉重建
    private var needsRebuild = false
    /// 上一次按下時輸出端走到第幾格、那是什麼時候（看播放器有沒有卡住用）
    private var lastRender: (sample: AVAudioFramePosition, at: CFTimeInterval)?
    /// 這一次播放器準備好的時間（量前幾下在準備好後多久播用）
    private var readyAt: CFTimeInterval?

    // 背景（queue）用的
    private let queue = DispatchQueue(label: "org.domyweb.bigkeyboard.keysound", qos: .userInitiated)
    private lazy var engine = AVAudioEngine()
    private var voices: [AVAudioPlayerNode] = []
    /// 播放器接到混音器用的格式：第一個讀到的音檔的格式（產生音檔的程式都輸出 44.1 kHz 單聲道）
    private var format: AVAudioFormat?
    private var sounds: [Pool: [Sound]] = [:]
    private var loadedPack: String?

    /// recordsStats：鍵盤傳 true，每次叫出記一筆按鍵聲紀錄
    init(recordsStats: Bool = false) {
        self.recordsStats = recordsStats
        // 插拔耳機、講完電話：系統會把播放器停掉，先在背景開回來，不等下一顆鍵
        let center = NotificationCenter.default
        for name in [Notification.Name.AVAudioEngineConfigurationChange, AVAudioSession.interruptionNotification] {
            observers.append(center.addObserver(forName: name, object: nil, queue: nil) { [weak self] note in
                // 通知可能是播放器自己的執行緒發的、正鎖著播放器：不等主執行緒，排進去就好，免得互等
                DispatchQueue.main.async { self?.audioChanged(note) }
            })
        }
    }

    deinit {
        observers.forEach(NotificationCenter.default.removeObserver)
    }

    /// bundle 裡這一套的音檔（照檔名排）
    static func files(for pack: String, in bundle: Bundle) -> [URL] {
        (bundle.urls(forResourcesWithExtension: "wav", subdirectory: nil) ?? [])
            .filter { $0.lastPathComponent.hasPrefix("keysound-\(pack)-") }
            .sorted { $0.lastPathComponent < $1.lastPathComponent }
    }

    /// 這一套的音檔有沒有包進來（沒有的話選單不列）
    static func isInstalled(_ pack: String, in bundle: Bundle) -> Bool {
        !files(for: pack, in: bundle).isEmpty
    }

    /// 換一套（nil = 不用聲音包），並在背景把播放器開起來待命。已經是這一套就不重讀音檔。
    /// 好了（或開不起來）在主執行緒叫 done
    func load(pack: String?, from bundle: Bundle, then done: (() -> Void)? = nil) {
        if recordsStats {
            stats?.save()
            stats = pack.map { KeySoundStats(pack: $0) }
        }
        let same = pack == wantedPack
        wantedPack = pack
        wantedBundle = bundle
        active = true
        // 本來就沒用聲音包、或同一套正開著（而且沒被打斷過）：不用動
        if same, !needsRebuild, pack == nil || (playable != nil && engine.isRunning) {
            done?()
            return
        }
        prepare(then: done)
    }

    /// 這次叫出時按鍵震動開著沒有，記進按鍵聲紀錄（load 之後叫）
    func noteHaptics(_ on: Bool) {
        stats?.haptics = on
    }

    /// 鍵盤收起時停掉，不在背景空轉。下次叫出來 load 會再開
    func stop() {
        stats?.save()
        stats = nil
        active = false
        guard wantedPack != nil else { return }
        turn += 1
        playable = nil
        preparing = false
        // 整個拆掉，下次叫出換一個新的播放器
        // （2026-12-09 真機：停了再開同一個，說在跑卻沒聲音）
        queue.async { self.teardown() }
    }

    /// 播一下。回傳 false 表示還沒準備好、這一套沒有這一聲可播、或播放器開不起來（呼叫的人自己決定要不要改播別的）
    @discardableResult
    func play(_ stroke: Stroke, bigKey: Bool) -> Bool {
        guard let playable, engine.isRunning, !needsRebuild, stroke == .up || !renderStalled() else {
            if stroke == .down {
                stats?.note(playable == nil ? .notReady : .notRunning)
            }
            // 被系統停掉、被打斷、卡住、還沒開回來：在背景重開，這一下不等
            if active, !preparing {
                prepare()
            }
            return false
        }
        let (voices, sounds) = (playable.voices, playable.sounds)
        let regular: Pool = stroke == .down ? .key : .keyUp
        let big: Pool = stroke == .down ? .bigKey : .bigKeyUp
        // 這一套沒有大鍵的音檔就用一般鍵的
        let pool = bigKey && sounds[big]?.isEmpty == false ? big : regular
        guard let list = sounds[pool], !list.isEmpty else {
            if stroke == .down {
                stats?.note(.noSound)
            }
            return false
        }
        var index = Int.random(in: 0 ..< list.count)
        if list.count > 1, index == lastIndex[pool] {
            index = (index + 1) % list.count
        }
        lastIndex[pool] = index
        let voice = voices[nextVoice]
        let wanted = Float.random(in: Self.volumeJitter) * gain * (stroke == .up ? Self.releaseGain : 1)
        let now = CACurrentMediaTime()
        voice.volume = allowedVolume(for: list[index], wanted: wanted, replacing: nextVoice, at: now)
        if stroke == .down, stats != nil {
            if voice.volume < wanted {
                stats?.ducked += 1
            }
            if let readyAt, (stats?.presses.count ?? 0) < KeySoundStats.pressLimit {
                let media = AVAudioSession.sharedInstance().outputVolume
                stats?.note(ms: (now - readyAt) * 1000, volume: voice.volume, media: media)
            }
        }
        sounding[nextVoice] = Sounding(start: now, volume: voice.volume, tail: list[index].tail)
        nextVoice = (nextVoice + 1) % voices.count
        // 輪到的播放器如果還在響好幾下之前的那一聲，直接蓋掉，新的這一聲不排隊
        voice.scheduleBuffer(list[index].buffer, at: nil, options: .interrupts)
        if !voice.isPlaying {
            voice.play()
        }
        stats?.scheduled += 1
        return true
    }

    /// 音訊被打斷（開始、結束都算）、音訊設定改變。
    /// 2026-12-09 多米真機：播放器說準備好了，打字卻整段沒聲音。
    /// 懷疑是被打斷後播放器還以為自己在跑；以前打斷開始不理，
    /// 結束或設定改變時也只在播放器停了才重開。現在被打斷就整個拆掉重建；
    /// 設定改變照舊只在停了才重開（開播放器自己也會引發這個通知，
    /// 每次都重建會一直轉）
    private func audioChanged(_ note: Notification) {
        stats?.note(note)
        let kind = note.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt
        let began = kind == AVAudioSession.InterruptionType.began.rawValue
        if note.name == .AVAudioEngineConfigurationChange {
            guard playable != nil, !engine.isRunning else { return }
        } else {
            needsRebuild = true
        }
        // 打斷剛開始時開也開不起來：等結束、或下一次按鍵再開
        if active, !preparing, !began {
            prepare()
        }
    }

    /// 播放器說在跑，輸出端的時間卻停著沒走：以為在播、其實沒出聲。
    /// 每按一下看一次，跟上一次比：隔了 stallGap 以上卻一格都沒走，就算卡住，標記要重建
    private func renderStalled() -> Bool {
        let now = CACurrentMediaTime()
        let time = engine.outputNode.lastRenderTime
        let sample = time.map { $0.isSampleTimeValid ? $0.sampleTime : -1 } ?? -1
        defer { lastRender = (sample, now) }
        // 上一次要讀得到時間才算：讀不到（nil）時不判斷，免得把正常的播放器一直拆掉
        guard let last = lastRender, last.sample >= 0, sample == last.sample, now - last.at > Self.stallGap else {
            return false
        }
        stats?.stalled += 1
        needsRebuild = true
        return true
    }

    /// 這一聲能給多大聲：想要 wanted，但跟其他還在響的加起來，峰值不能超過 ceiling。
    /// 用加法估（假設每一聲的尖峰剛好疊在同一點、同一個方向），實際只會更小；
    /// 排進去到真的開始播不超過 renderSlack 的話，就一定不會削頂。
    /// 不壓已經在響的那幾聲（中途改音量會有爆音），只讓新的這一聲讓；
    /// 音量 -12 dB 時一聲峰值 0.18～0.24，要四、五聲的尖峰同時都還在才會讓。
    /// 電腦模擬每秒 10～20 下：-12 dB 一聲都沒讓，滑桿拉到最大 -6 dB 時兩萬聲讓了 51 聲
    /// 沒用系統的限幅器（AVAudioUnitEffect 的 PeakLimiter）：本機編不了、量不到它會不會讓聲音晚幾毫秒，
    /// 鍵盤擴充記憶體又緊；這裡只是加減乘除，不多一個音訊單元
    private func allowedVolume(for sound: Sound, wanted: Float, replacing index: Int, at now: CFTimeInterval) -> Float {
        var others: Float = 0
        for (other, playing) in sounding.enumerated() where other != index {
            others += playing?.peak(at: now) ?? 0
        }
        guard let loudest = sound.tail.first, loudest > 0 else { return wanted }
        return min(wanted, max(0, Self.ceiling - others) / loudest)
    }

    /// 背景讀音檔、開播放器，好了才交給主執行緒用
    private func prepare(then done: (() -> Void)? = nil) {
        turn += 1
        playable = nil
        preparing = true
        lastRender = nil
        let rebuild = needsRebuild
        needsRebuild = false
        if rebuild {
            stats?.rebuilt += 1
        }
        sounding = [Sounding?](repeating: nil, count: Self.voiceCount)
        let (turn, pack, bundle, gain) = (turn, wantedPack, wantedBundle, gain)
        queue.async {
            if rebuild {
                self.teardown()
            }
            let began = CACurrentMediaTime()
            if pack != self.loadedPack {
                self.unload()
                self.loadedPack = pack
                if let pack {
                    self.read(pack, from: bundle)
                }
            }
            let read = CACurrentMediaTime()
            let ready = self.start(gain: gain) ? Playable(voices: self.voices, sounds: self.sounds) : nil
            let started = CACurrentMediaTime()
            let state = KeySoundStats.snapshot()
            DispatchQueue.main.async {
                if turn == self.turn {
                    self.playable = ready
                    self.readyAt = ready == nil ? nil : CACurrentMediaTime()
                    self.preparing = false
                    self.stats?.apply(state)
                    if ready != nil {
                        OpenTiming.soundReady(read: read - began, start: started - read)
                    }
                }
                done?()
            }
        }
    }

    private func read(_ pack: String, from bundle: Bundle) {
        var pools: [Pool: [AVAudioPCMBuffer]] = [:]
        let shortensTail = KeySoundStyle(rawValue: pack)?.shortensTail ?? false
        for url in Self.files(for: pack, in: bundle) {
            guard let buffer = Self.readBuffer(url) else { continue }
            if format == nil {
                format = buffer.format
            }
            // 一組播放器只接一種格式，跟第一個不一樣的不播
            guard buffer.format == format else { continue }
            if shortensTail {
                Self.trim(buffer)
            }
            pools[Self.pool(for: url.lastPathComponent), default: []].append(buffer)
        }
        for (pool, list) in pools {
            Self.level(list)
            sounds[pool] = list.map { Sound(buffer: $0, tail: Self.tailPeaks($0)) }
        }
    }

    private static func readBuffer(_ url: URL) -> AVAudioPCMBuffer? {
        guard let file = try? AVAudioFile(forReading: url),
              let buffer = AVAudioPCMBuffer(
                  pcmFormat: file.processingFormat,
                  frameCapacity: AVAudioFrameCount(file.length)
              )
        else { return nil }
        do {
            try file.read(into: buffer)
        } catch {
            return nil
        }
        return buffer
    }

    /// 切尾巴：開頭 trimHold 照原樣，接著照 cos² 淡出，到 trimEnd 剛好沒聲音，後面截掉。
    /// 2026-12-09 量新九套：撞擊和觸底都在開頭 20 毫秒內（之後的小撞擊比主峰小 12 dB 以上），
    /// 30 毫秒後剩下的八成以上是 300 Hz 以下的嗡聲；輕脆、喀啦、低沉、喀噠最長拖到 0.4 秒，快打時跟下一聲糊在一起。
    /// 留 40 毫秒不碰撞擊本身：輕脆少掉約兩成能量、喀啦約一成八，其他幾套在 3% 以內，啵啵本來就只有 30 毫秒
    private static func trim(_ buffer: AVAudioPCMBuffer) {
        let rate = buffer.format.sampleRate
        let hold = Int(rate * trimHold)
        let end = Int(rate * trimEnd)
        let count = Int(buffer.frameLength)
        guard count > hold else { return }
        let last = min(count, end)
        for channel in 0 ..< Int(buffer.format.channelCount) {
            guard let samples = buffer.floatChannelData?[channel] else { continue }
            for i in hold ..< last {
                let fade = cos(Float(i - hold) / Float(end - hold) * .pi / 2)
                samples[i] *= fade * fade
            }
        }
        buffer.frameLength = AVAudioFrameCount(last)
    }

    /// 同一類對齊成一樣大聲：音檔是照峰值對齊的，聽起來大小聲最多差到 9 dB，隨機挑到就忽大忽小。
    /// 以開頭 30 毫秒的音量為準，大家往中間那一聲靠（直接乘進音檔，播放器的音量最大只到 1）；
    /// 小聲的要放大時，峰值不超過 peakLimit。不同類之間（按下比彈回大聲）照原本的差不動
    private static func level(_ list: [AVAudioPCMBuffer]) {
        let measured = list.map(loudness)
        let sorted = measured.map(\.rms).sorted()
        guard !sorted.isEmpty else { return }
        let target = sorted[sorted.count / 2]
        for (buffer, m) in zip(list, measured) where m.rms > 0 && m.peak > 0 {
            let gain = min(target / m.rms, peakLimit / m.peak)
            for channel in 0 ..< Int(buffer.format.channelCount) {
                guard let samples = buffer.floatChannelData?[channel] else { continue }
                for i in 0 ..< Int(buffer.frameLength) {
                    samples[i] *= gain
                }
            }
        }
    }

    /// 開頭那一小段的音量（均方根）與整個音檔的峰值，只看第一個聲道
    private static func loudness(_ buffer: AVAudioPCMBuffer) -> (rms: Float, peak: Float) {
        guard let samples = buffer.floatChannelData?[0] else { return (0, 0) }
        let count = Int(buffer.frameLength)
        let window = min(count, Int(buffer.format.sampleRate * loudnessWindow))
        var sum: Float = 0
        var peak: Float = 0
        for i in 0 ..< count {
            let v = abs(samples[i])
            peak = max(peak, v)
            if i < window {
                sum += v * v
            }
        }
        return (window > 0 ? (sum / Float(window)).squareRoot() : 0, peak)
    }

    /// 每 tailBlock 一格，這一格開始到結尾最大的峰值（第 0 格就是整聲的峰值），只看第一個聲道
    private static func tailPeaks(_ buffer: AVAudioPCMBuffer) -> [Float] {
        guard let samples = buffer.floatChannelData?[0] else { return [] }
        let count = Int(buffer.frameLength)
        let block = max(1, Int(buffer.format.sampleRate * tailBlock))
        var peaks: [Float] = stride(from: 0, to: count, by: block).map { from in
            (from ..< min(count, from + block)).reduce(Float(0)) { max($0, abs(samples[$1])) }
        }
        // 從後面往前，每一格取「自己和後面」最大的
        for k in peaks.indices.dropLast().reversed() {
            peaks[k] = max(peaks[k], peaks[k + 1])
        }
        return peaks
    }

    /// 有音檔才開，回傳開著沒有。播放器第一次開時建好、接上混音器，之後重開只要再按播放。
    ///
    /// 2026-12-13 多米 1.3.2 (114) 真機：每次叫出鍵盤，前 4 下特別大聲，後面正常；
    /// 叫出紀錄裡這 4 下播放器給的音量跟後面一樣（-32 dB 上下），媒體音量也沒變。
    /// 前 4 下剛好是 8 個聲道各用第一次（一下用兩個：按下、彈回），12-09 起每次叫出又都換新的聲道。
    /// 新聲道的音量預設是滿格（0 dB），每一聲播之前才壓下去，第一次播時那個壓音量沒來得及生效
    /// （或從滿格滑下來），撞擊那一下就是滿格，大 25～33 dB。所以這裡：
    /// 1. 建好就先把每個聲道的音量設成現在的 gain，之後每一聲只差隨機的 1.5 dB 內；
    /// 2. 開好之後每個聲道先播一小段靜音，把「第一次」用掉，不留給使用者的第一下
    private func start(gain: Float) -> Bool {
        guard let format, !sounds.isEmpty else { return false }
        guard !engine.isRunning else { return true }
        let session = AVAudioSession.sharedInstance()
        if voices.isEmpty {
            try? session.setCategory(.ambient)
            try? session.setPreferredIOBufferDuration(Self.ioBufferSeconds)
            for _ in 0 ..< Self.voiceCount {
                let voice = AVAudioPlayerNode()
                engine.attach(voice)
                engine.connect(voice, to: engine.mainMixerNode, format: format)
                voices.append(voice)
            }
        }
        for voice in voices {
            voice.volume = gain
        }
        do {
            try session.setActive(true)
            try engine.start()
        } catch {
            return false
        }
        let silence = Self.silence(format)
        for voice in voices {
            if let silence {
                voice.scheduleBuffer(silence, at: nil, options: .interrupts)
            }
            voice.play()
        }
        return true
    }

    /// 一小段靜音（primeSeconds），start 用來把每個聲道的第一次播放用掉
    private static func silence(_ format: AVAudioFormat) -> AVAudioPCMBuffer? {
        let frames = AVAudioFrameCount(format.sampleRate * primeSeconds)
        guard let buffer = AVAudioPCMBuffer(pcmFormat: format, frameCapacity: frames) else { return nil }
        buffer.frameLength = frames
        for channel in 0 ..< Int(format.channelCount) {
            guard let samples = buffer.floatChannelData?[channel] else { continue }
            for i in 0 ..< Int(frames) {
                samples[i] = 0
            }
        }
        return buffer
    }

    private static func pool(for fileName: String) -> Pool {
        let big = fileName.contains("-fn-")
        if fileName.contains("-up-") {
            return big ? .bigKeyUp : .keyUp
        }
        return big ? .bigKey : .key
    }

    /// 整個播放器拆掉：下次 start 換一個新的 AVAudioEngine、
    /// 重新接上播放器（音檔留著不重讀）
    private func teardown() {
        for voice in voices {
            voice.stop()
            engine.detach(voice)
        }
        engine.stop()
        engine = AVAudioEngine()
        voices = []
    }

    /// 換成別套或不用聲音包：先停掉，沒音檔就不讓播放器空轉
    private func unload() {
        for voice in voices {
            voice.stop()
        }
        engine.stop()
        sounds = [:]
        loadedPack = nil
    }
}
