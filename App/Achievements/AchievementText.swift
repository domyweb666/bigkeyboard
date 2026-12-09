import Foundation

/// 成就的所有字：29 張的名稱和條件（用代號取字，一字不改照成就設計.md 第 2 節），
/// 加上畫面上的其他字（.analytics/07-圖表與文案-暫定.md 的字串表）。
/// 2026-12-09 定案：「顆」改「張」、「鍵帽」改「貼紙」
enum AchievementText {
    static let title = "成就"
    static let seeAll = "所有成就"
    static let secretName = "？？？"
    static let secretCondition = "先不說。碰到了就知道。"
    static let newTag = "新"
    static let optional = "選用"
    static let goToSettings = "前往設定"
    static let notYet = "還沒拿到"
    static let close = "關閉"
    static let hintGot = "拖著轉轉看，光會跟著走"
    static let hintLocked = "還沒拿到，也可以拿起來轉"
    static let askTitle = "要讓豆鍵幫你數嗎？"
    static let askBody = "按了「開始數」，鍵盤會記下次數：打了幾個字、選了幾次字、哪些小功能用過幾次。"
        + "打了什麼字不記，數字留在這支手機上，不會傳出去。想停的時候，這一頁最下面可以關。"
    static let start = "開始數"
    static let notNow = "先不要"
    static let countingToggle = "數打字次數"
    static let countingNote = "數到的次數都存在這支手機上。豆鍵數的是次數，打了什麼字不記。"
    static let bannerOneHint = "點一下拿起來看"
    static let bannerManyHint = "點一下去看"
    /// 清除所有資料的確認框補的那一句
    static let resetNote = "成就拿到的貼紙也會一起清除。"

    /// 「3／12 張」
    static func score(_ got: Int, of total: Int) -> String {
        "\(got)／\(total) 張"
    }

    /// 總數下面（有收起來的才出現）
    static func hiddenNote(_ count: Int) -> String {
        "另外 \(count) 張在鍵盤裡，說明在最下面。"
    }

    static func gateTitle(_ count: Int) -> String {
        "還有 \(count) 張在鍵盤裡"
    }

    static func gateBody(_ count: Int) -> String {
        "這 \(count) 張看的是你用豆鍵打字的次數。鍵盤要打開「允許完全取用」，"
            + "數到的次數會存回這支手機上的豆鍵 App。不開也能照常打字，這些貼紙就先收著。"
    }

    static func ghostCount(_ count: Int) -> String {
        "共 \(count) 張"
    }

    /// 拿到那一條的大字：一張寫名稱，好幾張寫張數
    static func bannerTitle(_ achievements: [Achievement]) -> String {
        if achievements.count == 1, let one = achievements.first {
            return "拿到新貼紙：\(one.name)"
        }
        return "拿到 \(achievements.count) 張新貼紙"
    }

    // MARK: - 一張貼紙

    /// 秘密的沒拿到時不說名稱
    static func shownName(_ achievement: Achievement, got: Bool) -> String {
        achievement.secret && !got ? secretName : achievement.name
    }

    static func shownCondition(_ achievement: Achievement, got: Bool) -> String {
        achievement.secret && !got ? secretCondition : achievement.condition
    }

    /// 語音朗讀：「小農，已拿到，2026年12月9日」
    /// 「小農，還沒拿到，在字典自己加了 20 個詞。進度百分之 30」「秘密貼紙，還沒拿到」
    static func spoken(_ achievement: Achievement, date: Date?, percent: Int?) -> String {
        if let date {
            return "\(achievement.name)，已拿到，\(date.formatted(date: .long, time: .omitted))"
        }
        if achievement.secret {
            return "秘密貼紙，還沒拿到"
        }
        var text = "\(achievement.name)，還沒拿到，\(achievement.condition)"
        if let percent {
            text += "進度百分之 \(percent)"
        }
        return text
    }

    /// 「2026/12/09」：詳情頁的日期膠囊
    static func day(_ date: Date) -> String {
        let parts = Calendar(identifier: .gregorian).dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d/%02d/%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
    }

    /// 「12/09」：設定頁那一排的小卡
    static func shortDay(_ date: Date) -> String {
        String(day(date).dropFirst(5))
    }

    /// 「37／365」「1,000／1,000」：沒拿到的累積型給原始數字
    static func count(_ value: Int, of goal: Int) -> String {
        "\(min(value, goal).formatted())／\(goal.formatted())"
    }

    // MARK: - 29 張的名稱和條件

    static func name(_ id: String) -> String {
        entries[id]?.name ?? id
    }

    static func condition(_ id: String) -> String {
        entries[id]?.condition ?? ""
    }

    private static let entries: [String: (name: String, condition: String)] = [
        "T01": ("第一顆豆", "用豆鍵打出第一個字。"),
        "T02": ("一碗豆", "用豆鍵打了 1,000 個字。"),
        "T03": ("一袋豆", "用豆鍵打了 10,000 個字。"),
        "T04": ("一倉豆", "用豆鍵打了 100,000 個字。"),
        "T05": ("豆鍵記得", "豆鍵自己學會了 10 個你的詞。"),
        "T06": ("小字典", "豆鍵自己學會了 100 個你的詞。"),
        "T07": ("熟面孔", "有用豆鍵打字的日子，加起來 7 天。"),
        "T08": ("老主顧", "有用豆鍵打字的日子，加起來 30 天。中間隔幾天都算。"),
        "T09": ("挑食", "刪掉 10 個豆鍵自己學的詞。"),
        "S01": ("拖著走", "按住空白鍵，拖著移游標。"),
        "S02": ("一聲令下", "用空白鍵定一聲，20 次。"),
        "S03": ("橡皮擦", "按住刪除鍵，等它一次刪一截。"),
        "S04": ("滑壘", "按錯先別放，滑到對的鍵再放開，10 次。"),
        "S05": ("救回來了", "選了豆鍵幫你修正的字，10 次。"),
        "S06": ("貼一下", "從鍵盤的剪貼簿貼上，10 次。"),
        "S07": ("雙聲道", "注音、英文來回切了 50 次。"),
        "S08": ("當我沒說", "在候選列按住一個詞，選「忘掉這個詞」。"),
        "Z01": ("親手種的", "在字典自己加了 1 個詞。"),
        "Z02": ("小農", "在字典自己加了 20 個詞。"),
        "Z03": ("備料", "在剪貼簿自己新增了 5 筆常用的字。"),
        "Z04": ("分門別類", "在剪貼簿建了 3 個標籤。"),
        "Z05": ("釘起來", "固定了 1 筆剪貼簿。"),
        "Z06": ("留一手", "匯出過一次字典備份。"),
        "G01": ("試衣間", "8 款主題都點開看過。"),
        "G02": ("試音", "試聽了 5 種按鍵聲。"),
        "G03": ("說明書", "把使用說明看到最下面。"),
        "G04": ("滿月", "第一次打開豆鍵，到今天滿 30 天。"),
        "G05": ("週年", "第一次打開豆鍵，到今天滿一年。"),
        "G06": ("版本控", "長按設定頁最下面的版本號。"),
    ]
}

extension Achievement.Category {
    var title: String {
        switch self {
        case .typing: "打字"
        case .moves: "招式"
        case .tidy: "整理"
        case .browse: "逛逛"
        }
    }

    var subtitle: String {
        switch self {
        case .typing: "鍵盤幫你數的"
        case .moves: "鍵盤上的小功能"
        case .tidy: "字典和剪貼簿"
        case .browse: "主題、設定、說明"
        }
    }
}
