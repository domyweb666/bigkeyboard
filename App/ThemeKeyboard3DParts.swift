import SceneKit
import UIKit

/// 3D 預覽裡的一顆鍵擺在哪、多寬。長度單位：一般鍵的寬 = 1（跟 three.js 原型同一把尺）
struct Keyboard3DSlot {
    let key: PreviewKey
    /// 鍵的中心。底板正中間是原點，x 往右、y 往上
    let center: CGPoint
    let width: CGFloat

    /// 功能鍵和空白鍵：聲音包播比較低的那幾聲（跟鍵盤一樣，注音和標點以外都算大鍵）
    var isBigKey: Bool {
        key.zone == "x" || width > 2
    }

    var isDelete: Bool {
        key.icon == "delete.left"
    }
}

/// 3D 鍵盤預覽的零件：鍵位、鍵帽形狀、鍵面字的貼圖。尺寸照原型（鍵高 1.1、鍵距 0.12、排距 1.22）
enum ThemeKeyboard3DParts {
    static let keyHeight: CGFloat = 1.1
    static let gap: CGFloat = 0.12
    /// 上一排中心到下一排中心
    static let rowPitch: CGFloat = 1.22
    static let keyDepth: CGFloat = 0.5
    static let keyChamfer: CGFloat = 0.06
    static let traySize = CGSize(width: 13.3, height: 7)
    static let trayDepth: CGFloat = 0.5
    /// 分區代號：k 字鍵、t 聲調、m 介音、f 韻母、x 功能鍵
    static let zones: [Character] = ["k", "t", "m", "f", "x"]

    /// 鍵面字的貼圖，一個長度單位畫幾個像素。畫面上一單位約 22pt（3 倍螢幕 66 像素），留將近兩倍，斜著看才不糊
    private static let pixelsPerUnit: CGFloat = 128
    /// 平面預覽（ThemeKeyboardPreview）的鍵高，單位 pt。字級、圓角都照平面預覽的數字，乘上比例換算過來
    private static let flatKeyHeight: CGFloat = 34
    /// 畫過的貼圖。記憶體吃緊時系統會自己清掉，要用再畫
    private static let textures = NSCache<NSString, UIImage>()

    /// 鍵位照平面預覽那一份（跟真鍵盤一致）：11 顆的排撐滿，10 顆的排用同樣的鍵寬置中，底排照比例撐滿
    static let slots: [Keyboard3DSlot] = {
        let rowWidth = 11 + gap * 10
        var slots: [Keyboard3DSlot] = []
        for (rowIndex, row) in ThemeKeyboardPreview.rows.enumerated() {
            let units = row.reduce(0) { $0 + $1.width }
            let gaps = gap * CGFloat(row.count - 1)
            let unit = units > 10 ? (rowWidth - gaps) / units : 1
            var x = -(units * unit + gaps) / 2
            for key in row {
                let width = key.width * unit
                let center = CGPoint(x: x + width / 2, y: (2 - CGFloat(rowIndex)) * rowPitch)
                slots.append(Keyboard3DSlot(key: key, center: center, width: width))
                x += width + gap
            }
        }
        return slots
    }()

    /// 有倒角的圓角厚片（鍵帽、底板都是這個）：躺在 xy 平面上，厚度沿 z，正中間是原點
    static func slab(size: CGSize, radius: CGFloat, depth: CGFloat, chamfer: CGFloat) -> SCNGeometry {
        let rect = CGRect(x: -size.width / 2, y: -size.height / 2, width: size.width, height: size.height)
        let path = UIBezierPath(roundedRect: rect, cornerRadius: radius)
        // 曲線要切多細。預設 0.6 是給以 pt 為單位的路徑用的，這裡一顆鍵才 1 寬，不調小圓角會變成切角
        path.flatness = 0.002
        let shape = SCNShape(path: path, extrusionDepth: depth)
        // 上下兩面的邊都倒角：只倒一面要先弄清楚 SceneKit 說的「正面」是哪一面，沒辦法編譯來試；
        // 鍵帽底部埋在底板裡，多倒的那一面看不到
        shape.chamferMode = .both
        shape.chamferRadius = chamfer
        return shape
    }

