import SwiftUI
import UIKit

/// 成就區、成就頁、詳情、拿到那一條的深綠配色（成就原型.html 的 .ach）。
/// 色碼只寫在這裡；App 其他頁照原本的淺色
enum AchievementPalette {
    /// 深綠漸層上、下
    static let top = Color(domyLight: 0x0F4A36, domyDark: 0x0C3F2E)
    static let bottom = Color(domyLight: 0x062A20, domyDark: 0x04211A)
    static let background = LinearGradient(colors: [top, bottom], startPoint: .top, endPoint: .bottom)
    /// 奶油色字
    static let cream = fixed(0xF8EAD2)
    static let creamSecondary = cream.opacity(0.64)
    static let creamTertiary = cream.opacity(0.42)
    /// 金色：日期膠囊、按鈕、進度環
    static let gold = fixed(0xF3C969)
    static let onGold = fixed(0x133524)
    /// 深綠上的白卡、灰鈕、分隔線
    static let card = Color.white.opacity(0.07)
    static let muted = Color.white.opacity(0.11)
    static let separator = cream.opacity(0.13)
    /// 沒拿到的剪影、進度環的底
    static let silhouette = Color.white
    static let ringTrack = Color.white.opacity(0.16)
    /// 拿到那一條
    static let banner = LinearGradient(
        colors: [fixed(0x14573F), fixed(0x0B3A2B)],
        startPoint: .top,
        endPoint: .bottom
    )
    /// 小紅點
    static let dot = Ink.destructive

    private static func fixed(_ hex: UInt32) -> Color {
        Color(uiColor: UIColor(domyHex: hex))
    }
}

/// 成就的動畫。專案原本沒有彈簧數值，照原型的秒數定在這裡（彈簧一定寫秒數，不寫是 0.5 秒）
enum AchievementMotion {
    /// 拿到那一條滑下來、收起來
    static let banner = Animation.spring(duration: 0.38, bounce: 0.2)
    /// 大貼紙放開手彈回原本的角度
    static let settle = Animation.spring(duration: 0.5, bounce: 0.3)
    /// 新拿到的貼紙「啪」貼上來；等全螢幕蓋上來再開始
    static let stick = Animation.spring(duration: 0.62, bounce: 0.35).delay(0.2)
    /// 那一條幾秒後自己收
    static let bannerSeconds = 5.0
}

/// 一張貼紙。拿到的是原圖；沒拿到的是同一張圖壓成半透明白剪影（白邊的輪廓還在），
/// 累積型疊一圈進度環，秘密的疊一個問號。圖不給語音朗讀，名稱和狀態由外面那一層唸
struct StickerView: View {
    let achievement: Achievement
    let got: Bool
    let size: CGFloat
    /// 進度環的百分比；nil 不畫環
    var percent: Int?

    var body: some View {
        ZStack {
            if got {
                Image(achievement.imageName)
                    .resizable()
                    .scaledToFit()
                    .shadow(color: .black.opacity(0.36), radius: size * 0.035, y: size * 0.04)
            } else {
                Image(achievement.imageName)
                    .resizable()
                    .renderingMode(.template)
                    .scaledToFit()
                    .foregroundStyle(AchievementPalette.silhouette.opacity(achievement.secret ? 0.1 : 0.15))
                mark
            }
        }
        .frame(width: size, height: size)
        .accessibilityHidden(true)
    }

    @ViewBuilder private var mark: some View {
        if achievement.secret {
            Text(verbatim: "?")
                .font(.system(size: size * 0.4, weight: .bold, design: .rounded))
                .foregroundStyle(AchievementPalette.cream.opacity(0.72))
                .offset(y: size * 0.02)
        } else if let percent {
            ProgressRing(percent: percent, size: size)
        }
    }
}

/// 剪影中間的一圈進度和百分比
private struct ProgressRing: View {
    let percent: Int
    let size: CGFloat

    var body: some View {
        let line = size * 0.06
        ZStack {
            Circle()
                .stroke(AchievementPalette.ringTrack, lineWidth: line)
            Circle()
                .trim(from: 0, to: CGFloat(percent) / 100)
                .stroke(AchievementPalette.gold, style: StrokeStyle(lineWidth: line, lineCap: .round))
                .rotationEffect(.degrees(-90))
            Text(verbatim: "\(percent)%")
                .font(.system(size: size * 0.14, weight: .bold).monospacedDigit())
                .foregroundStyle(AchievementPalette.cream)
        }
        .frame(width: size * 0.42, height: size * 0.42)
        .offset(y: size * 0.02)
    }
}

/// 貼紙卡片、拿到那一條：按下去縮一點（跟 DomyButtonStyle 同一組數字）
struct StickerPressStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .scaleEffect(configuration.isPressed ? DomyTokens.Motion.pressScale : 1)
            .animation(.easeOut(duration: DomyTokens.Motion.pressDuration), value: configuration.isPressed)
    }
}

/// 深綠底上的按鈕：金色實心（主要）或淡白（次要）
struct AchievementButtonStyle: ButtonStyle {
    var secondary = false

    func makeBody(configuration: Configuration) -> some View {
        configuration.label
            .font(Typo.headline.font)
            .multilineTextAlignment(.center)
            .foregroundStyle(secondary ? AchievementPalette.cream : AchievementPalette.onGold)
            .padding(.horizontal, Gap.s4)
            .padding(.vertical, Gap.s2)
            .frame(maxWidth: .infinity, minHeight: Metric.button)
            .background(secondary ? AchievementPalette.muted : AchievementPalette.gold, in: Capsule())
            .contentShape(Capsule())
            .scaleEffect(configuration.isPressed ? DomyTokens.Motion.pressScale : 1)
            .animation(.easeOut(duration: DomyTokens.Motion.pressDuration), value: configuration.isPressed)
    }
}

/// 金框小膠囊：「選用」、日期
struct AchievementPill: View {
    let text: String
    var color = AchievementPalette.gold

    var body: some View {
        Text(text)
            .font(Typo.caption.font.weight(.semibold))
            .foregroundStyle(color)
            .padding(.horizontal, Gap.s2 + Gap.s1 / 2)
            .padding(.vertical, Gap.s1)
            .overlay {
                Capsule()
                    .strokeBorder(color, lineWidth: 1.5)
            }
    }
}

/// 卡片右上角的「新」
struct AchievementNewTag: View {
    var body: some View {
        Text(AchievementText.newTag)
            .font(Typo.caption.font.weight(.bold))
            .foregroundStyle(AchievementPalette.onGold)
            .padding(.horizontal, Gap.s2)
            .padding(.vertical, Gap.s1 / 2)
            .background(AchievementPalette.gold, in: Capsule())
            .padding(Gap.s2)
            .accessibilityHidden(true)
    }
}
