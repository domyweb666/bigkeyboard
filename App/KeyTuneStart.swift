import SwiftUI

/// 再細調從哪一把開始（起點）：名字、震動、按鍵聲。
/// 是我的軸的話記著哪一把，存的時候蓋回那一把；觸覺實驗室剛配好的記著取的名字，存成新的一把
struct KeyTuneStart: Equatable {
    var name: String
    var tuning: KeyHapticTuning
    var sound: KeySoundStyle
    /// 從哪一把我的軸開始（nil：七種軸、剛配好的、自訂）
    var mineID: UUID?
    /// 從七種軸的哪一軸開始（起點那顆鈕的顏色方塊用）
    var mech: MechSwitch?
    /// 存成新的一把時用這個名字（觸覺實驗室剛配好、取了名字的）；nil 就用「我的軸 N」
    var newName: String?

    init(
        name: String,
        tuning: KeyHapticTuning,
        sound: KeySoundStyle,
        mineID: UUID? = nil,
        mech: MechSwitch? = nil,
        newName: String? = nil
    ) {
        self.name = name
        self.tuning = tuning
        self.sound = sound
        self.mineID = mineID
        self.mech = mech
        self.newName = newName
    }

    init(_ mech: MechSwitch) {
        self.init(name: mech.title, tuning: mech.tuning, sound: mech.sound, mech: mech)
    }

    init(_ feel: KeyHapticSavedFeel) {
        self.init(name: feel.name, tuning: feel.tuning, sound: feel.keySound, mineID: feel.id)
    }

    /// 鍵盤現在用的那一組（觸覺實驗室右上 ⋯ 進來時）
    static var current: KeyTuneStart {
        switch MechSwitch.current {
        case let .mech(mech): KeyTuneStart(mech)
        case let .mine(feel): KeyTuneStart(feel)
        case .off, .custom: KeyTuneStart(name: "自訂", tuning: .saved, sound: .saved)
        }
    }

    var stem: MechSwitchStem {
        mech.map(MechSwitchStem.init) ?? .mine
    }
}
