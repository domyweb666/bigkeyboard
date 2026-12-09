import SwiftUI

/// 注音鍵帽：讀音裡一個注音符號畫成一顆小鍵帽，配色照冷灰主題的鍵盤分區
/// （聲母白底加框、介音淡藍、韻母淡橘、聲調淡灰，聲調字放大加粗，跟鍵盤一樣），深色模式用冷灰的深色版。
/// 同一個音節的鍵帽靠緊、音節之間空開，照打字順序排（一聲沒有聲調鍵）；一排放不下時整個音節換到下一行。
/// 讀螢幕軟體整串念一次注音
struct ZhuyinKeycaps: View {
    /// 小麥詞庫格式的讀音：音節以 - 連接，如「ㄑㄧㄝˊ-ㄐㄧˋ」（就是 UserDictionary.Word.reading）
    let reading: String
    /// 大號：點詞 sheet 用
    let large: Bool

    @Environment(\.colorScheme) private var colorScheme
    @ScaledMetric private var height: CGFloat
    @ScaledMetric private var minWidth: CGFloat
    @ScaledMetric private var sidePadding: CGFloat

    init(reading: String, large: Bool = false) {
        self.reading = reading
        self.large = large
        // 畫布是 xxLarge 字級下量的（一般：高 26、最小寬 22、左右內距 5；大號：36、30、7）。
        // 這裡寫預設字級下的值，跟鍵帽字的字級一起縮放（一般跟 caption 12→16、大號跟 callout 16→20）
        let style: Font.TextStyle = large ? .callout : .caption
        _height = ScaledMetric(wrappedValue: large ? 28.8 : 19.5, relativeTo: style)
        _minWidth = ScaledMetric(wrappedValue: large ? 24 : 16.5, relativeTo: style)
        _sidePadding = ScaledMetric(wrappedValue: large ? 5.6 : 3.75, relativeTo: style)
    }

    var body: some View {
        // 音節之間：一般 8、大號 12；同一個音節裡的鍵帽：一般 2、大號 3
        FlowLayout(spacing: large ? Gap.s3 : Gap.s2) {
            ForEach(Array(syllables.enumerated()), id: \.offset) { _, syllable in
                HStack(spacing: large ? 3 : 2) {
                    ForEach(Array(syllable.enumerated()), id: \.offset) { _, symbol in
                        cap(symbol)
                    }
                }
            }
        }
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(reading.replacingOccurrences(of: "-", with: " "))
    }

    private var syllables: [[Character]] {
        reading.split(separator: "-").map { Array($0) }
    }

    private func cap(_ symbol: Character) -> some View {
        let zone = PreviewKey.kind(of: symbol)
        let shape = RoundedRectangle(cornerRadius: large ? Corner.sm : Corner.sm * 0.75)
        return Text(String(symbol))
            .font(font(tone: zone == "t"))
            .foregroundStyle(Color(uiColor: KeyboardTheme.color(colors.text)))
            .padding(.horizontal, sidePadding)
            .frame(minWidth: minWidth)
            .frame(height: height)
            .background {
                shape
                    .fill(Color(uiColor: KeyboardTheme.color(hex(zone))))
                    // 鍵帽的厚度：底部一條細暗帶
                    .overlay(alignment: .bottom) {
                        Rectangle()
                            .fill(Color.black.opacity(0.12))
                            .frame(height: large ? 2 : 1.5)
                    }
                    .clipShape(shape)
            }
            .overlay {
                // 聲母是白鍵，加一圈框才分得出跟白卡的邊界
                if zone == "k" {
                    shape.strokeBorder(Ink.fieldBorder, lineWidth: Metric.hairline)
                }
            }
    }

    /// 鍵帽字跟著系統字級縮放；聲調放大加粗（跟鍵盤一樣）
    private func font(tone: Bool) -> Font {
        if tone {
            return (large ? Typo.title3 : Typo.subheadline).font.weight(.bold)
        }
        return large ? Typo.callout.font.weight(.medium) : Typo.caption.font
    }

    /// 冷灰主題，跟著深淺色模式
    private var colors: KeyboardTheme.Colors {
        colorScheme == .dark ? KeyboardTheme.gray.dark : KeyboardTheme.gray.light
    }

    private func hex(_ zone: Character) -> Int {
        switch zone {
        case "t": colors.tone
        case "m": colors.medial
        case "f": colors.finals
        default: colors.key
        }
    }
}
