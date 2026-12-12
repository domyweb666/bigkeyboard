import SwiftUI

/// 主題頁的大預覽：一把照這款主題畫的 3D 注音鍵盤（SceneKit）。
/// 沒人碰時慢慢左右擺；拖可以轉（橫的轉方向、直的改傾斜，頁面不跟著捲）；點鍵帽會沉下去再彈回，
/// 出聲、震動照設定頁選的。轉過之後右上角出現「重置視角」鈕，按了轉回預設角度
struct ThemeKeyboard3D: View {
    let theme: KeyboardTheme
    let dark: Bool

    /// 寬比高。高度留到鍵盤轉成正面朝前也放得下
    private static let aspect: CGFloat = 1.9

    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    /// 被手指轉離預設角度了
    @State private var turned = false
    /// 「重置視角」按了幾次；3D 視圖看到數字變了就轉回去
    @State private var resets = 0

    var body: some View {
        ThemeKeyboard3DCanvas(theme: theme, dark: dark, reduceMotion: reduceMotion, resets: resets, turned: $turned)
            .aspectRatio(Self.aspect, contentMode: .fit)
            .overlay(alignment: .topTrailing) {
                if turned {
                    resetButton
                }
            }
            .animation(.easeOut(duration: DomyTokens.Motion.transition), value: turned)
    }

    /// 平常不出現、不佔版面；圓鈕看起來 36pt，能按的範圍 44pt
    private var resetButton: some View {
        Button {
            turned = false
            resets += 1
        } label: {
            Image(systemName: "arrow.counterclockwise")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Ink.textSecondary)
                .frame(width: Metric.buttonCompact, height: Metric.buttonCompact)
                .background(Ink.surfaceMuted, in: Circle())
                .frame(width: Metric.touch, height: Metric.touch, alignment: .topTrailing)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel("重置視角")
        .transition(.opacity)
    }
}

/// 把 UIKit 的 3D 視圖放進 SwiftUI
private struct ThemeKeyboard3DCanvas: UIViewRepresentable {
    let theme: KeyboardTheme
    let dark: Bool
    let reduceMotion: Bool
    let resets: Int
    @Binding var turned: Bool

    func makeUIView(context _: Context) -> ThemeKeyboard3DView {
        ThemeKeyboard3DView()
    }

    func updateUIView(_ view: ThemeKeyboard3DView, context _: Context) {
        view.onTurned = { turned = true }
        view.show(theme: theme, dark: dark)
        view.reduceMotion = reduceMotion
        view.reset(count: resets)
    }
}
