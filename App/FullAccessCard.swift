import SwiftUI
import UIKit

/// 還沒收到鍵盤的資料時，教你三步讓豆鍵開始工作：加入鍵盤、允許完全取用、按地球鍵切過來。
/// 完全取用是選用的：不開也能打字（審核指南 4.4.1），文案不能寫成必開。
/// App 偵測不到有沒有加入鍵盤，所以步驟只編號、不打勾
struct FullAccessCard: View {
    @Environment(\.colorScheme) private var colorScheme
    /// 步驟圓圈、地球鍵的大小。畫布是 xxLarge 字級下量的（圓圈 32；地球鍵 46×40），這裡寫預設字級下的值，
    /// 圓圈跟編號字（footnote 13→17）、地球鍵跟步驟標題（headline 17→21）一起縮放
    @ScaledMetric(relativeTo: .footnote) private var badge: CGFloat = 24.5
    @ScaledMetric(relativeTo: .headline) private var globeWidth: CGFloat = 37
    @ScaledMetric(relativeTo: .headline) private var globeHeight: CGFloat = 32.5

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            Text("讓豆鍵開始工作")
                .font(Typo.title3.font)
                .foregroundStyle(Ink.textPrimary)
                .accessibilityAddTraits(.isHeader)
            VStack(alignment: .leading, spacing: Gap.s3 + Gap.s1 / 2) {
                step(1, filled: true) {
                    stepTitle("加入豆鍵鍵盤")
                    stepDetail("設定 → 豆鍵 → 鍵盤 → 打開「豆鍵」")
                    SettingsSwitchSketch(title: "豆鍵")
                }
                step(2, filled: false) {
                    HStack(alignment: .firstTextBaseline, spacing: Gap.s2) {
                        stepTitle("允許完全取用")
                        DomyPill(text: "選用", tone: .muted)
                    }
                    stepDetail(Self.reason)
                    SettingsSwitchSketch(title: "允許完全取用")
                }
                step(3, filled: true, alignment: .center) {
                    HStack(spacing: Gap.s3) {
                        globeKey
                        stepTitle("打字時按地球鍵，切到豆鍵")
                    }
                }
            }
            .padding(.top, Gap.s3)
            Button("前往設定") {
                AppSettings.open()
            }
            .buttonStyle(DomyButtonStyle())
            .padding(.top, Gap.s4)
        }
        .padding(Gap.s5)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.surface, in: RoundedRectangle(cornerRadius: Corner.xxl))
        .domyShadow(DomyTokens.Elevation.level1)
    }

    private static let reason = "不開也能用豆鍵打字；開了才會自動學詞、換主題、存剪貼簿。"
        + "豆鍵預設不連網，字典只存在這支手機上；在設定打開 iCloud 同步，才會存到你自己的 iCloud。"

    /// 一步：左邊圓圈編號（filled＝產品色實底白字，否則淡底深字），右邊內容
    private func step<Content: View>(
        _ number: Int,
        filled: Bool,
        alignment: VerticalAlignment = .firstTextBaseline,
        @ViewBuilder content: () -> Content
    ) -> some View {
        HStack(alignment: alignment, spacing: Gap.s3) {
            Text("\(number)")
                .font(Typo.footnote.font.weight(.bold))
                .foregroundStyle(filled ? Brand.theme.onAccent : Brand.theme.strong)
                .frame(width: badge, height: badge)
                .background(filled ? Brand.theme.accent : Brand.theme.soft, in: Circle())
            VStack(alignment: .leading, spacing: 0) {
                content()
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    private func stepTitle(_ text: String) -> some View {
        Text(text)
            .font(Typo.headline.font)
            .foregroundStyle(Ink.textPrimary)
    }

    private func stepDetail(_ text: String) -> some View {
        Text(text)
            .font(Typo.footnote.font)
            .foregroundStyle(Ink.textSecondary)
    }

    /// 地球鍵：冷灰主題的功能鍵樣子（跟注音鍵帽一樣底部一條細暗帶當厚度），只是示意
    private var globeKey: some View {
        let colors = colorScheme == .dark ? KeyboardTheme.gray.dark : KeyboardTheme.gray.light
        let shape = RoundedRectangle(cornerRadius: Corner.sm)
        return Image(systemName: "globe")
            .font(Typo.title3.font.weight(.regular))
            .foregroundStyle(Color(uiColor: KeyboardTheme.color(colors.text)))
            .frame(width: globeWidth, height: globeHeight)
            .background {
                shape
                    .fill(Color(uiColor: KeyboardTheme.color(colors.function)))
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(Color.black.opacity(0.12))
                            .frame(height: 2)
                    }
                    .clipShape(shape)
            }
            .accessibilityHidden(true)
    }
}

/// 一小塊 iOS 設定列的樣子：左邊名稱、右邊開著的綠色開關。只是示意圖，不能按，讀螢幕軟體跳過
private struct SettingsSwitchSketch: View {
    let title: String

    var body: some View {
        HStack(spacing: Gap.s2) {
            Text(title)
                .font(Typo.footnote.font)
                .foregroundStyle(Ink.textPrimary)
            Spacer(minLength: 0)
            // iOS 26 開關的樣子（畫布量的 63×28、圓鈕 37×24）；系統開關不跟字級縮放，這裡也固定
            Capsule()
                .fill(Color(uiColor: .systemGreen))
                .frame(width: 63, height: 28)
                .overlay(alignment: .trailing) {
                    Capsule()
                        .fill(Color.white)
                        .frame(width: 37, height: 24)
                        .shadow(color: Color.black.opacity(0.12), radius: 1, y: 1)
                        .padding(.trailing, 2)
                }
        }
        .padding(.leading, Gap.s3 + Gap.s1 / 2)
        .padding(.trailing, Gap.s2 + Gap.s1 / 2)
        .padding(.vertical, Gap.s1 / 2)
        .frame(minHeight: Gap.s8 + Gap.s2)
        .background(Color(uiColor: .tertiarySystemFill), in: RoundedRectangle(cornerRadius: Corner.md))
        .padding(.top, Gap.s2)
        .accessibilityHidden(true)
    }
}
