import SceneKit
import UIKit

/// 主題頁大預覽的 3D 鍵盤（UIKit 這一層）：放 SceneKit 的畫面、接手勢、管什麼時候畫、什麼時候停。
///
/// 手勢有兩個，都是 UIKit 的（SwiftUI 的點擊加拖曳疊在一起，拖要走四十幾點才成立，這個專案踩過）：
/// - turnPan：拖就轉鍵盤（橫的轉方向、直的改傾斜）。外面上下捲的頁面要等它不成立才捲，
///   所以手指在鍵盤上拖不會捲頁；頁面放不下要捲時（字放大），從鍵盤外面拖
/// - keyTouch：手指一碰到就讓鍵帽沉下去，不等頁面捲動那 150 毫秒（原因寫在 ThemeKeyboard3DTouch）
///
/// 對讀螢幕軟體來說整把鍵盤是一個元素（「毛豆鍵盤預覽」），不會一顆一顆鍵唸
final class ThemeKeyboard3DView: UIView, UIGestureRecognizerDelegate {
    /// 鍵盤被手指轉離預設角度了：SwiftUI 那邊拿來顯示「重置視角」鈕
    var onTurned: (() -> Void)?
    /// 系統開了「減少動態效果」：不自己左右擺
    var reduceMotion = false {
        didSet {
            guard reduceMotion != oldValue, !turned else { return }
            rig.home(swing: !reduceMotion)
            wake()
        }
    }

    private let rig = ThemeKeyboard3DRig()
    private let sceneView = SCNView()
    private let turnPan = UIPanGestureRecognizer()
    private let keyTouch = ThemeKeyboard3DTouch()
    /// 哪根手指按著哪顆鍵
    private var held: [UITouch: Int] = [:]
    private var turned = false
    private var resetCount = 0
    /// 正在畫（看得到）。看不到的時候不重畫、不出聲
    private var running = false
    private var appActive = UIApplication.shared.applicationState == .active
    /// 外面那個上下捲的頁面：用來知道自己有沒有被捲出畫面、頁面是不是還在滑
    private weak var scroll: UIScrollView?
    private var scrollWatch: NSKeyValueObservation?

