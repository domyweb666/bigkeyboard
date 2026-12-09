import Foundation

/// 鍵帽立體感：鍵帽底下多一條側邊，按下時鍵帽往下走、側邊收起來。預設關（鍵盤是原本平的樣子），在 App 設定頁打開。
/// 存在 App Group，跟主題一樣鍵盤每次叫出來時讀；讀不到就是關
enum KeyDepthSetting {
    static let storageKey = "raisedKeys"

    static var isOn: Bool {
        SpaceKeySetting.defaults?.bool(forKey: storageKey) ?? false
    }
}
