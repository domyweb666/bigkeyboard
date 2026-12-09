import SwiftUI
import UIKit

/// 點字典裡的一個詞跳出來的 sheet：詞、大號注音鍵帽、來源和最後用到的時間，可以複製或從字典刪除
struct WordDetailSheet: View {
    let word: UserDictionary.Word
    /// 按「從字典刪除」時呼叫，跟左滑刪除同一個刪法；刪完 sheet 自己收起
    let onDelete: () -> Void

    @Environment(\.dismiss) private var dismiss
    /// 按過幾次複製：每按一次震一下；按鈕字換成「已複製」兩秒
    @State private var copies = 0
    @State private var copied = false

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                Text(word.text)
                    .font(Typo.largeTitle.font)
                    .foregroundStyle(Ink.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                ZhuyinKeycaps(reading: word.reading, large: true)
                    .padding(.top, Gap.s3 + Gap.s1 / 2)
                info
                    .padding(.top, Gap.s6 + Gap.s1)
                actions
                    .padding(.top, Gap.s8)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.horizontal, Metric.screenMargin)
            .padding(.top, Gap.s8 + Gap.s2)
            .padding(.bottom, Gap.s5)
        }
        .scrollBounceBehavior(.basedOnSize)
        .sensoryFeedback(.success, trigger: copies)
        .presentationDetents([.medium, .large])
        .domySheet()
    }

    /// 細框卡：來源、最後用到
    private var info: some View {
        VStack(spacing: 0) {
            infoRow("來源") {
                HStack(spacing: Gap.s1 + Gap.s1 / 2) {
                    Image(systemName: word.source == .auto ? "sparkle" : "pencil")
                        .foregroundStyle(word.source == .auto ? Brand.theme.accent : Ink.textSecondary)
                        .accessibilityHidden(true)
                    Text(word.source == .auto ? "自動學到" : "手動加入")
                }
            }
            DomyDivider()
            infoRow("最後用到") {
                Text(Self.lastUsed(word.updated))
            }
        }
        .padding(.horizontal, Gap.s4)
        .overlay {
            RoundedRectangle(cornerRadius: Corner.lg)
                .stroke(Ink.separator, lineWidth: Metric.hairline)
        }
    }

    private func infoRow<Value: View>(_ title: String, @ViewBuilder value: () -> Value) -> some View {
        HStack(spacing: Gap.s3) {
            Text(title)
                .foregroundStyle(Ink.textPrimary)
            Spacer(minLength: 0)
            value()
                .foregroundStyle(Ink.textSecondary)
        }
        .font(Typo.body.font)
        .frame(minHeight: Metric.row)
        .accessibilityElement(children: .combine)
    }

    /// 兩顆並排；字大到並排放不下就上下疊
    private var actions: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Gap.s3) {
                copyButton
                deleteButton
            }
            VStack(spacing: Gap.s3) {
                copyButton
                deleteButton
            }
        }
    }

    private var copyButton: some View {
        Button {
            UIPasteboard.general.string = word.text
            copies += 1
            let mine = copies
            withAnimation { copied = true }
            Task {
                try? await Task.sleep(for: .seconds(2))
                // 兩秒內又按了一次：等那次的兩秒
                if copies == mine {
                    withAnimation { copied = false }
                }
            }
        } label: {
            Text(copied ? "已複製" : "複製")
        }
        .buttonStyle(DomyButtonStyle(kind: .secondary))
    }

    private var deleteButton: some View {
        Button("從字典刪除") {
            onDelete()
            dismiss()
        }
        .buttonStyle(DomyButtonStyle(kind: .destructive))
    }

    /// 今天、昨天寫「今天 14:02」；更早的寫日期和時間。時間格式（12／24 小時）跟著系統設定
    private static func lastUsed(_ date: Date) -> String {
        let calendar = Calendar.current
        let time = date.formatted(date: .omitted, time: .shortened)
        if calendar.isDateInToday(date) {
            return "今天 \(time)"
        }
        if calendar.isDateInYesterday(date) {
            return "昨天 \(time)"
        }
        return date.formatted(.dateTime.month().day().hour().minute())
    }
}
