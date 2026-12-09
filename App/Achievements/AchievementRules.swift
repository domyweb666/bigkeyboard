import Foundation

/// 判斷拿到了沒要用的數字。全部是 App 自己讀得到的；鍵盤類（打字、招式）這一版沒有
struct AchievementFacts: Equatable {
    /// 字典裡自己加的詞（source == .manual）：Z01、Z02
    var manualWords = 0
    /// 剪貼簿裡在 App 新增或改過的筆數（manual == true）：Z03
    var manualNotes = 0
    /// 剪貼簿的標籤數：Z04
    var clipboardTags = 0
    /// 剪貼簿固定的筆數：Z05
    var pinnedNotes = 0
    /// 匯出過字典備份：Z06
    var exported = false
    /// 點開看過幾款主題：G01
    var themesSeen = 0
    /// 試聽過幾種按鍵聲：G02
    var soundsHeard = 0
    /// 使用說明看到最下面：G03
    var guideRead = false
    /// 長按過版本號：G06
    var versionPressed = false
    /// 第一次打開豆鍵到今天幾天（清除所有資料後從清除那天起算）：G04、G05
    var daysSinceStart = 0
}

extension AchievementFacts {
    init(
        dictionary: UserDictionary.File,
        clipboard: ClipboardHistory.File,
        progress: AchievementProgress,
        start: Date,
        now: Date
    ) {
        manualWords = dictionary.words.filter { $0.source == .manual }.count
        manualNotes = clipboard.entries.filter(\.manual).count
        clipboardTags = clipboard.tags.count
        pinnedNotes = clipboard.entries.filter(\.pinned).count
        exported = progress.exported
        themesSeen = Set(progress.themes).count
        soundsHeard = Set(progress.sounds).count
        guideRead = progress.guideRead
        versionPressed = progress.versionPressed
        daysSinceStart = AchievementRules.days(from: start, to: now)
    }
}

/// App 自己記的動作（存在 achievements.app）：看過哪幾款主題、聽過哪幾種按鍵聲、
/// 匯出過、看完說明、長按過版本號。只記代號和有沒有做過，不記時間
struct AchievementProgress: Codable, Equatable {
    var themes: [String] = []
    var sounds: [String] = []
    var exported = false
    var guideRead = false
    var versionPressed = false
}

extension AchievementProgress {
    /// 欄位缺了就用預設值，之後加欄位時舊的紀錄也讀得懂
    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        themes = try c.decodeIfPresent([String].self, forKey: .themes) ?? []
        sounds = try c.decodeIfPresent([String].self, forKey: .sounds) ?? []
        exported = try c.decodeIfPresent(Bool.self, forKey: .exported) ?? false
        guideRead = try c.decodeIfPresent(Bool.self, forKey: .guideRead) ?? false
        versionPressed = try c.decodeIfPresent(Bool.self, forKey: .versionPressed) ?? false
    }
}

extension Achievement {
    /// 現在數到多少。鍵盤類這一版一律 0
    func value(in facts: AchievementFacts) -> Int {
        switch id {
        case "Z01", "Z02": facts.manualWords
        case "Z03": facts.manualNotes
        case "Z04": facts.clipboardTags
        case "Z05": facts.pinnedNotes
        case "Z06": facts.exported ? 1 : 0
        case "G01": facts.themesSeen
        case "G02": facts.soundsHeard
        case "G03": facts.guideRead ? 1 : 0
        case "G04", "G05": facts.daysSinceStart
        case "G06": facts.versionPressed ? 1 : 0
        default: 0
        }
    }

    /// 數字到門檻了。鍵盤類這一版永遠沒到
    func isReached(in facts: AchievementFacts) -> Bool {
        !needsKeyboard && value(in: facts) >= goal
    }

    /// 進度環上的百分比：0 就寫 0；有數到的夾在 1～99（到了就是拿到，不畫環）
    func percent(in facts: AchievementFacts) -> Int {
        let count = value(in: facts)
        guard count > 0 else { return 0 }
        let rounded = Int((Double(count) / Double(goal) * 100).rounded())
        return min(99, max(1, rounded))
    }
}

/// 拿到、收起來、合併的規則。都是純函式，不碰存檔和畫面
enum AchievementRules {
    /// 這次新拿到的：還沒拿過、數字到了門檻
    static func newlyReached(_ facts: AchievementFacts, unlocked: [String: Date]) -> [Achievement] {
        Achievement.all.filter { unlocked[$0.id] == nil && $0.isReached(in: facts) }
    }

    /// 把新拿到的記上日期。拿到的不收回：數字掉回門檻以下（刪了詞、刪了標籤）也不拿掉
    static func unlocking(
        _ facts: AchievementFacts,
        unlocked: [String: Date],
        at date: Date
    ) -> (unlocked: [String: Date], newly: [Achievement]) {
        let newly = newlyReached(facts, unlocked: unlocked)
        var result = unlocked
        for achievement in newly {
            result[achievement.id] = date
        }
        return (result, newly)
    }

    /// 匯入備份：兩邊都拿過的留比較早那天；不認得的代號不收；手機裡已經拿到的不會被拿掉
    static func merged(_ local: [String: Date], with imported: [String: Date]) -> [String: Date] {
        let known = imported.filter { Achievement.named($0.key) != nil }
        return local.merging(known) { min($0, $1) }
    }

    /// 看得到的貼紙：App 數得到的 12 張一定看得到；鍵盤類要完全取用開著、按過「開始數」，或是已經拿到
    static func isVisible(
        _ achievement: Achievement,
        unlocked: [String: Date],
        fullAccess: Bool,
        counting: Bool?
    ) -> Bool {
        !achievement.needsKeyboard || unlocked[achievement.id] != nil || (fullAccess && counting == true)
    }

    /// 隔了幾個日曆天（12/9 到 1/8 是 30 天）
    static func days(from start: Date, to end: Date, calendar: Calendar = .current) -> Int {
        let first = calendar.startOfDay(for: start)
        let last = calendar.startOfDay(for: end)
        return max(0, calendar.dateComponents([.day], from: first, to: last).day ?? 0)
    }
}
