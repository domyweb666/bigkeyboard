import Foundation

/// 某一刻的成就狀態：數到多少、拿到哪些、哪些還沒看過、完全取用和「要不要數」的狀態。
/// 畫面要排什麼（看得到哪幾張、總數、設定頁那一排）都從這裡算
struct AchievementSnapshot {
    var facts = AchievementFacts()
    /// 代號 → 拿到那天
    var unlocked: [String: Date] = [:]
    /// 拿到了還沒點開看過
    var fresh: Set<String> = []
    /// 鍵盤寫過字典（開了完全取用）
    var fullAccess = false
    /// 「要讓豆鍵幫你數嗎？」的回答；沒問過是 nil
    var counting: Bool?

    func date(_ achievement: Achievement) -> Date? {
        unlocked[achievement.id]
    }

    func isUnlocked(_ achievement: Achievement) -> Bool {
        unlocked[achievement.id] != nil
    }

    /// 進度環要畫的百分比：累積型、沒拿到、不是秘密才有。鍵盤類這一版是 0
    func ringPercent(_ achievement: Achievement) -> Int? {
        guard achievement.isCumulative, !achievement.secret, !isUnlocked(achievement) else { return nil }
        return achievement.percent(in: facts)
    }

    /// 現在看得到的（總數的分母）：沒開完全取用 12 張，開了、在數 29 張；已經拿到的一定看得到
    var visible: [Achievement] {
        Achievement.all.filter {
            AchievementRules.isVisible($0, unlocked: unlocked, fullAccess: fullAccess, counting: counting)
        }
    }

    /// 收起來的（最下面那張說明卡）
    var hidden: [Achievement] {
        Achievement.all.filter {
            !AchievementRules.isVisible($0, unlocked: unlocked, fullAccess: fullAccess, counting: counting)
        }
    }

    var unlockedCount: Int {
        visible.filter { isUnlocked($0) }.count
    }

    /// 鍵盤類那兩區整個看得到
    var keyboardShown: Bool {
        fullAccess && counting == true
    }

    /// 分類的順序：鍵盤類收起來時，App 數得到的兩區排前面
    var categories: [Achievement.Category] {
        keyboardShown ? [.typing, .moves, .tidy, .browse] : [.tidy, .browse, .typing, .moves]
    }

    /// 設定頁那一排：新拿到的、最近拿到的 3 張、快拿到的 3 張（照原型）
    var strip: [Achievement] {
        let shown = visible
        let newOnes = shown.filter { fresh.contains($0.id) }
        let recent = shown
            .filter { isUnlocked($0) && !fresh.contains($0.id) }
            .sorted { (date($0) ?? .distantPast) > (date($1) ?? .distantPast) }
            .prefix(3)
        let near = shown
            .filter { (ringPercent($0) ?? 0) > 0 }
            .sorted { (ringPercent($0) ?? 0) > (ringPercent($1) ?? 0) }
            .prefix(3)
        return newOnes + Array(recent) + Array(near)
    }
}
