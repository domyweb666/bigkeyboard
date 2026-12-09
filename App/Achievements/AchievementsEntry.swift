import SwiftUI

/// 設定頁最上面的「成就」（入口 A，2026-12-09 定案）：深綠卡，標題和拿到幾張，
/// 一排橫滑的小貼紙卡（新拿到的、最近拿到的、快拿到的），最下面一列「所有成就 ›」
struct AchievementsEntry: View {
    /// 推進成就頁（設定頁的導覽堆疊）
    let openAll: () -> Void

    @State private var snapshot = Achievements.latest
    @State private var detail: Achievement?
    @ScaledMetric(relativeTo: .body) private var cardWidth: CGFloat = 128
    @ScaledMetric(relativeTo: .body) private var stickerSize: CGFloat = 88

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            header
            let strip = snapshot.strip
            if !strip.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(alignment: .top, spacing: Gap.s2 + Gap.s1 / 2) {
                        ForEach(strip) { achievement in
                            card(achievement)
                        }
                    }
                    .padding(.horizontal, Gap.s3 + Gap.s1 / 2)
                    .padding(.vertical, Gap.s3)
                    .background(PromptTouches())
                }
            }
            Rectangle()
                .fill(AchievementPalette.separator)
                .frame(height: Metric.hairline)
            seeAllRow
        }
        .background(AchievementPalette.background, in: RoundedRectangle(cornerRadius: Corner.xxl))
        .clipShape(RoundedRectangle(cornerRadius: Corner.xxl))
        .domyShadow(DomyTokens.Elevation.level1)
        .onReceive(NotificationCenter.default.publisher(for: Achievements.didChange)) { _ in
            snapshot = Achievements.latest
        }
        .fullScreenCover(item: $detail) { achievement in
            AchievementDetailView(achievement: achievement)
        }
    }

    private var header: some View {
        HStack(alignment: .firstTextBaseline, spacing: Gap.s2) {
            Text(AchievementText.title)
                .font(Typo.title3.font)
                .foregroundStyle(AchievementPalette.cream)
                .accessibilityAddTraits(.isHeader)
            Spacer(minLength: Gap.s2)
            Text(AchievementText.score(snapshot.unlockedCount, of: snapshot.visible.count))
                .font(Typo.subheadline.font)
                .foregroundStyle(AchievementPalette.creamSecondary)
        }
        .padding(.horizontal, Gap.s4 + Gap.s1 / 2)
        .padding(.top, Gap.s4)
        .padding(.bottom, Gap.s1)
    }

    /// 一張小卡：貼紙、名稱、拿到那天或數到多少
    private func card(_ achievement: Achievement) -> some View {
        let date = snapshot.date(achievement)
        let percent = snapshot.ringPercent(achievement)
        return Button {
            detail = achievement
        } label: {
            VStack(spacing: Gap.s1 / 2) {
                StickerView(achievement: achievement, got: date != nil, size: stickerSize, percent: percent)
                Text(AchievementText.shownName(achievement, got: date != nil))
                    .font(Typo.headline.font)
                    .foregroundStyle(AchievementPalette.cream)
                Text(caption(achievement, date: date))
                    .font(Typo.footnote.font)
                    .foregroundStyle(AchievementPalette.creamSecondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Gap.s1 + Gap.s1 / 2)
            .padding(.top, Gap.s2)
            .padding(.bottom, Gap.s2 + Gap.s1 / 2)
            .frame(width: cardWidth)
            .background(AchievementPalette.card, in: RoundedRectangle(cornerRadius: Corner.lg))
            .overlay(alignment: .topTrailing) {
                if snapshot.fresh.contains(achievement.id) {
                    AchievementNewTag()
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Corner.lg))
        }
        .buttonStyle(StickerPressStyle())
        .accessibilityLabel(AchievementText.spoken(achievement, date: date, percent: percent))
        .accessibilityValue(snapshot.fresh.contains(achievement.id) ? AchievementText.newTag : "")
    }

    /// 「12/09 拿到」「6／20」
    private func caption(_ achievement: Achievement, date: Date?) -> String {
        if let date {
            return AchievementText.shortDay(date) + " 拿到"
        }
        return AchievementText.count(achievement.value(in: snapshot.facts), of: achievement.goal)
    }

    private var seeAllRow: some View {
        Button(action: openAll) {
            HStack(spacing: Gap.s3) {
                Image(systemName: "seal")
                    .font(.body)
                    .foregroundStyle(AchievementPalette.gold)
                    .frame(width: Gap.s6)
                    .accessibilityHidden(true)
                Text(AchievementText.seeAll)
                    .font(Typo.body.font)
                    .foregroundStyle(AchievementPalette.cream)
                Spacer(minLength: Gap.s2)
                Image(systemName: "chevron.right")
                    .font(.footnote.weight(.semibold))
                    .foregroundStyle(AchievementPalette.creamTertiary)
                    .accessibilityHidden(true)
            }
            .padding(.horizontal, Gap.s4 + Gap.s1 / 2)
            .frame(minHeight: Metric.row)
            .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }
}