    /// 鍵帽圓角照主題的，換算成這裡的單位。平面預覽最多 10pt（鍵才 34pt 高），這裡一樣
    static func cornerRadius(of theme: KeyboardTheme) -> CGFloat {
        min(theme.cornerRadius, 10) * keyHeight / flatKeyHeight
    }

    /// 這一區的鍵帽顏色
    static func hex(_ zone: Character, in colors: KeyboardTheme.Colors) -> Int {
        switch zone {
        case "t": colors.tone
        case "m": colors.medial
        case "f": colors.finals
        case "x": colors.function
        default: colors.key
        }
    }

    /// 鍵面字的貼圖：透明底、白色的字或圖示，顏色由材質另外乘上去（換深淺色、換到同一種字體的主題都不用重畫）。
    /// 字體照主題（豆漿明體、紅豆楷書；App 啟動時已經從鍵盤擴充借來註冊，讀不到就是系統字）。
    /// 字的大小是鍵盤的一部分，寫死、不跟系統的字級設定。同一個字、同一種字體只畫一次
    static func label(for slot: Keyboard3DSlot, theme: KeyboardTheme) -> UIImage {
        let key = slot.key
        let scale = keyHeight * pixelsPerUnit / flatKeyHeight
        let font = theme.font(ofSize: fontSize(key) * scale, bold: key.zone == "t")
        let size = CGSize(
            width: (slot.width * pixelsPerUnit).rounded(),
            height: (keyHeight * pixelsPerUnit).rounded()
        )
        // 圖示不分字體，每款主題共用同一張
        let face = key.icon == nil ? font.fontName : "symbol"
        let name = "\(key.icon ?? key.label)|\(face)|\(Int(size.width))" as NSString
        if let drawn = textures.object(forKey: name) {
            return drawn
        }
        let format = UIGraphicsImageRendererFormat.preferred()
        // 尺寸已經是像素了，不要再乘螢幕倍數；也不用廣色域（白字而已，省一半記憶體）
        format.scale = 1
        format.opaque = false
        format.preferredRange = .standard
        let image = UIGraphicsImageRenderer(size: size, format: format).image { _ in
            if let icon = key.icon {
                drawIcon(icon, pointSize: 13 * scale, in: size)
            } else {
                drawText(key.label, font: font, in: size)
            }
        }
        textures.setObject(image, forKey: name)
        return image
    }

    /// 字級照平面預覽：聲調放大（跟真鍵盤一樣）；兩個字以上的功能鍵縮小
    private static func fontSize(_ key: PreviewKey) -> CGFloat {
        if key.zone == "t" {
            return 20
        }
        return key.label.count > 1 ? 11 : 16
    }

    private static func drawText(_ text: String, font: UIFont, in size: CGSize) {
        var attributes: [NSAttributedString.Key: Any] = [.font: font, .foregroundColor: UIColor.white]
        var box = (text as NSString).size(withAttributes: attributes)
        // 太寬就縮到放得下（平面預覽也是這樣，最多縮一半）
        let room = size.width * 0.9
        if box.width > room {
            attributes[.font] = font.withSize(font.pointSize * max(room / box.width, 0.5))
            box = (text as NSString).size(withAttributes: attributes)
        }
        let corner = CGPoint(x: (size.width - box.width) / 2, y: (size.height - box.height) / 2)
        (text as NSString).draw(at: corner, withAttributes: attributes)
    }

    /// 刪除、換行用系統圖示（跟平面預覽、真鍵盤一樣）
    private static func drawIcon(_ name: String, pointSize: CGFloat, in size: CGSize) {
        let config = UIImage.SymbolConfiguration(pointSize: pointSize)
        let symbol = UIImage(systemName: name, withConfiguration: config)?
            .withTintColor(.white, renderingMode: .alwaysOriginal)
        guard let symbol else { return }
        symbol.draw(at: CGPoint(x: (size.width - symbol.size.width) / 2, y: (size.height - symbol.size.height) / 2))
    }
}
