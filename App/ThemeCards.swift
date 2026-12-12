import SwiftUI
import UIKit

/// 主題頁橫列的一格：小縮圖、名稱（用這款主題的字體）、狀態（使用中／已擁有／價格）。
/// 選中（上面大預覽正在看）的那格產品色淡底加外框。說明不放格子上，大預覽下面才有
struct ThemeCard: View {
    let theme: KeyboardTheme
    let dark: Bool
    let status: ThemeStatus
    let selected: Bool

    /// 格子寬度跟著字級放大，名稱才不會擠成一字一行
    @ScaledMetric(relativeTo: .subheadline) private var width: CGFloat = 96
    /// 名稱的字級，跟著系統字級放大（字體是這款主題自己的，不能用 Typo 的 Font）
    @ScaledMetric(relativeTo: .subheadline) private var nameSize = Typo.subheadline.size

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            ThemePreview(colors: dark ? theme.dark : theme.light, dark: dark)
            Text(theme.name)
                .font(Font(theme.font(ofSize: nameSize) as CTFont))
                .foregroundStyle(Ink.textPrimary)
                .padding(.horizontal, Gap.s1 / 2)
                .padding(.top, Gap.s2)
            statusLine
                .padding(.horizontal, Gap.s1 / 2)
                .padding(.top, Gap.s1 / 2)
            Spacer(minLength: 0)
        }
        .padding(Gap.s1 + Gap.s1 / 2)
        .frame(width: width, alignment: .topLeading)
        .frame(maxHeight: .infinity, alignment: .topLeading)
        .background(selected ? Brand.theme.soft : Ink.surface, in: RoundedRectangle(cornerRadius: Corner.lg))
        .overlay {
            RoundedRectangle(cornerRadius: Corner.lg)
                .strokeBorder(selected ? Brand.theme.accent : Color.clear, lineWidth: Metric.hairline * 2)
        }
        .contentShape(RoundedRectangle(cornerRadius: Corner.lg))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var statusLine: some View {
        switch status {
        case .inUse:
            HStack(spacing: Gap.s1 / 2) {
                Image(systemName: "checkmark")
                    .imageScale(.small)
                Text("使用中")
            }
            .font(Typo.subheadline.font.weight(.semibold))
            .foregroundStyle(Brand.theme.strong)
        case .owned:
            statusText("已擁有")
        case let .price(price):
            statusText(price)
                .accessibilityLabel("要購買，\(price)")
        case .loading:
            ProgressView()
                .controlSize(.small)
                .accessibilityLabel("價格載入中")
        case .unavailable:
            statusText("價格沒載入")
        }
    }

    private func statusText(_ text: String) -> some View {
        Text(text)
            .font(Typo.subheadline.font.weight(.medium))
            .foregroundStyle(Ink.textSecondary)
    }
}

/// 主題的小縮圖：注音鍵盤其中三排，每顆鍵一個色塊（k 字鍵、t 聲調、m 介音、f 韻母、x 功能鍵、- 半顆空位）
struct ThemePreview: View {
    let colors: KeyboardTheme.Colors
    let dark: Bool

    private static let rows = ["kkttkttffff", "-kkkkkkmfff-", "kkkkkkmfffx"]

    var body: some View {
        VStack(spacing: 3) {
            ForEach(Self.rows, id: \.self) { row in
                HStack(spacing: 1.5) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, zone in
                        chip(zone)
                    }
                }
            }
        }
        .padding(.vertical, 9)
        .padding(.horizontal, 5)
        .frame(maxWidth: .infinity)
        // 系統畫在鍵盤底下的底色（淺色約 #E2E3E7）。圓角比格子小一圈，跟格子的圓角同心
        .background(
            Color(uiColor: KeyboardTheme.color(dark ? 0x2C2C2E : 0xE2E3E7)),
            in: RoundedRectangle(cornerRadius: Corner.lg - Gap.s1 - Gap.s1 / 2)
        )
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func chip(_ zone: Character) -> some View {
        if zone == "-" {
            Color.clear.frame(width: 2, height: 8)
        } else {
            RoundedRectangle(cornerRadius: 2)
                .fill(Color(uiColor: KeyboardTheme.color(hex(zone))))
                .frame(height: 8)
        }
    }

    private func hex(_ zone: Character) -> Int {
        switch zone {
        case "t": colors.tone
        case "m": colors.medial
        case "f": colors.finals
        case "x": colors.function
        default: colors.key
        }
    }
}
