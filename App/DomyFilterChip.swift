import SwiftUI

/// 篩選的一格：剪貼簿的篩選膠囊、字典的分段共用同一種選中樣式。
/// 選中＝產品色淡底＋strong 粗字；沒選中＝白底（放在 DomySegmented 槽裡時透明）＋次字
struct DomyFilterChip: View {
    let title: String
    /// SF Symbol 名稱
    var icon: String?
    /// 圖示另外上色（例如「自動」的星星用產品色）；nil 跟字同色
    var iconTint: Color?
    /// 跟在名稱後面的數量，如「全部 6」；nil 不顯示
    var count: Int?
    let selected: Bool
    /// 放在 DomySegmented 槽裡：沒選中時透明底、幾格平分寬度
    var inSegment = false
    let action: () -> Void

    var body: some View {
        Button {
            action()
        } label: {
            HStack(spacing: Gap.s1) {
                if let icon {
                    Image(systemName: icon)
                        .imageScale(.small)
                        .foregroundStyle(iconTint ?? textColor)
                }
                Text(title)
                    .fontWeight(selected ? .semibold : .regular)
                if let count {
                    Text("\(count)")
                }
            }
            .font(Typo.subheadline.font)
            .foregroundStyle(textColor)
            .lineLimit(1)
            .padding(.horizontal, Gap.s4)
            .frame(maxWidth: inSegment ? .infinity : nil, minHeight: Metric.buttonCompact)
            .background(background, in: Capsule())
            .contentShape(Capsule())
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }

    private var textColor: Color {
        selected ? Brand.theme.strong : Ink.textSecondary
    }

    private var background: Color {
        if selected {
            return Brand.theme.soft
        }
        return inSegment ? Color.clear : Ink.surface
    }
}

/// 分段：淺灰膠囊槽，裡面放幾顆 DomyFilterChip（inSegment: true），平分寬度
struct DomySegmented<Content: View>: View {
    private let content: Content

    init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    var body: some View {
        HStack(spacing: Gap.s1 / 2) {
            content
        }
        .padding(Gap.s1)
        .background(Ink.surfaceMuted, in: Capsule())
    }
}
