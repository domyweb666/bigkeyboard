import Foundation

/// 鍵帽的樣子：立體（鍵帽底下多一條側邊，按下時鍵帽往下走、側邊收起來）、描邊（鍵帽外圈一條細線）。
/// 兩個可以一起開。預設都關（鍵盤是原本平的樣子），在 App 的觸覺實驗室調。
/// 2026-12-12 多米：鍵帽立體很醜，要想怎麼改、要不要描邊開放選擇，鍵盤弄成他可以自己調來測試：
/// 側邊多高、描邊多粗都放成滑桿。
/// 存在 App Group，跟主題一樣鍵盤每次叫出來時讀（App 改了也會通知開著的鍵盤）；讀不到就是平的
enum KeyDepthSetting {
    static let storageKey = "raisedKeys"
    static let edgeHeightKey = "keyEdgeHeight"
    static let outlineKey = "keyOutline"
    static let outlineWidthKey = "keyOutlineWidth"

    /// 側邊高度（點）。12-09 第一版是 4 點、顏色壓到 78%，多米說醜：預設改成 2.5 點，顏色只壓到 86%
    static let defaultEdgeHeight = 2.5
    static let edgeHeightRange: ClosedRange<Double> = 1 ... 6
    /// 描邊粗細（點）
    static let defaultOutlineWidth = 1.0
    static let outlineWidthRange: ClosedRange<Double> = 0.5 ... 2

    static var isOn: Bool {
        SpaceKeySetting.defaults?.bool(forKey: storageKey) ?? false
    }

    static var edgeHeight: Double {
        clamped(edgeHeightKey, defaultEdgeHeight, edgeHeightRange)
    }

    static var isOutlined: Bool {
        SpaceKeySetting.defaults?.bool(forKey: outlineKey) ?? false
    }

    static var outlineWidth: Double {
        clamped(outlineWidthKey, defaultOutlineWidth, outlineWidthRange)
    }

    /// 清除所有資料：四個都回預設
    static func clear() {
        for key in [storageKey, edgeHeightKey, outlineKey, outlineWidthKey] {
            SpaceKeySetting.defaults?.removeObject(forKey: key)
        }
    }

    private static func clamped(_ key: String, _ fallback: Double, _ range: ClosedRange<Double>) -> Double {
        guard let value = SpaceKeySetting.defaults?.object(forKey: key) as? Double else { return fallback }
        return min(max(value, range.lowerBound), range.upperBound)
    }
}
