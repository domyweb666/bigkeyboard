import Foundation

/// 成就的存檔和判斷時機。只存代號和日期，不存任何打過的字（成就設計.md 第 4、8 節）。
/// 存在 App 自己的 UserDefaults.standard；鍵盤不知道有成就這回事。
/// 什麼時候算：App 打開和回到前景、字典和剪貼簿改完（視窗關掉後）、App 自己記的動作做了的時候
@MainActor
enum Achievements {
    /// 拿到的、看過的有變：設定頁那一區、成就頁、分頁列的小紅點重讀 latest
    nonisolated static let didChange = Notification.Name("Achievements.didChange")
    /// 這次新拿到了：上面滑下一條。userInfo[newIDsKey] 是代號陣列
    nonisolated static let didUnlock = Notification.Name("Achievements.didUnlock")
    nonisolated static let newIDsKey = "ids"
    /// 成就頁最下面「數打字次數」開關，存 App Group（之後鍵盤要讀）；沒動過是沒有這個值，算開著
    nonisolated static let countingKey = "usageCounting"

    /// 代號 → 拿到那天
    private nonisolated static let unlockedKey = "achievements.unlocked"
    /// 拿到了還沒點開看過的代號（入口小紅點、卡片上的「新」）
    private nonisolated static let freshKey = "achievements.fresh"
    /// App 自己記的動作（AchievementProgress）
    private nonisolated static let progressKey = "achievements.app"
    /// 清除所有資料的那天：G04、G05 從這天起算
    private nonisolated static let sinceKey = "achievements.since"
    /// ReviewPrompt 從 1.0 就在記的第一次打開日期
    private nonisolated static let firstOpenKey = "review.firstOpen"

    /// 最後一次算出來的樣子，畫面都讀這一份
    private(set) static var latest = AchievementSnapshot()
    /// 清除所有資料就加一：清除前就在讀的那一次，讀到的是清除前的字典，算完不寫
    private static var clears = 0

    private nonisolated static var defaults: UserDefaults {
        .standard
    }

    // MARK: - 算一次

    /// 讀字典、剪貼簿和 App 自己的紀錄算一次；新拿到的記下今天，通知畫面。
    /// 讀檔排在 DictionarySync.fileQueue：字典頁還沒寫完的改動會先寫完
    static func check() {
        let progress = loadProgress()
        let start = startDate
        let counting = countingAnswer
        let started = clears
        Task {
            let found = await read(progress: progress, start: start)
            guard started == clears else { return }
            apply(found.facts, fullAccess: found.fullAccess, counting: counting)
        }
    }

    private nonisolated static func read(
        progress: AchievementProgress,
        start: Date
    ) async -> (facts: AchievementFacts, fullAccess: Bool) {
        await withCheckedContinuation { done in
            DictionarySync.fileQueue.async {
                let dictionary = UserDictionary.load()
                let facts = AchievementFacts(
                    dictionary: dictionary,
                    clipboard: ClipboardHistory.load(),
                    progress: progress,
                    start: start,
                    now: .now
                )
                // 跟字典頁同一個判斷：鍵盤寫過字典（開了完全取用）才算開著
                done.resume(returning: (facts, KeyboardSeen.date(in: dictionary) != nil))
            }
        }
    }

    private static func apply(_ facts: AchievementFacts, fullAccess: Bool, counting: Bool?) {
        let result = AchievementRules.unlocking(facts, unlocked: storedUnlocked, at: .now)
        var fresh = storedFresh
        if !result.newly.isEmpty {
            fresh.formUnion(result.newly.map(\.id))
            defaults.set(result.unlocked, forKey: unlockedKey)
            defaults.set(Array(fresh), forKey: freshKey)
        }
        latest = AchievementSnapshot(
            facts: facts,
            unlocked: result.unlocked,
            fresh: fresh,
            fullAccess: fullAccess,
            counting: counting
        )
        NotificationCenter.default.post(name: didChange, object: nil)
        guard !result.newly.isEmpty else { return }
        NotificationCenter.default.post(
            name: didUnlock,
            object: nil,
            userInfo: [newIDsKey: result.newly.map(\.id)]
        )
    }

    // MARK: - App 自己記的動作

