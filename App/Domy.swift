import SwiftUI

/// 豆鍵的產品色：Domy 設計系統的鼠尾草綠（毛豆綠）
enum Brand {
    static let theme = DomyTheme.sage
}

// Domy 代號的短名。數值全在 Design/DomyTokens.swift（從 domy-design 的 tokens.json 產生），
// 畫面不寫死色碼、字級、間距、圓角

typealias Gap = DomyTokens.Space
typealias Corner = DomyTokens.Radius
typealias Metric = DomyTokens.Size
typealias Ink = DomyTokens.Neutral
typealias Typo = DomyTokens.TypeScale

/// 用 ScrollView 排的分頁（剪貼簿、主題、設定）大標題上方的留白，跟字典頁對齊。
/// 字典頁是 List，系統在第一段上面自帶約 34pt 留白；ScrollView 沒有，要自己補
enum PageMetric {
    static let titleTop = Gap.s2 + Gap.s8
}

extension View {
    /// Domy 的陰影（level1：卡片、圓鈕；level2：懸浮分頁列、＋按鈕）
    func domyShadow(_ level: DomyShadow) -> some View {
        shadow(color: Ink.shadow.opacity(level.opacity), radius: level.radius, y: level.y)
    }

    /// Domy 的 sheet：上方圓角 28、頂端有抓手；其餘（後面變暗、高度）用系統預設
    func domySheet() -> some View {
        presentationCornerRadius(Corner.xxl + Gap.s1)
            .presentationDragIndicator(.visible)
    }

    /// 有懸浮分頁列的畫面：捲動內容底部留空，最後一筆才不會被分頁列蓋住
    func tabBarClearance() -> some View {
        safeAreaInset(edge: .bottom, spacing: 0) {
            Color.clear
                .frame(height: DomyTabBar.clearance)
        }
    }
}

/// 鍵帽式按鈕底下露出來的厚度，比按鈕面深一階。
/// domy-design 的 tokens.json 還沒有這組，先放這裡（DomyTokens.swift 是產生出來的，不能手改）
enum KeycapEdge {
    /// 產品色按鈕的厚度（鼠尾草）
    static let accent = Color(domyLight: 0x3F5746, domyDark: 0x6E9077)
    /// 淺灰按鈕的厚度
    static let muted = Color(domyLight: 0xD8D3C8, domyDark: 0x1A1A1C)
    /// 危險按鈕的厚度
    static let destructive = Color(domyLight: 0xF0CFCB, domyDark: 0x261412)
}
