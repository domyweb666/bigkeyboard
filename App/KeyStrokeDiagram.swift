import SwiftUI

/// 再細調的四段：照一次按鍵的先後，觸底前 → 觸底 → 回頂前 → 回頂
enum KeyStrokeSegment: Int, CaseIterable, Identifiable {
    case pre
    case bottom
    case releasePre
    case top

    var id: Int {
        rawValue
    }

    var title: String {
        switch self {
        case .pre: "觸底前"
        case .bottom: "觸底"
        case .releasePre: "回頂前"
        case .top: "回頂"
        }
    }

    /// 格子裡那一個字：前面那一下寫凸點、喀、無；觸底、回頂寫輕、中、強（力道 0 寫無）
    func value(in tuning: KeyHapticTuning) -> String {
        switch self {
        case .pre: Self.preValue(tuning.pre)
        case .bottom: Self.strength(tuning.letter.intensity)
        case .releasePre: Self.preValue(tuning.releasePre)
        case .top: Self.strength(tuning.release.intensity)
        }
    }

    private static func preValue(_ pre: KeyHapticTuning.Pre) -> String {
        pre.isActive ? pre.kind.title : "無"
    }

    private static func strength(_ intensity: Double) -> String {
        switch intensity {
        case 0.8...: "強"
        case 0.45...: "中"
        case 0.01...: "輕"
        default: "無"
        }
    }
}

/// 再細調最上面的行程圖（改版稿方向 B）：一條線畫鍵從頂往下、到底、彈回頂，
/// 手指會摸到的每一下畫成圓點和底下的小柱子：柱子越高震越大、顏色越淺越悶；
/// 觸底前、回頂前有凸點或喀才畫，旁邊標隔幾毫秒。底下四格點哪格，就調哪一段。
/// 圖照設計稿 330×150 的座標畫，跟著寬度縮放
struct KeyStrokeDiagram: View {
    let tuning: KeyHapticTuning
    @Binding var segment: KeyStrokeSegment

    var body: some View {
        VStack(alignment: .leading, spacing: Gap.s2) {
            Text("按一下鍵，手指會摸到這幾下")
                .font(Typo.footnote.font.weight(.semibold))
                .foregroundStyle(Ink.textSecondary)
            KeyStrokeCurve(tuning: tuning, segment: segment)
                .aspectRatio(330 / 150, contentMode: .fit)
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(description)
            HStack(spacing: Gap.s1) {
                ForEach(KeyStrokeSegment.allCases) { item in
                    column(item)
                }
            }
        }
        .padding(Gap.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.surface, in: RoundedRectangle(cornerRadius: Corner.xl))
    }

    private func column(_ item: KeyStrokeSegment) -> some View {
        let on = item == segment
        return Button {
            segment = item
        } label: {
            VStack(spacing: 0) {
                Text(item.title)
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
                Text(item.value(in: tuning))
                    .font(Typo.headline.font)
                    .foregroundStyle(Ink.textPrimary)
            }
            .padding(.vertical, Gap.s2)
            .frame(maxWidth: .infinity, minHeight: Metric.touch)
            .background(on ? Brand.theme.soft : Brand.theme.canvas, in: RoundedRectangle(cornerRadius: Corner.md))
            .overlay {
                if on {
                    RoundedRectangle(cornerRadius: Corner.md)
                        .strokeBorder(Brand.theme.accent, lineWidth: 2)
                }
            }
            .contentShape(RoundedRectangle(cornerRadius: Corner.md))
        }
        .buttonStyle(.plain)
        .accessibilityLabel("\(item.title)：\(item.value(in: tuning))")
        .accessibilityAddTraits(on ? .isSelected : [])
    }

