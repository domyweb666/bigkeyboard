import SwiftUI

/// 軸卡左上角的小方塊：軸心的顏色＋十字（機械軸的軸心就是十字），「關閉」是灰底叉叉。
/// 2026-12-13 多米：選擇機械軸要照改版稿 A3（每把軸有自己的顏色）。
/// 顏色是真的機械軸那種顏色，深色模式不換（換了就不像那一軸）
struct MechSwitchStem: View {
    /// 方塊多大（設計稿 30 點），跟著字級放大
    @ScaledMetric(relativeTo: .headline) private var size: CGFloat = 30

    let fill: Color
    let ink: Color
    var symbol = "plus"

    var body: some View {
        Image(systemName: symbol)
            .font(.system(size: size * 0.5, weight: .heavy))
            .foregroundStyle(ink)
            .frame(width: size, height: size)
            .background(fill, in: RoundedRectangle(cornerRadius: Corner.sm))
            .accessibilityHidden(true)
    }
}

extension MechSwitchStem {
    /// 七種軸各自的顏色（設計稿 A3）
    init(_ mech: MechSwitch) {
        switch mech {
        case .red: self.init(fill: Self.color(0xC8453B), ink: .white)
        case .black: self.init(fill: Self.color(0x2B2B2B), ink: .white)
        case .cream: self.init(fill: Self.color(0xEADFC4), ink: Self.color(0x6B5B3A))
        case .brown: self.init(fill: Self.color(0x8A5A3B), ink: .white)
        case .purple: self.init(fill: Self.color(0x7B5AA6), ink: .white)
        case .blue: self.init(fill: Self.color(0x3B6FB6), ink: .white)
        case .jade: self.init(fill: Self.color(0x2F8A6A), ink: .white)
        }
    }

    /// 「關閉」：灰底叉叉
    static var off: MechSwitchStem {
        MechSwitchStem(fill: Color(domyLight: 0xE8E8EA, domyDark: 0x3A3A3C), ink: Ink.textSecondary, symbol: "xmark")
    }

    /// 我的軸：淺綠底（App 的亮綠）
    static var mine: MechSwitchStem {
        MechSwitchStem(fill: Brand.theme.bright, ink: Brand.theme.onBright)
    }

    private static func color(_ hex: UInt32) -> Color {
        Color(domyLight: hex, domyDark: hex)
    }
}
