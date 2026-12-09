import SwiftUI

/// App 底部的四個分頁。使用說明併在設定頁裡
enum AppTab: Hashable, CaseIterable {
    case dictionary
    case clipboard
    case themes
    case settings

    var title: String {
        switch self {
        case .dictionary: "字典"
        case .clipboard: "剪貼簿"
        case .themes: "主題"
        case .settings: "設定"
        }
    }

    var icon: String {
        switch self {
        case .dictionary: "book"
        case .clipboard: "doc.on.clipboard"
        case .themes: "paintpalette"
        case .settings: "gearshape"
        }
    }
}

/// Domy 的懸浮膠囊分頁列：毛玻璃膠囊浮在畫面底部，選中的那格是產品色淡底
struct DomyTabBar: View {
    /// 捲動內容底部要留的高度（分頁列＋離底的距離＋一點空隙）
    static let clearance = Metric.tabBarBottom + Metric.tabBar + Gap.s4
    /// 分頁列後面那條淡出，從底部安全區往上的高度：從分頁列頂端再往上 20。
    /// 再加上底部安全區（約 34）就是畫布上的 130
    static let fadeHeight = Metric.tabBarBottom + Metric.tabBar + Gap.s5

    @Binding var selection: AppTab
    /// 這一格右上角一個小紅點（有拿到了還沒看過的貼紙）；正在這一格時不畫
    var dot: AppTab?
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        HStack(spacing: Gap.s1) {
            ForEach(AppTab.allCases, id: \.self) { tab in
                Button {
                    selection = tab
                } label: {
                    item(tab)
                }
                .buttonStyle(.plain)
                .accessibilityAddTraits(selection == tab ? .isSelected : [])
            }
        }
        .padding(Gap.s1 + Gap.s1 / 2)
        .frame(width: Metric.tabBarWidth, height: Metric.tabBar)
        .background {
            // 毛玻璃底，邊緣一圈 0.5pt 的亮邊（深色模式調淡，不然像一圈白框）
            Capsule()
                .fill(.regularMaterial)
                .overlay {
                    Capsule()
                        .strokeBorder(Color.white.opacity(colorScheme == .dark ? 0.15 : 0.7), lineWidth: 0.5)
                }
                .domyShadow(DomyTokens.Elevation.level2)
        }
        .sensoryFeedback(.selection, trigger: selection)
    }

    /// 分頁列後面的淡出：內容捲到底部時漸漸淡進頁面底色，不會跟分頁列硬碰硬。只給人看，點擊會穿過去
    static var fade: some View {
        LinearGradient(
            stops: [
                .init(color: Brand.theme.canvas.opacity(0), location: 0),
                .init(color: Brand.theme.canvas, location: 0.6),
            ],
            startPoint: .top,
            endPoint: .bottom
        )
        .frame(height: fadeHeight)
        .ignoresSafeArea(edges: .bottom)
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }

    private func item(_ tab: AppTab) -> some View {
        let selected = selection == tab
        return VStack(spacing: Gap.s1 / 2) {
            Image(systemName: tab.icon)
                .font(.system(size: Metric.row / 2 - Gap.s1))
            Text(tab.title)
                .font(Typo.caption.font.weight(selected ? .semibold : .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.7)
        }
        .foregroundStyle(selected ? Brand.theme.strong : Ink.textPrimary)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(selected ? Brand.theme.soft : Color.clear, in: Capsule())
        .overlay(alignment: .topTrailing) {
            if dot == tab, !selected {
                Circle()
                    .fill(AchievementPalette.dot)
                    .frame(width: Gap.s2 + Gap.s1 / 2, height: Gap.s2 + Gap.s1 / 2)
                    .overlay {
                        Circle()
                            .stroke(Ink.surface, lineWidth: 2)
                    }
                    .padding(.top, Gap.s1 + Gap.s1 / 2)
                    .padding(.trailing, Gap.s4)
                    .accessibilityHidden(true)
            }
        }
        .contentShape(Capsule())
        .accessibilityValue(dot == tab && !selected ? "有新的貼紙" : "")
    }
}