    /// 唸給 VoiceOver 聽的：按下、放開各震幾下
    private var description: String {
        var parts = ["按鍵行程圖"]
        if tuning.pre.isActive {
            parts.append("到底前先一個\(tuning.pre.kind.title)")
        }
        parts.append("到底震一下，\(KeyStrokeSegment.bottom.value(in: tuning))")
        if tuning.releasePre.isActive {
            parts.append("回頂前一個\(tuning.releasePre.kind.title)")
        }
        let top = KeyStrokeSegment.top.value(in: tuning)
        parts.append(top == "無" ? "回頂不震" : "回頂震一下，\(top)")
        return parts.joined(separator: "，")
    }
}

/// 行程圖本身（Canvas 畫）。座標照設計稿 330×150
private struct KeyStrokeCurve: View {
    let tuning: KeyHapticTuning
    let segment: KeyStrokeSegment

    private static let width: CGFloat = 330
    private static let height: CGFloat = 150
    /// 柱子的底、最高多高
    private static let base: CGFloat = 142
    private static let barMax: CGFloat = 32
    /// 每一下在線上的位置：觸底前、觸底、回頂前、回頂
    private static let points: [KeyStrokeSegment: CGPoint] = [
        .pre: CGPoint(x: 72, y: 47),
        .bottom: CGPoint(x: 124, y: 92),
        .releasePre: CGPoint(x: 205, y: 74),
        .top: CGPoint(x: 290, y: 26),
    ]

    var body: some View {
        Canvas { context, size in
            let at = Scale(sx: size.width / Self.width, sy: size.height / Self.height)
            drawGrid(context, at, size: size)
            let line = StrokeStyle(lineWidth: 2.5, lineCap: .round)
            context.stroke(curve(at), with: .color(Ink.textPrimary), style: line)
            let floor = Path { path in
                path.move(to: at(0, Self.base))
                path.addLine(to: at(Self.width, Self.base))
            }
            context.stroke(floor, with: .color(Ink.separator))
            drawPre(context, tuning.pre, .pre, to: .bottom, at)
            drawPre(context, tuning.releasePre, .releasePre, to: .top, at)
            drawTap(context, tuning.letter, .bottom, halo: 12, at)
            drawTap(context, tuning.release, .top, halo: 9, at)
        }
    }

    /// 設計稿座標換成畫面上的點
    private struct Scale {
        let sx: CGFloat
        let sy: CGFloat

        func callAsFunction(_ x: CGFloat, _ y: CGFloat) -> CGPoint {
            CGPoint(x: x * sx, y: y * sy)
        }
    }

    /// 選中那一格的底色、四段的虛線、「鍵在頂」「到底」
    private func drawGrid(_ context: GraphicsContext, _ at: Scale, size: CGSize) {
        let column = Self.width / 4
        let x = CGFloat(segment.rawValue) * column
        let rect = CGRect(x: x * at.sx, y: 0, width: column * at.sx, height: size.height)
        context.fill(Path(roundedRect: rect, cornerRadius: Corner.md), with: .color(Brand.theme.soft.opacity(0.7)))
        var dashes = Path()
        for index in 1 ... 3 {
            dashes.move(to: at(CGFloat(index) * column, 4))
            dashes.addLine(to: at(CGFloat(index) * column, 146))
        }
        context.stroke(dashes, with: .color(Ink.separator), style: StrokeStyle(lineWidth: 1, dash: [3, 4]))
        context.draw(label("鍵在頂"), at: at(4, 16), anchor: .leading)
        context.draw(label("到底"), at: at(4, 104), anchor: .leading)
    }

    /// 鍵的行程：從頂往下、到底停一下、彈回頂（設計稿的曲線，S 段的第一個控制點已經換算好）
    private func curve(_ at: Scale) -> Path {
        Path { path in
            path.move(to: at(0, 26))
            path.addCurve(to: at(82, 58), control1: at(30, 26), control2: at(60, 30))
            path.addCurve(to: at(124, 92), control1: at(104, 86), control2: at(110, 92))
            path.addLine(to: at(165, 92))
            path.addCurve(to: at(230, 50), control1: at(190, 92), control2: at(210, 70))
            path.addCurve(to: at(290, 26), control1: at(250, 30), control2: at(270, 26))
            path.addLine(to: at(330, 26))
        }
    }

