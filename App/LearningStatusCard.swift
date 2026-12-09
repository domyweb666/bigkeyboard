import SwiftUI

/// 字典頁上方的狀態卡（鍵盤寫過資料時）：左邊綠點＋「自動學習中」、鍵盤多久前用過，右邊詞數。
/// 還沒收到鍵盤的資料時改顯示 FullAccessCard
struct LearningStatusCard: View {
    /// 鍵盤最後一次用到字典的時間
    let seen: Date
    let wordCount: Int

    var body: some View {
        // 放得下就左右排；字大到放不下，詞數改排到下面，「自動學習中」才不會折出孤字
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Gap.s3) {
                learning
                Spacer(minLength: 0)
                VStack(alignment: .trailing, spacing: 0) {
                    count
                    unit
                }
            }
            VStack(alignment: .leading, spacing: Gap.s2) {
                learning
                HStack(alignment: .firstTextBaseline, spacing: Gap.s1) {
                    count
                    unit
                }
                .padding(.leading, Gap.s4)
            }
        }
        .padding(.horizontal, Gap.s4)
        .padding(.vertical, Gap.s3 + Gap.s1 / 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.theme.tint, in: RoundedRectangle(cornerRadius: Corner.lg))
        .overlay {
            RoundedRectangle(cornerRadius: Corner.lg)
                .stroke(Brand.theme.soft, lineWidth: Metric.hairline)
        }
        .accessibilityElement(children: .combine)
    }

    /// 綠點＋「自動學習中」，第二行鍵盤多久前用過（跟第一行的字對齊）
    private var learning: some View {
        VStack(alignment: .leading, spacing: 0) {
            HStack(spacing: Gap.s2) {
                Circle()
                    .fill(Brand.theme.accent)
                    .frame(width: Gap.s2, height: Gap.s2)
                Text("自動學習中")
                    .font(Typo.callout.font)
                    .foregroundStyle(Brand.theme.strong)
            }
            Text("鍵盤 \(seen.formatted(.relative(presentation: .named)))用過")
                .font(Typo.footnote.font)
                .foregroundStyle(Ink.textSecondary)
                .padding(.leading, Gap.s4)
        }
    }

    private var count: some View {
        Text("\(wordCount)")
            .font(Typo.title2.font)
            .foregroundStyle(Brand.theme.strong)
    }

    private var unit: some View {
        Text("個詞")
            .font(Typo.caption.font)
            .foregroundStyle(Ink.textSecondary)
    }
}
