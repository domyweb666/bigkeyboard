import SwiftUI
import UIKit

/// 主題頁上面的白卡（改版 A）：照這款主題畫的 3D 注音鍵盤（可以轉可以按），下面主題名＋「淺色｜深色」、一句說明。
/// 固定在頁面上面，點下面橫列的縮圖就換成那款，不再跳 sheet
struct ThemeHero: View {
    let theme: KeyboardTheme
    let dark: Bool
    /// 按了「淺色｜深色」：只換預覽的深淺，不動 App 的外觀
    let setDark: (Bool) -> Void

    /// 主題名的字級，跟著系統字級放大（字體是這款主題自己的，不能用 Typo 的 Font）
    @ScaledMetric(relativeTo: .title2) private var nameSize = Typo.title2.size

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            // 寬度跟著卡片，高度照固定寬高比算，換主題、換深淺都不變
            ThemeKeyboard3D(theme: theme, dark: dark)
            // 一般字級名稱和切換放同一行；字放大放不下就切換折到名稱下面
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Gap.s3) {
                    name
                    Spacer(minLength: 0)
                    appearancePicker
                }
                VStack(alignment: .leading, spacing: Gap.s2) {
                    name
                    appearancePicker
                }
            }
            .padding(.top, Gap.s3)
            Text(theme.summary)
                .font(Typo.subheadline.font)
                .foregroundStyle(Ink.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Gap.s1 / 2)
        }
        .padding(Gap.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.surface, in: RoundedRectangle(cornerRadius: Corner.xxl))
        .domyShadow(DomyTokens.Elevation.level1)
    }

    private var name: some View {
        Text(theme.name)
            .font(Font(theme.font(ofSize: nameSize) as CTFont))
            .foregroundStyle(Ink.textPrimary)
            .accessibilityAddTraits(.isHeader)
    }

    /// 「淺色｜深色」：只換預覽（大預覽和縮圖）的深淺
    private var appearancePicker: some View {
        DomySegmented {
            DomyFilterChip(title: "淺色", icon: "sun.max", selected: !dark, inSegment: true) {
                setDark(false)
            }
            DomyFilterChip(title: "深色", icon: "moon", selected: dark, inSegment: true) {
                setDark(true)
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("預覽淺色或深色")
    }
}
