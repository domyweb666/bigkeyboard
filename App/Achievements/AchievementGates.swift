import SwiftUI

/// 完全取用沒開：鍵盤類收成最下面這一張（不擺一牆拿不到的剪影）。
/// 完全取用是選用的，不能寫成必開（審核指南 4.4.1，跟 FullAccessCard 同一條規矩）
struct AchievementFullAccessGate: View {
    let hidden: [Achievement]

    var body: some View {
        AchievementGateCard(hidden: hidden, optional: true, title: AchievementText.gateTitle(hidden.count)) {
            Text(AchievementText.gateBody(hidden.count))
            Button(AchievementText.goToSettings) {
                AppSettings.open()
            }
            .buttonStyle(AchievementButtonStyle())
        }
    }
}

/// 兩張說明卡共用的外框：膠囊、標題、4 張小剪影加張數、內文和按鈕
private struct AchievementGateCard<Content: View>: View {
    let hidden: [Achievement]
    let optional: Bool
    let title: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: Gap.s3) {
            if optional {
                AchievementPill(text: AchievementText.optional)
            }
            Text(title)
                .font(Typo.title3.font)
                .foregroundStyle(AchievementPalette.cream)
                .accessibilityAddTraits(.isHeader)
            HStack(spacing: Gap.s1) {
                ForEach(hidden.prefix(4)) { achievement in
                    StickerView(achievement: achievement, got: false, size: Gap.s12 + Gap.s1)
                }
                Text(AchievementText.ghostCount(hidden.count))
                    .font(Typo.subheadline.font)
                    .foregroundStyle(AchievementPalette.creamSecondary)
                    .padding(.leading, Gap.s1)
            }
            content
                .font(Typo.body.font)
                .foregroundStyle(AchievementPalette.cream)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Gap.s4 + Gap.s1 / 2)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(AchievementPalette.card, in: RoundedRectangle(cornerRadius: Corner.xxl))
        .overlay {
            RoundedRectangle(cornerRadius: Corner.xxl)
                .stroke(AchievementPalette.separator, lineWidth: Metric.hairline)
        }
    }
}
