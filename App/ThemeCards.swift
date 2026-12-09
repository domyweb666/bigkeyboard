import SwiftUI
import UIKit

/// 主題卡：小縮圖、名稱（用這款主題的字體）、狀態（使用中／已擁有／價格）。
/// 說明不放卡上（字放大會折三四行，一屏看不到幾張），點開的詳情 sheet 才有
struct ThemeCard: View {
    let theme: KeyboardTheme
    let dark: Bool
    let status: ThemeStatus

    var body: some View {
        VStack(alignment: .leading, spacing: Gap.s2) {
            ThemePreview(colors: dark ? theme.dark : theme.light, dark: dark)
            Text(theme.name)
                .font(Font(theme.font(ofSize: Typo.headline.size + 1) as CTFont))
                .foregroundStyle(Ink.textPrimary)
                .padding(.horizontal, Gap.s1)
            Spacer(minLength: 0)
            pill
                .padding(.horizontal, Gap.s1)
                .padding(.bottom, Gap.s1)
        }
        .padding(Gap.s2 + Gap.s1 / 2)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .background(Ink.surface, in: RoundedRectangle(cornerRadius: Corner.xl))
        // 鍵盤正在用的那款：加產品色外框
        .overlay {
            RoundedRectangle(cornerRadius: Corner.xl)
                .stroke(status == .inUse ? Brand.theme.accent : Color.clear, lineWidth: Metric.hairline * 2)
        }
        .contentShape(RoundedRectangle(cornerRadius: Corner.xl))
        .accessibilityElement(children: .combine)
    }

    @ViewBuilder private var pill: some View {
        switch status {
        case .inUse:
            DomyPill(text: "使用中", icon: "checkmark", tone: .solid)
        case .owned:
            DomyPill(text: "已擁有", tone: .muted)
        case let .price(price):
            DomyPill(text: price)
                .accessibilityLabel("要購買，\(price)")
        case .loading:
            ProgressView()
                .accessibilityLabel("價格載入中")
        case .unavailable:
            DomyPill(text: "價格沒載入", tone: .muted)
        }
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
                HStack(spacing: 2) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, zone in
                        chip(zone)
                    }
                }
            }
        }
        .padding(.vertical, Gap.s2)
        .padding(.horizontal, Gap.s1 + Gap.s1 / 2)
        .frame(maxWidth: .infinity)
        // 系統畫在鍵盤底下的底色（淺色約 #E2E3E7）
        .background(
            Color(uiColor: KeyboardTheme.color(dark ? 0x2C2C2E : 0xE2E3E7)),
            in: RoundedRectangle(cornerRadius: Corner.md)
        )
        .accessibilityHidden(true)
    }

    @ViewBuilder
    private func chip(_ zone: Character) -> some View {
        if zone == "-" {
            Color.clear.frame(width: 3, height: 14)
        } else {
            RoundedRectangle(cornerRadius: 3)
                .fill(Color(uiColor: KeyboardTheme.color(hex(zone))))
                .frame(height: 14)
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
