import Foundation

/// 一張成就貼紙的定義。名稱和條件在 AchievementText，用代號取字。
/// 門檻全部是暫定（.uiux/成就原型-2026-12-09/成就設計.md 第 2 節），多米真機用兩週再調
struct Achievement: Identifiable, Hashable {
    enum Category: CaseIterable {
        /// 打字（毛豆綠）：鍵盤數的
        case typing
        /// 招式（蝶豆花）：鍵盤上的小功能
        case moves
        /// 整理（豆漿）：字典和剪貼簿
        case tidy
        /// 逛逛（紅豆）：主題、設定、說明
        case browse
    }

    /// 代號 T01～G06：貼紙圖、字串、存檔都用它
    let id: String
    let category: Category
    /// 數到這麼多就拿到。1 代表做過一次就算（沒有進度環）
    let goal: Int
    /// 秘密：沒拿到時不說名稱和條件，剪影上一個問號
    var secret = false

    var name: String {
        AchievementText.name(id)
    }

    var condition: String {
        AchievementText.condition(id)
    }

    /// 打字、招式兩類要鍵盤幫忙數（要完全取用，也要按過「開始數」）。
    /// 這一版鍵盤還沒在數（成就設計.md 第 10 節片 3），這 17 張永遠是沒拿到
    var needsKeyboard: Bool {
        category == .typing || category == .moves
    }

    /// 累積型：沒拿到時剪影上一圈進度環
    var isCumulative: Bool {
        goal > 1
    }

    /// 貼紙圖（App/Assets.xcassets/Stickers）
    var imageName: String {
        "Stickers/" + id
    }
}

extension Achievement {
    /// 29 張，照成就設計.md 第 2 節的順序
    static let all = [
        Achievement(id: "T01", category: .typing, goal: 1),
        Achievement(id: "T02", category: .typing, goal: 1000),
        Achievement(id: "T03", category: .typing, goal: 10000),
        Achievement(id: "T04", category: .typing, goal: 100_000),
        Achievement(id: "T05", category: .typing, goal: 10),
        Achievement(id: "T06", category: .typing, goal: 100),
        Achievement(id: "T07", category: .typing, goal: 7),
        Achievement(id: "T08", category: .typing, goal: 30),
        Achievement(id: "T09", category: .typing, goal: 10, secret: true),
        Achievement(id: "S01", category: .moves, goal: 1),
        Achievement(id: "S02", category: .moves, goal: 20),
        Achievement(id: "S03", category: .moves, goal: 1),
        Achievement(id: "S04", category: .moves, goal: 10),
        Achievement(id: "S05", category: .moves, goal: 10),
        Achievement(id: "S06", category: .moves, goal: 10),
        Achievement(id: "S07", category: .moves, goal: 50),
        Achievement(id: "S08", category: .moves, goal: 1, secret: true),
        Achievement(id: "Z01", category: .tidy, goal: 1),
        Achievement(id: "Z02", category: .tidy, goal: 20),
        Achievement(id: "Z03", category: .tidy, goal: 5),
        Achievement(id: "Z04", category: .tidy, goal: 3),
        Achievement(id: "Z05", category: .tidy, goal: 1),
        Achievement(id: "Z06", category: .tidy, goal: 1),
        Achievement(id: "G01", category: .browse, goal: 8),
        Achievement(id: "G02", category: .browse, goal: 5),
        Achievement(id: "G03", category: .browse, goal: 1),
        Achievement(id: "G04", category: .browse, goal: 30),
        Achievement(id: "G05", category: .browse, goal: 365),
        Achievement(id: "G06", category: .browse, goal: 1, secret: true),
    ]

    /// 用代號找；不認得的代號（例如比這一版新的備份裡的）回傳 nil
    static func named(_ id: String) -> Achievement? {
        all.first { $0.id == id }
    }
}
