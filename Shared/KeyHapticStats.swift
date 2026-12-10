import Foundation

/// 按鍵震動到底怎麼震出去的（先量：細調在鍵盤裡會不會被系統停掉）。鍵盤每叫出一次記一筆，收起時存。
/// 只記次數，不記按了哪顆鍵。存在 App Group，跟叫出紀錄一起在 App 設定頁最下面長按版本號複製
struct KeyHapticStats: Codable {
    var at = Date()
    var engine = ""
    /// 細調震出去幾下
    var fine = 0
    /// 選系統輕點、震出去幾下
    var system = 0
    /// 選細調、引擎還沒好改用系統輕點的幾下
    var fallback = 0
    /// 引擎說在跑、播放器卻開不了幾次
    var playFailed = 0
    var startFailed = 0
    var reset = 0
    /// 被系統停掉的原因代碼（CHHapticEngine.StoppedReason）
    var stopped: [Int] = []
    var lastError = ""

    static let storageKey = "keyHapticStats"
    private static let keep = 20

    /// 存起來。沒震過的那次不存，免得把有用的擠掉
    func save() {
        guard fine + system + fallback > 0, let defaults = SpaceKeySetting.defaults else { return }
        guard let data = try? JSONEncoder().encode(Array((Self.saved + [self]).suffix(Self.keep))) else { return }
        defaults.set(data, forKey: Self.storageKey)
    }

    private static var saved: [KeyHapticStats] {
        guard let data = SpaceKeySetting.defaults?.data(forKey: storageKey) else { return [] }
        return (try? JSONDecoder().decode([KeyHapticStats].self, from: data)) ?? []
    }

    /// 給人看的：一次一行，新的在上。沒有紀錄就是空字串
    static var report: String {
        let lines = saved.reversed().map(\.line)
        return lines.isEmpty ? "" : "\n\n按鍵震動（叫出一次一行，新的在上）\n" + lines.joined(separator: "\n")
    }

    private var line: String {
        let time = at.formatted(.dateTime.month().day().hour().minute().second())
        let stops = stopped.isEmpty ? "無" : stopped.map(String.init).joined(separator: "、")
        return "\(time)｜\(engine)｜細調 \(fine)、系統 \(system)、退回 \(fallback)、播放失敗 \(playFailed)"
            + "｜開不起來 \(startFailed)\(lastError.isEmpty ? "" : "（\(lastError)）")｜重置 \(reset)｜被停 \(stops)"
    }
}
