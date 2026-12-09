import SwiftUI
import UIKit

/// 點主題卡跳出來的詳情：右上切淺色／深色，整把 3D 注音鍵盤照這款主題畫（可以轉可以按），
/// 下面是名稱、說明，最下面一顆照狀態變字的按鈕（使用中／換成這款／買下這款）。
/// 換上或買到之後 sheet 留著，按鈕當場變成停用的「使用中」，看得到換好了；往下拉就關
struct ThemeDetailSheet: View {
    let theme: KeyboardTheme
    let status: ThemeStatus
    /// 購買進行中：整張先不能點
    let busy: Bool
    /// 購買結果的提示（等待確認、失敗）。sheet 開著時主題頁那層跳不出提示框，由這裡跳
    let message: String
    @Binding var messageShown: Bool
    /// 按下面那顆按鈕：擁有的換上、沒買的購買、價格沒載到的重試
    let action: () -> Void

    /// 預覽看淺色還是深色，打開時跟著目前的外觀
    @State private var dark: Bool
    /// 主題名的字級，跟著系統字級放大（字體是這款主題自己的，不能用 Typo 的 Font）
    @ScaledMetric(relativeTo: .title2) private var nameSize = Typo.title2.size

    init(
        theme: KeyboardTheme,
        status: ThemeStatus,
        dark: Bool,
        busy: Bool,
        message: String,
        messageShown: Binding<Bool>,
        action: @escaping () -> Void
    ) {
        self.theme = theme
        self.status = status
        self.busy = busy
        self.message = message
        _messageShown = messageShown
        self.action = action
        _dark = State(initialValue: dark)
    }

    var body: some View {
        // 跟「新功能」卡一樣：內容放進捲動區（字放大時才捲得到），按鈕固定在底下。
        // sheet 高度由 presentationDetents 定死，換深淺色、買完按鈕變字都不會讓 sheet 跳
        VStack(spacing: Gap.s4) {
            ScrollView {
                VStack(alignment: .leading, spacing: 0) {
                    appearancePicker
                        .frame(maxWidth: .infinity, alignment: .trailing)
                    // 寬度跟著 sheet，高度照固定寬高比算，換主題、換深淺都不變
                    ThemeKeyboard3D(theme: theme, dark: dark)
                        .padding(.top, Gap.s5)
                    Text(theme.name)
                        .font(Font(theme.font(ofSize: nameSize) as CTFont))
                        .foregroundStyle(Ink.textPrimary)
                        .accessibilityAddTraits(.isHeader)
                        .padding(.top, Gap.s6 + Gap.s1)
                    Text(theme.summary)
                        .font(Typo.subheadline.font)
                        .foregroundStyle(Ink.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                        .padding(.top, Gap.s1 + Gap.s1 / 2)
                }
                .padding(.top, Gap.s6)
            }
            .scrollBounceBehavior(.basedOnSize)
            actionButton
        }
        .padding(.horizontal, Metric.screenMargin)
        .padding(.bottom, Gap.s6)
        .background(Ink.surface)
        .disabled(busy)
        .alert(message, isPresented: $messageShown) {
            Button("好") {}
        }
        .presentationDetents([.fraction(0.7), .large])
        .domySheet()
    }

    /// 右上角「淺色｜深色」：只換預覽的深淺，不動 App 的外觀
    private var appearancePicker: some View {
        DomySegmented {
            DomyFilterChip(title: "淺色", icon: "sun.max", selected: !dark, inSegment: true) {
                dark = false
            }
            DomyFilterChip(title: "深色", icon: "moon", selected: dark, inSegment: true) {
                dark = true
            }
        }
        .fixedSize()
        .accessibilityElement(children: .contain)
        .accessibilityLabel("預覽淺色或深色")
    }

    @ViewBuilder private var actionButton: some View {
        switch status {
        case .inUse:
            Button("使用中") {}
                .buttonStyle(DomyButtonStyle())
                .disabled(true)
        case .owned:
            Button("換成這款") {
                action()
            }
            .buttonStyle(DomyButtonStyle())
        case let .price(price):
            VStack(spacing: Gap.s3) {
                Button("買下這款　\(price)") {
                    action()
                }
                .buttonStyle(DomyButtonStyle())
                Text("一次買斷，換手機用「恢復購買」拿回來")
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
                    .multilineTextAlignment(.center)
            }
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: Metric.button)
                .accessibilityLabel("價格載入中")
        case .unavailable:
            Button {
                action()
            } label: {
                Label("價格沒載入，點一下重試", systemImage: "arrow.clockwise")
            }
            .buttonStyle(DomyButtonStyle(kind: .secondary))
        }
    }
}
