import UIKit.UIGestureRecognizerSubclass

/// 手指一碰到就回報的手勢辨識器，給 3D 鍵盤預覽的鍵帽用。
///
/// 為什麼要自己寫：預覽放在上下捲的頁面裡。UIScrollView 會先把觸控扣住約 150 毫秒（看是不是要捲）
/// 才交給裡面的畫面，點擊手勢更是手指離開才算；等到那時鍵帽才沉，按起來是鈍的。
/// 手勢辨識器收觸控不經過那段等待，所以 touchesBegan 一到就回報 onDown，鍵帽當下開始沉。
///
/// 它只是旁聽，不擋別的手勢、也不被別的手勢擋（canPrevent、canBePrevented 都回 false）：
/// 頁面照常捲，鍵盤照常轉。手指移動超過 slop——頁面開始捲、鍵盤開始轉也是這個距離——
/// 就回報 onCancel，鍵帽彈回去。可以好幾根手指各按各的
final class ThemeKeyboard3DTouch: UIGestureRecognizer {
    /// 手指碰到的當下
    var onDown: ((UITouch) -> Void)?
    /// 手指沒怎麼動就離開：按完了
    var onUp: ((UITouch) -> Void)?
    /// 手指滑走了、或被系統收走：不算按
    var onCancel: ((UITouch) -> Void)?

    /// 移動超過這麼多 pt 就不算按（系統判斷「開始拖」也是 10pt）
    private static let slop: CGFloat = 10
    /// 還算在按的手指，和它一開始碰的位置
    private var starts: [UITouch: CGPoint] = [:]
    /// 還在螢幕上的手指（包含已經滑走、不算按的）
    private var fingers: Set<UITouch> = []

    override func touchesBegan(_ touches: Set<UITouch>, with event: UIEvent) {
        for touch in touches {
            fingers.insert(touch)
            starts[touch] = touch.location(in: view)
            onDown?(touch)
        }
        if state == .possible {
            state = .began
        }
    }

    override func touchesMoved(_ touches: Set<UITouch>, with event: UIEvent) {
        for touch in touches {
            guard let start = starts[touch] else { continue }
            let spot = touch.location(in: view)
            guard hypot(spot.x - start.x, spot.y - start.y) > Self.slop else { continue }
            starts[touch] = nil
            onCancel?(touch)
        }
    }

    override func touchesEnded(_ touches: Set<UITouch>, with event: UIEvent) {
        for touch in touches {
            fingers.remove(touch)
            if starts.removeValue(forKey: touch) != nil {
                onUp?(touch)
            }
        }
        if fingers.isEmpty {
            state = .ended
        }
    }

    override func touchesCancelled(_ touches: Set<UITouch>, with event: UIEvent) {
        for touch in touches {
            fingers.remove(touch)
            if starts.removeValue(forKey: touch) != nil {
                onCancel?(touch)
            }
        }
        if fingers.isEmpty {
            state = .cancelled
        }
    }

    override func reset() {
        // 被系統中途收掉時還按著的，都當成沒按完
        for touch in starts.keys {
            onCancel?(touch)
        }
        starts = [:]
        fingers = []
    }

    override func canPrevent(_ preventedGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }

    override func canBePrevented(by preventingGestureRecognizer: UIGestureRecognizer) -> Bool {
        false
    }
}
