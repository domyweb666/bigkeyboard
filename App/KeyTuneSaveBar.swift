import SwiftUI

/// 起點、按鍵聲那兩顆膠囊鈕
struct KeyTuneChip<Content: View>: View {
    @ViewBuilder let content: Content

    var body: some View {
        HStack(spacing: Gap.s2) {
            content
            Spacer(minLength: 0)
            Image(systemName: "chevron.down")
                .font(.footnote.weight(.semibold))
                .foregroundStyle(Ink.textTertiary)
                .accessibilityHidden(true)
        }
        .font(Typo.callout.font.weight(.regular))
        .foregroundStyle(Ink.textPrimary)
        .padding(.horizontal, Gap.s4)
        .frame(maxWidth: .infinity, minHeight: Metric.touch)
        .background(Ink.surface, in: Capsule())
        .overlay {
            Capsule()
                .strokeBorder(Ink.separator, lineWidth: Metric.hairline)
        }
    }
}

/// 最下面固定的兩顆：還原起點、存成我的軸（起點是我的軸就是「存回」）。我的軸滿了寫一行為什麼按不了
struct KeyTuneSaveBar: View {
    let start: KeyTuneStart
    let changed: Bool
    let saved: [KeyHapticSavedFeel]
    let restore: () -> Void
    let save: () -> Void

    private static let fullNote = "我的軸最多 \(KeyHapticSavedFeel.limit) 把。到「選擇機械軸」長按一把刪掉，才存得下新的。"

    private var updatesMine: Bool {
        guard let id = start.mineID else { return false }
        return saved.contains { $0.id == id }
    }

    private var isFull: Bool {
        !updatesMine && saved.count >= KeyHapticSavedFeel.limit
    }

    var body: some View {
        VStack(spacing: Gap.s2) {
            if isFull {
                Text(Self.fullNote)
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            ViewThatFits(in: .horizontal) {
                HStack(spacing: Gap.s3) {
                    buttons
                }
                VStack(spacing: Gap.s2) {
                    buttons
                }
            }
        }
        .padding(.horizontal, Metric.screenMargin)
        .padding(.vertical, Gap.s3)
        .background(Brand.theme.canvas.opacity(0.94))
        .overlay(alignment: .top) {
            Rectangle()
                .fill(Ink.separator)
                .frame(height: Metric.hairline)
        }
    }

    @ViewBuilder private var buttons: some View {
        Button("還原\(start.name)") {
            restore()
        }
        .buttonStyle(DomyButtonStyle(kind: .secondary))
        .disabled(!changed)
        Button(updatesMine ? "存回\(start.name)" : "存成我的軸") {
            save()
        }
        .buttonStyle(DomyButtonStyle())
        .disabled(isFull || (updatesMine && !changed))
    }
}
