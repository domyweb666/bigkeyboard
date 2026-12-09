import SwiftUI

/// 所有成就：拿到幾張／看得到幾張、分類格子、收起來的說明卡、「數打字次數」開關。
/// 從設定頁推進來；深綠底、奶油字（成就原型.html）
struct AchievementsView: View {
    @State private var snapshot = Achievements.latest
    @State private var detail: Achievement?
    @Environment(\.dynamicTypeSize) private var typeSize
    @ScaledMetric(relativeTo: .largeTitle) private var scoreSize: CGFloat = 64
    @ScaledMetric(relativeTo: .body) private var stickerSize: CGFloat = 116

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Gap.s6) {
                score
                ForEach(snapshot.categories, id: \.self) { category in
                    section(category)
                }
                gate
                if snapshot.fullAccess {
                    countingToggle
                }
            }
            .padding(.horizontal, Metric.screenMargin)
            .padding(.top, Gap.s2)
            .padding(.bottom, Gap.s6)
            .background(PromptTouches())
        }
        .background(AchievementPalette.background)
        .tabBarClearance()
        .navigationBarTitleDisplayMode(.inline)
        .toolbarBackground(AchievementPalette.top, for: .navigationBar)
        .toolbarColorScheme(.dark, for: .navigationBar)
        .onReceive(NotificationCenter.default.publisher(for: Achievements.didChange)) { _ in
            snapshot = Achievements.latest
        }
        .fullScreenCover(item: $detail) { achievement in
            AchievementDetailView(achievement: achievement)
        }
    }

    private var score: some View {
        VStack(alignment: .leading, spacing: Gap.s1) {
            Text(AchievementText.title)
                .font(Typo.largeTitle.font)
                .foregroundStyle(AchievementPalette.cream)
                .accessibilityAddTraits(.isHeader)
            HStack(alignment: .firstTextBaseline, spacing: Gap.s2) {
                Text(verbatim: "\(snapshot.unlockedCount)")
                    .font(.system(size: scoreSize, weight: .bold))
                    .foregroundStyle(AchievementPalette.cream)
                Text(verbatim: "／\(snapshot.visible.count) 張")
                    .font(Typo.title2.font)
                    .foregroundStyle(AchievementPalette.creamSecondary)
            }
            .accessibilityElement(children: .combine)
            .accessibilityLabel(AchievementText.score(snapshot.unlockedCount, of: snapshot.visible.count))
            if hasGate {
                Text(AchievementText.hiddenNote(snapshot.hidden.count))
                    .font(Typo.subheadline.font)
                    .foregroundStyle(AchievementPalette.creamSecondary)
            }
        }
    }

    /// 最下面有沒有說明卡：完全取用沒開，或開了還沒回答要不要數
    private var hasGate: Bool {
        !snapshot.hidden.isEmpty && (!snapshot.fullAccess || snapshot.counting == nil)
    }

    @ViewBuilder private var gate: some View {
        if hasGate {
            if snapshot.fullAccess {
                AchievementCountingGate(hidden: snapshot.hidden)
            } else {
                AchievementFullAccessGate(hidden: snapshot.hidden)
            }
        }
    }

    /// 一個分類：標題、小字、拿到幾張，下面兩欄格子（字放很大時改一欄）
    @ViewBuilder private func section(_ category: Achievement.Category) -> some View {
        let items = snapshot.visible.filter { $0.category == category }
        if !items.isEmpty {
            VStack(alignment: .leading, spacing: Gap.s3) {
                sectionHeader(category, items: items)
                if typeSize.isAccessibilitySize {
                    VStack(spacing: Gap.s3) {
                        ForEach(items) { achievement in
                            card(achievement)
                        }
                    }
                } else {
                    Grid(horizontalSpacing: Gap.s3, verticalSpacing: Gap.s3) {
                        ForEach(Self.pairs(items), id: \.self) { pair in
                            GridRow {
                                ForEach(pair) { achievement in
                                    card(achievement)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    private func sectionHeader(_ category: Achievement.Category, items: [Achievement]) -> some View {
        let got = items.filter { snapshot.isUnlocked($0) }.count
        return HStack(alignment: .firstTextBaseline, spacing: Gap.s2) {
            Text(category.title)
                .font(Typo.title3.font)
                .foregroundStyle(AchievementPalette.cream)
                .accessibilityAddTraits(.isHeader)
            Text(category.subtitle)
                .font(Typo.subheadline.font)
                .foregroundStyle(AchievementPalette.creamSecondary)
            Spacer(minLength: Gap.s2)
            Text(verbatim: "\(got)／\(items.count)")
                .font(Typo.subheadline.font)
                .foregroundStyle(AchievementPalette.creamSecondary)
        }
        .padding(.horizontal, Gap.s1)
    }

    /// 一格：貼紙、名稱、條件。條件不截斷，同一排兩格一樣高
    private func card(_ achievement: Achievement) -> some View {
        let date = snapshot.date(achievement)
        let percent = snapshot.ringPercent(achievement)
        let fresh = snapshot.fresh.contains(achievement.id)
        return Button {
            detail = achievement
        } label: {
            VStack(spacing: Gap.s1) {
                StickerView(achievement: achievement, got: date != nil, size: stickerSize, percent: percent)
                    .padding(.bottom, Gap.s1)
                Text(AchievementText.shownName(achievement, got: date != nil))
                    .font(Typo.headline.font)
                    .foregroundStyle(date != nil ? AchievementPalette.cream : AchievementPalette.creamSecondary)
                Text(AchievementText.shownCondition(achievement, got: date != nil))
                    .font(Typo.subheadline.font)
                    .foregroundStyle(AchievementPalette.creamSecondary)
            }
            .multilineTextAlignment(.center)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.horizontal, Gap.s2 + Gap.s1 / 2)
            .padding(.top, Gap.s3)
            .padding(.bottom, Gap.s3 + Gap.s1 / 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .top)
            .background(AchievementPalette.card, in: RoundedRectangle(cornerRadius: Corner.xxl))
            .overlay(alignment: .topTrailing) {
                if fresh {
                    AchievementNewTag()
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Corner.xxl))
        }
        .buttonStyle(StickerPressStyle())
        .accessibilityLabel(AchievementText.spoken(achievement, date: date, percent: percent))
        .accessibilityValue(fresh ? AchievementText.newTag : "")
    }

    /// 開了完全取用才出現；回答過「先不要」之後就剩這一顆
    private var countingToggle: some View {
        VStack(alignment: .leading, spacing: Gap.s2) {
            Toggle(AchievementText.countingToggle, isOn: countingBinding)
                .font(Typo.body.font)
                .foregroundStyle(AchievementPalette.cream)
                .tint(AchievementPalette.gold)
                .environment(\.colorScheme, .dark)
                .padding(.horizontal, Gap.s4)
                .frame(minHeight: Metric.row)
                .background(AchievementPalette.card, in: RoundedRectangle(cornerRadius: Corner.xl))
            Text(AchievementText.countingNote)
                .font(Typo.footnote.font)
                .foregroundStyle(AchievementPalette.creamSecondary)
                .padding(.horizontal, Gap.s1)
        }
    }

    private var countingBinding: Binding<Bool> {
        Binding(
            get: { snapshot.counting == true },
            set: { Achievements.setCounting($0) }
        )
    }

    /// 兩張一組（一排兩格）
    private static func pairs(_ items: [Achievement]) -> [[Achievement]] {
        stride(from: 0, to: items.count, by: 2).map { Array(items[$0 ..< min($0 + 2, items.count)]) }
    }
}
