import SceneKit

/// 一顆鍵被按的狀態
struct Keyboard3DPress {
    /// 手指還按著
    var held = true
    /// 沉下去幾成：0 沒按、1 到底
    var depth: Float = 0
    /// 到過底了。點得很快也要先沉到底再彈回，不然看不出有按到
    var bottomed = false
}

/// 3D 鍵盤會動的數字。手勢在主執行緒改目標，SceneKit 在它的繪圖執行緒每一格讀，所以都在 rig.lock 裡碰
struct Keyboard3DMotion {
    /// 現在的角度（弧度）：左右轉、前後傾
    var yaw: Float = 0
    var tilt = ThemeKeyboard3DRig.defaultTilt
    /// 要去的角度
    var yawGoal: Float = 0
    var tiltGoal = ThemeKeyboard3DRig.defaultTilt
    /// 沒人轉過：自己慢慢左右擺
    var swinging = true
    /// 擺了多久（秒）。只在擺的時候往前走，停下來再開始不會跳一下
    var swingClock: TimeInterval = 0
    /// 正在沉或彈的鍵（鍵的編號 → 狀態）
    var presses: [Int: Keyboard3DPress] = [:]
    /// 上一格的時間
    var lastTime: TimeInterval = 0
    /// 連續幾格沒有東西在動
    var stillFrames = 0
}

/// 算好的一格：兩個角度、這一格有動到的鍵帽各沉到幾成、是不是剛好停下來
private struct Keyboard3DFrame {
    let yaw: Float
    let tilt: Float
    let depths: [(index: Int, depth: Float)]
    let justStill: Bool
}

/// 會動的部分：沒人碰時左右擺、手指拖著轉、鍵帽下沉彈回。
/// 每一格由 SceneKit 叫 renderer(_:updateAtTime:)，一格只算一次、剛好趕在畫之前；
/// 沒有東西在動時回報 onStill，視圖就停止重畫（省電，也不會留一個常駐的動畫掛在畫面上）
extension ThemeKeyboard3DRig: SCNSceneRendererDelegate {
    /// 上下拖能傾斜到哪（弧度；原型的上下限）
    private static let tiltRange: ClosedRange<Float> = -1.5 ... 0.3
    /// 手指拖 1pt 轉多少弧度（原型的數字）
    private static let radiansPerPoint: Float = 0.008
    /// 自己擺的幅度（弧度）和快慢（原型是 sin(秒 × 0.6) × 0.28，一個來回約 10 秒）
    private static let swingAngle: Float = 0.28
    private static let swingSpeed = 0.6
    /// 往要去的角度靠的快慢：60Hz 的一格留下 88% 的差距（原型每格補 12%）。照經過的時間算，120Hz 也一樣快
    private static let easeKeep = 0.88
    /// 離要去的角度不到這麼多（弧度）就當作到了
    private static let closeEnough: Float = 0.0005
    /// 鍵帽沉到底、彈回來各花幾秒，沉多深
    private static let sinkSeconds = 0.05
    private static let riseSeconds = 0.16
    private static let keyTravel: Float = 0.22
    /// 兩格隔超過這麼久（秒）就是中間停過，那一格只當成走了 nominalStep，不然一醒來會跳一大步
    private static let longestStep = 0.1
    private static let nominalStep = 1.0 / 120
    /// 連續幾格沒東西在動才算停下來
    private static let stillLimit = 3

    // MARK: - 手勢那邊（主執行緒）叫的

    /// 手指碰到這顆鍵：開始往下沉。還在彈回的半路上又按，就從現在的深度接著沉
    func press(_ index: Int) {
        lock.lock()
        defer { lock.unlock() }
        motion.presses[index] = Keyboard3DPress(depth: motion.presses[index]?.depth ?? 0)
    }

    /// 手指離開這顆鍵：沉到底之後彈回來
    func release(_ index: Int) {
        lock.lock()
        defer { lock.unlock() }
        motion.presses[index]?.held = false
    }

    /// 手指拖著轉：左右拖轉左右、上下拖改傾斜。直接跟著手指走，不做緩衝（緩衝會覺得鍵盤慢半拍）；
    /// 鬆手後就停在那個角度，不再自己擺
    func turn(dx: CGFloat, dy: CGFloat) {
        lock.lock()
        defer { lock.unlock() }
        motion.swinging = false
        motion.yaw += Float(dx) * Self.radiansPerPoint
        let tilt = motion.tilt + Float(dy) * Self.radiansPerPoint
        motion.tilt = min(max(tilt, Self.tiltRange.lowerBound), Self.tiltRange.upperBound)
        motion.yawGoal = motion.yaw
        motion.tiltGoal = motion.tilt
    }