    override init(frame: CGRect) {
        super.init(frame: frame)
        sceneView.frame = bounds
        sceneView.autoresizingMask = [.flexibleWidth, .flexibleHeight]
        sceneView.scene = rig.scene
        sceneView.pointOfView = rig.cameraNode
        sceneView.delegate = rig
        sceneView.backgroundColor = .clear
        sceneView.antialiasingMode = .multisampling4X
        // 觸控都由這一層的手勢接，SceneKit 的畫面只負責畫
        sceneView.isUserInteractionEnabled = false
        addSubview(sceneView)
        rig.onStill = { [weak self] in
            self?.sceneView.isPlaying = false
        }
        setUpGestures()
        isAccessibilityElement = true
        accessibilityTraits = .image
        let center = NotificationCenter.default
        for name in [UIApplication.didBecomeActiveNotification, UIApplication.willResignActiveNotification] {
            center.addObserver(self, selector: #selector(appActiveChanged(_:)), name: name, object: nil)
        }
    }

    @available(*, unavailable)
    required init?(coder _: NSCoder) {
        fatalError("not used")
    }

    /// 換成這款主題、這個深淺色
    func show(theme: KeyboardTheme, dark: Bool) {
        rig.show(theme: theme, dark: dark)
        accessibilityLabel = "\(theme.name)鍵盤預覽"
        wake()
    }

    /// 「重置視角」鈕按了第幾次。數字變了就慢慢轉回預設角度，回去後繼續自己擺
    func reset(count: Int) {
        guard count != resetCount else { return }
        resetCount = count
        turned = false
        rig.home(swing: !reduceMotion)
        wake()
    }

    override func didMoveToWindow() {
        super.didMoveToWindow()
        scrollWatch = nil
        scroll = nil
        if let window {
            // 120Hz 的 iPhone 就畫 120 格（Info.plist 要有 CADisableMinimumFrameDurationOnPhone，不然系統只給 60）
            sceneView.preferredFramesPerSecond = window.screen.maximumFramesPerSecond
            var parent = superview
            while let view = parent, !(view is UIScrollView) {
                parent = view.superview
            }
            scroll = parent as? UIScrollView
            scrollWatch = scroll?.observe(\.contentOffset) { [weak self] _, _ in
                DispatchQueue.main.async {
                    self?.updateRunning()
                }
            }
        }
        updateRunning()
    }

    override func layoutSubviews() {
        super.layoutSubviews()
        updateRunning()
    }

    /// 外面捲動區（上下捲的頁面）的拖要等 turnPan 不成立才算：手指在鍵盤上拖，不管橫的直的都只轉鍵盤、頁面不跟著捲。
    /// 只是點一下（沒拖）turnPan 放開時就不成立，不會擋到別的
    func gestureRecognizer(
        _ gestureRecognizer: UIGestureRecognizer,
        shouldBeRequiredToFailBy otherGestureRecognizer: UIGestureRecognizer
    ) -> Bool {
        guard gestureRecognizer === turnPan,
              let outer = otherGestureRecognizer.view as? UIScrollView,
              otherGestureRecognizer === outer.panGestureRecognizer
        else { return false }
        return isDescendant(of: outer)
    }

    private func setUpGestures() {
        isMultipleTouchEnabled = true
        keyTouch.cancelsTouchesInView = false
        keyTouch.delaysTouchesEnded = false
        keyTouch.onDown = { [weak self] touch in
            self?.touchDown(touch)
        }
        keyTouch.onUp = { [weak self] touch in
            self?.touchUp(touch, lifted: true)
        }
        keyTouch.onCancel = { [weak self] touch in
            self?.touchUp(touch, lifted: false)
        }
        addGestureRecognizer(keyTouch)
        turnPan.addTarget(self, action: #selector(turn(_:)))
        turnPan.maximumNumberOfTouches = 1
        turnPan.delegate = self
        addGestureRecognizer(turnPan)
    }

    // MARK: - 什麼時候畫

    /// 看得到才畫：不在視窗裡（切到別的分頁）、App 不在前景、被捲出畫面，都停止重畫，聲音播放器也停。
    /// 這個專案踩過「藏著的畫面還掛著動畫，擋到別頁的轉場」，所以藏著就停
    private func updateRunning() {
        let visible = window != nil && appActive && isOnScreen
        guard visible != running else { return }
        running = visible
        if visible {
            KeySoundPreview.warmUp()
            wake()
        } else {
            sceneView.isPlaying = false
            dropPresses()
            KeySoundPreview.rest()
        }
    }

    private var isOnScreen: Bool {
        guard let scroll else { return true }
        return convert(bounds, to: scroll).intersects(scroll.bounds)
    }

    /// 有東西要動、或要重畫一次：叫 SceneKit 開始一格一格畫。
    /// 動完了 rig 會回報 onStill，那時就停；沒有擺動也沒有動畫時不會一直重畫
    private func wake() {
        guard running else { return }
        rig.wake()
        if !sceneView.isPlaying {
            sceneView.isPlaying = true
        }
    }

    @objc private func appActiveChanged(_ note: Notification) {
        appActive = note.name == UIApplication.didBecomeActiveNotification
        updateRunning()
    }

    // MARK: - 轉鍵盤

    @objc private func turn(_ pan: UIPanGestureRecognizer) {
        guard pan.state == .began || pan.state == .changed else { return }
        if pan.state == .began {
            // 開始轉了：剛剛碰到的那顆鍵不算按
            dropPresses()
            if !turned {
                turned = true
                onTurned?()
            }
        }
        let move = pan.translation(in: self)
        pan.setTranslation(.zero, in: self)
        rig.turn(dx: move.x, dy: move.y)
        wake()
    }

    // MARK: - 按鍵帽

    /// 手指碰到的當下：鍵帽開始沉，出聲、震動都照設定頁選的（跟鍵盤一樣是碰到就響，不是放開才響）
    private func touchDown(_ touch: UITouch) {
        updateRunning()
        // 頁面還在滑的時候碰一下是要它停下來，不是要按鍵
        guard running, scroll?.isDragging != true, scroll?.isDecelerating != true,
              let index = keyIndex(at: touch.location(in: sceneView))
        else { return }
        held[touch] = index
        rig.press(index)
        wake()
        let slot = ThemeKeyboard3DParts.slots[index]
        KeySoundPreview.keyDown(bigKey: slot.isBigKey)
        if KeyHapticSetting.isOn {
            // 跟鍵盤一樣照震動操控台調的震
            KeyHapticPlayer.app.play(.press(big: slot.isBigKey))
            // 先叫醒，下一下才不會慢半拍
            KeyHapticPlayer.app.warmUp()
        }
    }

    /// 手指離開（lifted）或滑走、被收走：鍵帽彈回。只有真的離開才播彈回聲（機械鍵盤那幾套才有）
    private func touchUp(_ touch: UITouch, lifted: Bool) {
        guard let index = held.removeValue(forKey: touch) else { return }
        // 另一根手指還按著同一顆就先不彈
        guard !held.values.contains(index) else { return }
        rig.letUp(index)
        wake()
        if lifted {
            KeySoundPreview.keyUp(bigKey: ThemeKeyboard3DParts.slots[index].isBigKey)
            if KeyHapticSetting.isOn {
                KeyHapticPlayer.app.play(.release)
            }
        }
    }

    /// 還按著的鍵全部彈回（開始轉鍵盤、畫面被藏起來）
    private func dropPresses() {
        for index in Set(held.values) {
            rig.letUp(index)
        }
        held = [:]
    }

    /// 手指底下是哪顆鍵。點在鍵與鍵的縫上算最近的那顆
    private func keyIndex(at point: CGPoint) -> Int? {
        let options: [SCNHitTestOption: Any] = [.categoryBitMask: ThemeKeyboard3DRig.touchable]
        guard let hit = sceneView.hitTest(point, options: options).first else { return nil }
        return rig.key(nearWorld: hit.worldCoordinates)
    }
}
