import Foundation

/// 鍵帽的樣子：立體（鍵帽底下多一條側邊，按下時鍵帽往下走、側邊收起來）、描邊（鍵帽外圈一條細線）。
/// 兩個可以一起開。預設都關（鍵盤是原本平的樣子），在 App 設定頁「鍵帽的樣子」開關。
/// 2026-12-12 多米：鍵帽立體很醜，要不要描邊開放選擇，先放滑桿讓他自己調來測試（1.3.2 (110)）。
/// 2026-12-13 多米：搬到設定頁、只留開關，不讓人調數值，數字我們定：
/// - 側邊 2 點：鍵帽約 42～46 點高，2 點是鍵高的 5% 左右，看得出浮起來又不像一塊磚；
///   12-09 第一版 4 點多米說醜，110 那版預設 2.5 點，再收半點讓按下去時鍵帽走的距離也短一點，快打不晃眼
/// - 描邊 1 點：3 倍螢幕是 3 個像素，深色模式、淺色主題都看得到；0.5 點在淺色主題幾乎看不到，2 點像卡通框
/// 存在 App Group，跟主題一樣鍵盤每次叫出來時讀（App 改了也會通知開著的鍵盤）；讀不到就是平的
enum KeyDepthSetting {
    static let storageKey = "raisedKeys"
    static let outlineKey = "keyOutline"
    /// 1.3.2 (110) 滑桿存的兩個值。不再讀，清除所有資料時順手刪掉
    private static let retiredKeys = ["keyEdgeHeight", "keyOutlineWidth"]

    /// 側邊高度（點）
    static let edgeHeight = 2.0
    /// 描邊粗細（點）
    static let outlineWidth = 1.0

    static var isOn: Bool {
        SpaceKeySetting.defaults?.bool(forKey: storageKey) ?? false
    }

    static var isOutlined: Bool {
        SpaceKeySetting.defaults?.bool(forKey: outlineKey) ?? false
    }

    /// 清除所有資料：兩個開關回到關
    static func clear() {
        for key in [storageKey, outlineKey] + retiredKeys {
            SpaceKeySetting.defaults?.removeObject(forKey: key)
        }
    }
}