    /// G01：主題頁點了這款的縮圖（大預覽換成它）
    static func recordTheme(_ theme: KeyboardTheme) {
        updateProgress { progress in
            if !progress.themes.contains(theme.rawValue) {
                progress.themes.append(theme.rawValue)
            }
        }
    }

    /// G02：設定頁選了按鍵聲、播給人聽了（「跟隨 iPhone 設定」和「關閉」不出聲，不算）
    static func recordSound(_ style: KeySoundStyle) {
        guard style != .system, style != .off else { return }
        updateProgress { progress in
            if !progress.sounds.contains(style.rawValue) {
                progress.sounds.append(style.rawValue)
            }
        }
    }

    /// Z06：分享面板真的來拿備份檔了
    static func recordExport() {
        updateProgress { $0.exported = true }
    }

    /// G03：使用說明捲到最下面
    static func recordGuideRead() {
        updateProgress { $0.guideRead = true }
    }

    /// G06：長按了設定頁最下面的版本號
    static func recordVersionPress() {
        updateProgress { $0.versionPressed = true }
    }

    /// 紀錄有變才存、才算（同一款主題點十次只算一次）
    private static func updateProgress(_ change: (inout AchievementProgress) -> Void) {
        var progress = loadProgress()
        let before = progress
        change(&progress)
        guard progress != before else { return }
        if let data = try? JSONEncoder().encode(progress) {
            defaults.set(data, forKey: progressKey)
        }
        check()
    }

    private static func loadProgress() -> AchievementProgress {
        guard let data = defaults.data(forKey: progressKey),
              let progress = try? JSONDecoder().decode(AchievementProgress.self, from: data)
        else { return AchievementProgress() }
        return progress
    }

    // MARK: - 看過、要不要數

    /// 詳情頁打開了：這張不再算「新」
    static func markSeen(_ id: String) {
        var fresh = storedFresh
        guard fresh.remove(id) != nil else { return }
        defaults.set(Array(fresh), forKey: freshKey)
        latest.fresh = fresh
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    /// 成就頁最下面的開關。這一版只存開關，鍵盤還不會數（片 3）
    static func setCounting(_ on: Bool) {
        SpaceKeySetting.defaults?.set(on, forKey: countingKey)
        latest.counting = on
        NotificationCenter.default.post(name: didChange, object: nil)
    }

    // MARK: - 清除、備份

    /// 清除所有資料：拿到的、看過的、App 自己記的動作、要不要數的回答都清掉；
    /// 「滿月」「週年」改從今天起算（不然一清完又馬上拿到）。不出任何提示
    static func clearAll() {
        clears += 1
        defaults.removeObject(forKey: unlockedKey)
        defaults.removeObject(forKey: freshKey)
        defaults.removeObject(forKey: progressKey)
        defaults.set(Date.now, forKey: sinceKey)
        SpaceKeySetting.defaults?.removeObject(forKey: countingKey)
        latest = AchievementSnapshot()
        NotificationCenter.default.post(name: didChange, object: nil)
        check()
    }

    /// 匯出備份要帶的拿到日期（分享面板在背景執行緒來拿）
    nonisolated static func unlockedForBackup() -> [String: Date] {
        storedUnlocked
    }

    /// 匯入備份：拿到日期併進來（兩邊都有的留比較早那天），不算「新」、不出提示
    static func restore(_ imported: [String: Date]) {
        let merged = AchievementRules.merged(storedUnlocked, with: imported)
        defaults.set(merged, forKey: unlockedKey)
        check()
    }

    // MARK: - 存檔

    private nonisolated static var storedUnlocked: [String: Date] {
        defaults.dictionary(forKey: unlockedKey) as? [String: Date] ?? [:]
    }

    private static var storedFresh: Set<String> {
        Set(defaults.stringArray(forKey: freshKey) ?? [])
    }

    /// 沒回答過就是開著（2026-12-12 多米：成就裡的「開始數」應該設成預設）；成就頁最下面的開關可以關
    private static var countingAnswer: Bool? {
        SpaceKeySetting.defaults?.object(forKey: countingKey) as? Bool ?? true
    }

    /// 第一次打開豆鍵那天；清除過資料就從清除那天
    private static var startDate: Date {
        let firstOpen = defaults.object(forKey: firstOpenKey) as? Date ?? .now
        let since = defaults.object(forKey: sinceKey) as? Date ?? .distantPast
        return max(firstOpen, since)
    }
}
