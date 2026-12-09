import SwiftUI

/// 拿到新貼紙時從上面滑下來的一條（片 4）：貼紙小圖＋「拿到新貼紙：名稱」。
/// 好幾張一起拿到合成一條「拿到 3 張新貼紙」。幾秒後自己收；不發通知、不蓋整頁
struct AchievementBanner: View {
    let achievements: [Achievement]
    let onTap: () -> Void

    var body: some View {
        Button(action: onTap) {
            HStack(spacing: Gap.s3) {
                if let first = achievements.first {
                    StickerView(achievement: first, got: true, size: Gap.s12 + Gap.s1)
                        .rotationEffect(.degrees(-6))
                }
                VStack(alignment: .leading, spacing: Gap.s1 / 2) {
                    Text(AchievementText.bannerTitle(achievements))
                        .font(Typo.headline.font)
                        .foregroundStyle(AchievementPalette.cream)
                    Text(hint)
                        .font(Typo.footnote.font)
                        .foregroundStyle(AchievementPalette.creamSecondary)
                }
                .multilineTextAlignment(.leading)
                .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: Gap.s2)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AchievementPalette.creamTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.leading, Gap.s2)
            .padding(.trailing, Gap.s4)
            .padding(.vertical, Gap.s1 + Gap.s1 / 2)
            .background(AchievementPalette.banner, in: RoundedRectangle(cornerRadius: Corner.xxl + Gap.s2))
            .shadow(color: .black.opacity(0.28), radius: 10, y: 8)
            .contentShape(RoundedRectangle(cornerRadius: Corner.xxl + Gap.s2))
        }
        .buttonStyle(StickerPressStyle())
        .accessibilityLabel(AchievementText.bannerTitle(achievements))
        .accessibilityHint(hint)
    }

    private var hint: String {
        achievements.count == 1 ? AchievementText.bannerOneHint : AchievementText.bannerManyHint
    }
}
