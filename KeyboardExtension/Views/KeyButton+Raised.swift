import UIKit

/// 立體鍵帽的側邊：用鍵帽自己那層的影子畫（不模糊、實色、往下偏），不多加圖層。
/// 平的鍵帽（raised 關著）影子照原本：1 點淡影，深色模式濃一點。描邊也在這裡畫（顏色跟深淺色走）
extension KeyButton {
    /// 側邊的顏色、露出多高。鍵色換了（⇧ 亮暗）、深淺色切了都要重算：影子的顏色不會自己跟著變。
    /// 把影子關掉的按鈕（候選字、剪貼簿）不動
    func refreshEdge() {
        if outlineWidth > 0 {
            layer.borderWidth = outlineWidth
            layer.borderColor = SamsungTheme.keyText.resolvedColor(with: traitCollection)
                .withAlphaComponent(SamsungTheme.keyOutlineAlpha).cgColor
        }
        guard raised else {
            if layer.shadowOpacity > 0 {
                layer.shadowOpacity = traitCollection.userInterfaceStyle == .dark ? 0.35 : 0.12
            }
            return
        }
        layer.shadowColor = edgeColor.cgColor
        layer.shadowOpacity = 1
        if !looksPressed {
            layer.shadowOffset = CGSize(width: 0, height: SamsungTheme.keyEdgeHeight)
        }
    }

    /// 側邊跟著鍵帽收起來、長回去。影子的位移不在 UIView 動畫會帶的屬性裡，自己加一段，秒數跟鍵帽一樣
    func moveEdge(pressed: Bool, seconds: TimeInterval) {
        let height = SamsungTheme.keyEdgeHeight - (pressed ? SamsungTheme.keyTravel : 0)
        let move = CABasicAnimation(keyPath: "shadowOffset")
        move.fromValue = NSValue(cgSize: (layer.presentation() ?? layer).shadowOffset)
        move.duration = seconds
        move.timingFunction = CAMediaTimingFunction(name: .easeOut)
        layer.shadowOffset = CGSize(width: 0, height: height)
        layer.add(move, forKey: "shadowOffset")
    }

    /// 鍵色壓暗：每款主題、每個分區的側邊都從自己的鍵色算，不另外配色
    private var edgeColor: UIColor {
        var hue: CGFloat = 0
        var saturation: CGFloat = 0
        var brightness: CGFloat = 0
        var alpha: CGFloat = 0
        normalColor.resolvedColor(with: traitCollection)
            .getHue(&hue, saturation: &saturation, brightness: &brightness, alpha: &alpha)
        return UIColor(
            hue: hue,
            saturation: saturation,
            brightness: brightness * SamsungTheme.keyEdgeBrightness,
            alpha: alpha
        )
    }
}