    /// 觸底、回頂那一下：線上的圓點、底下的柱子。力道 0 只在底線畫一個灰點
    private func drawTap(
        _ context: GraphicsContext,
        _ tap: KeyHapticTuning.Tap,
        _ item: KeyStrokeSegment,
        halo: CGFloat,
        _ at: Scale
    ) {
        guard let point = Self.points[item] else { return }
        guard tap.intensity > 0 else {
            drawEmpty(context, x: point.x, at)
            return
        }
        let color = Self.color(sharpness: tap.sharpness)
        let center = at(point.x, point.y)
        context.fill(Path(ellipseIn: square(center, halo * at.sx)), with: .color(color.opacity(0.18)))
        context.fill(Path(ellipseIn: square(center, halo / 2 * at.sx)), with: .color(color))
        drawBar(context, x: point.x, intensity: tap.intensity, color: color, at)
    }

    /// 觸底前、回頂前那一下：有凸點或喀才畫（淺綠圓點、柱子），再標到下一下隔幾毫秒
    private func drawPre(
        _ context: GraphicsContext,
        _ pre: KeyHapticTuning.Pre,
        _ item: KeyStrokeSegment,
        to next: KeyStrokeSegment,
        _ at: Scale
    ) {
        guard let point = Self.points[item], let target = Self.points[next] else { return }
        guard pre.isActive else {
            drawEmpty(context, x: point.x, at)
            return
        }
        let color = Self.color(sharpness: pre.sharpness)
        let center = at(point.x, point.y)
        context.fill(Path(ellipseIn: square(center, 10 * at.sx)), with: .color(Brand.theme.bright.opacity(0.35)))
        context.fill(Path(ellipseIn: square(center, 5 * at.sx)), with: .color(Brand.theme.bright))
        context.stroke(Path(ellipseIn: square(center, 5 * at.sx)), with: .color(Brand.theme.accent), lineWidth: 1.5)
        drawBar(context, x: point.x, intensity: pre.intensity, color: color, at)
        // 「隔 N 毫秒」：兩下之間的括號
        let bracket = Path { path in
            path.move(to: at(point.x, 120))
            path.addLine(to: at(point.x, 116))
            path.addLine(to: at(target.x, 116))
            path.addLine(to: at(target.x, 120))
        }
        context.stroke(bracket, with: .color(Brand.theme.strong), lineWidth: 1.5)
        let gap = label("隔 \(Int(pre.gapMs.rounded())) 毫秒", color: Brand.theme.strong)
        context.draw(gap, at: at((point.x + target.x) / 2, 110), anchor: .bottom)
    }

    private func drawBar(
        _ context: GraphicsContext,
        x: CGFloat,
        intensity: Double,
        color: Color,
        _ at: Scale
    ) {
        let height = max(CGFloat(intensity) * Self.barMax, 3)
        let top = at(x - 5, Self.base - height)
        let bottom = at(x + 5, Self.base)
        let rect = CGRect(x: top.x, y: top.y, width: bottom.x - top.x, height: bottom.y - top.y)
        context.fill(Path(roundedRect: rect, cornerRadius: 2 * at.sx), with: .color(color))
    }

    /// 沒有這一下：底線上一個灰點
    private func drawEmpty(_ context: GraphicsContext, x: CGFloat, _ at: Scale) {
        let center = at(x, 140)
        context.fill(Path(ellipseIn: square(center, 2)), with: .color(Ink.textTertiary))
    }

    private func square(_ center: CGPoint, _ radius: CGFloat) -> CGRect {
        CGRect(x: center.x - radius, y: center.y - radius, width: radius * 2, height: radius * 2)
    }

    private func label(_ text: String, color: Color = Ink.textSecondary) -> Text {
        Text(text)
            .font(Typo.caption.font)
            .foregroundStyle(color)
    }

    /// 越悶顏色越淺：銳利度 0 是三成濃、1 是全濃
    private static func color(sharpness: Double) -> Color {
        Brand.theme.accent.opacity(0.3 + 0.7 * sharpness)
    }
}
