import SwiftUI

/// 字典的注音：純文字一行（改版稿「字典 B」），不畫鍵帽。
/// 注音符號用次要字色、聲調放大加粗用主要字色；同一個音節的符號連在一起，音節之間空大約一個全形字寬，
/// 一眼看得出哪幾個符號是同一個字。照打字順序排（一聲沒有聲調）；一排放不下時整個音節換到下一行。
/// 讀螢幕軟體整串念一次注音
struct ZhuyinKeycaps: View {
    /// 小麥詞庫格式的讀音：音節以 - 連接，如「ㄑㄧㄝˊ-ㄐㄧˋ」（就是 UserDictionary.Word.reading）
    let reading: String
    /// 大號：點詞 sheet 用
    let large: Bool

    @ScaledMetric private var syllableGap: CGFloat

    init(reading: String, large: Bool = false) {
        self.reading = reading
        self.large = large
        // 音節間距約一個全形字寬：跟注音字的字級一起縮放（一般跟 subheadline 15、大號跟 title3 20）
        _syllableGap = ScaledMetric(
            wrappedValue: large ? Typo.title3.size : Typo.subheadline.size,
            relativeTo: large ? .title3 : .subheadline
        )
    }

    var body: some View {
        FlowLayout(spacing: syllableGap) {
            ForEach(Array(syllables.enumerated()), id: \.offset) { _, syllable in
                syllableText(syllable)
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.replacingOccurrences(of: "-", with: " "))
    }

    private var syllables: [Substring] {
        reading.split(separator: "-")
    }

    /// 一個音節一段字，聲調那個符號換大號粗體
    private func syllableText(_ syllable: Substring) -> Text {
        let text = syllable.reduce(Text(verbatim: "")) { $0 + symbolText($1) }
        // 一聲沒有聲調：補一個看不見的零寬字用聲調字級，行高跟有聲調的音節一樣，排在同一排時字的底線才對齊
        let hasTone = syllable.contains { PreviewKey.kind(of: $0) == "t" }
        let toneHeight = hasTone ? Text(verbatim: "") : Text(verbatim: "\u{200B}").font(toneFont)
        return (text + toneHeight).tracking(1)
    }

    private func symbolText(_ symbol: Character) -> Text {
        if PreviewKey.kind(of: symbol) == "t" {
            return Text(String(symbol)).font(toneFont).foregroundStyle(Ink.textPrimary)
        }
        return Text(String(symbol)).font(symbolFont).foregroundStyle(Ink.textSecondary)
    }

    /// 注音符號：一般跟 subheadline（設計稿的 19 點是 xxLarge 字級下的 subheadline）、大號跟 title3
    private var symbolFont: Font {
        (large ? Typo.title3 : Typo.subheadline).font.weight(.regular)
    }

    /// 聲調放大加粗：一般跟 body、大號跟 title2
    private var toneFont: Font {
        (large ? Typo.title2 : Typo.body).font.weight(.bold)
    }
}
