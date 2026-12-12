import Foundation

/// 按鍵震動開著沒有。2026-12-13 起不單獨放開關：設定頁選一種機械軸就開、選「關閉」就關（MechSwitch）。
/// 沒選過是開著（預設那一軸，黑軸）。12-13 以前預設關，沒動過開關的人更新後也變成黑軸。
/// 存在 App Group，鍵盤要開完全取用才讀得到
enum KeyHapticSetting {
    static let storageKey = "keyHaptics"

    static var isOn: Bool {
        SpaceKeySetting.defaults?.object(forKey: storageKey) as? Bool ?? true
    }
}