    /// 慢慢轉回預設角度。swing：回去之後要不要繼續自己擺（開了「減少動態效果」就不擺）
    func home(swing: Bool) {
        lock.lock()
        defer { lock.unlock() }
        // 轉了好幾圈的話走近的那一邊回去，不要倒著轉好幾圈
        motion.yaw = atan2(sin(motion.yaw), cos(motion.yaw))
        motion.yawGoal = 0
        motion.tiltGoal = Self.defaultTilt
        motion.swinging = swing
    }

    /// 有東西要動、或要重畫了：停下來的計數歸零
    func wake() {
        lock.lock()
        defer { lock.unlock() }
        motion.stillFrames = 0
    }

    // MARK: - SceneKit 每一格叫的（在它的繪圖執行緒）

    func renderer(_: SCNSceneRenderer, updateAtTime time: TimeInterval) {
        let frame = nextFrame(at: time)
        yawNode.eulerAngles.y = frame.yaw
        tiltNode.eulerAngles.x = frame.tilt
        for (index, depth) in frame.depths {
            // 用 sin 讓它一碰就動得快、快到底時慢下來；彈回時反過來，先慢後快（原型的曲線）
            keyNodes[index].position.z = Self.keyRestZ - Self.keyTravel * sin(depth * .pi / 2)
        }
        if frame.justStill {
            DispatchQueue.main.async { [weak self] in
                self?.reportStill()
            }
        }
    }

    private func nextFrame(at time: TimeInterval) -> Keyboard3DFrame {
        lock.lock()
        defer { lock.unlock() }
        let gap = time - motion.lastTime
        let step = gap > Self.longestStep ? Self.nominalStep : max(gap, 0)
        motion.lastTime = time
        let turning = advancePose(by: step)
        let depths = advancePresses(by: step)
        motion.stillFrames = turning || !depths.isEmpty ? 0 : motion.stillFrames + 1
        return Keyboard3DFrame(
            yaw: motion.yaw,
            tilt: motion.tilt,
            depths: depths,
            justStill: motion.stillFrames == Self.stillLimit
        )
    }

    /// 角度往要去的地方靠一步（要先鎖）。回傳角度還在變嗎
    private func advancePose(by step: TimeInterval) -> Bool {
        if motion.swinging {
            motion.swingClock += step
            motion.yawGoal = Self.swingAngle * Float(sin(motion.swingClock * Self.swingSpeed))
        }
        let ease = Float(1 - pow(Self.easeKeep, step * 60))
        motion.yaw += (motion.yawGoal - motion.yaw) * ease
        motion.tilt += (motion.tiltGoal - motion.tilt) * ease
        guard !motion.swinging else { return true }
        let off = max(abs(motion.yawGoal - motion.yaw), abs(motion.tiltGoal - motion.tilt))
        guard off < Self.closeEnough else { return true }
        let arrived = motion.yaw != motion.yawGoal || motion.tilt != motion.tiltGoal
        motion.yaw = motion.yawGoal
        motion.tilt = motion.tiltGoal
        // 剛到的這一格還要畫一次，下一格起才算停
        return arrived
    }

    /// 每顆在動的鍵沉下去或彈回一步（要先鎖）。回傳這一格深度有變的鍵
    private func advancePresses(by step: TimeInterval) -> [(index: Int, depth: Float)] {
        var depths: [(index: Int, depth: Float)] = []
        for (index, before) in motion.presses {
            var press = before
            if press.held || !press.bottomed {
                press.depth = min(1, press.depth + Float(step / Self.sinkSeconds))
                press.bottomed = press.depth >= 1
            } else {
                press.depth = max(0, press.depth - Float(step / Self.riseSeconds))
            }
            if press.depth != before.depth {
                depths.append((index, press.depth))
            }
            // 彈回到頂就不用再記；按著不放的留著，等手指離開
            motion.presses[index] = press.held || press.depth > 0 ? press : nil
        }
        return depths
    }

    private func reportStill() {
        lock.lock()
        let still = motion.stillFrames >= Self.stillLimit
        lock.unlock()
        if still {
            onStill?()
        }
    }
}
