import SwiftUI

/// 再細調行程圖底下：點了哪一段，只放那一段的幾條（改版稿 B1 觸底、B2 觸底前）。
/// 觸底前、回頂前：先選無、凸點、喀，選了才多力道、悶或脆、間隔；
/// 觸底：字鍵和空白・刪除・換行切換，各有力道、悶或脆、尾巴；回頂：力道、悶或脆、尾巴（力道 0 就不震）。
/// 每條底下一行字說它是什麼，不用捲到最下面看說明
struct KeyStrokeSegmentPanel: View {
    let segment: KeyStrokeSegment
    @Binding var tuning: KeyHapticTuning
    /// 觸底那段在調大鍵（空白、刪除、換行）
    @Binding var bigKey: Bool
    /// 照現在的參數震一下（一次改好幾條時只震第一下）
    let sample: (KeyHapticPlayer.Kind) -> Void

    var body: some View {
        switch segment {
        case .pre:
            PreSegment(
                title: "觸底前：到底之前多一下",
                hint: "凸點是悶悶的小凸起，像茶軸；喀是短而脆的一聲，像青軸。字鍵、大鍵共用。",
                gapHint: "這一下到觸底隔多久。太短會黏成一下，太長快打時會拖。",
                pre: $tuning.pre
            ) {
                sample(.press(big: false))
            }
        case .bottom:
            bottomSegment
        case .releasePre:
            PreSegment(
                title: "回頂前：彈回去之前多一下",
                hint: "手指放開、鍵往上彈的路上再過一下。比按下那一下輕才自然。",
                gapHint: "這一下到回頂隔多久。太短會黏成一下，太長快打時會拖。",
                pre: $tuning.releasePre
            ) {
                sample(.release)
            }
        case .top:
            DomySection("回頂：手指放開、鍵彈回頂那一下") {
                TapSliders(
                    tap: $tuning.release,
                    strengthHint: "放開時再輕震一下，比按下輕很多才自然。拉到 0 就不震。",
                    first: true
                ) {
                    sample(.release)
                }
            }
        }
    }

    private var bottomSegment: some View {
        DomySection("觸底：手指按到底那一下") {
            Picker("哪一種鍵", selection: $bigKey) {
                Text("字鍵").tag(false)
                Text("空白・刪除・換行").tag(true)
            }
            .pickerStyle(.segmented)
            .padding(.vertical, Gap.s3)
            TapSliders(
                tap: bigKey ? $tuning.big : $tuning.letter,
                strengthHint: "震多大。太重打久了手會麻。",
                first: false
            ) {
                sample(.press(big: bigKey))
            }
        }
    }
}

/// 觸底前、回頂前：無／凸點／喀，選了才放三條
private struct PreSegment: View {
    let title: String
    let hint: String
    let gapHint: String
    @Binding var pre: KeyHapticTuning.Pre
    let sample: () -> Void

    var body: some View {
        DomySection(title) {
            VStack(alignment: .leading, spacing: Gap.s2) {
                Picker(title, selection: $pre.kind) {
                    ForEach(KeyHapticTuning.Pre.Kind.allCases) { kind in
                        Text(kind.title).tag(kind)
                    }
                }
                .pickerStyle(.segmented)
                Text(hint)
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(.vertical, Gap.s3)
            .onChange(of: pre.kind) {
                sample()
            }
            if pre.kind != .none {
                DomyDivider()
                StrokeSlider(
                    title: "力道",
                    value: $pre.intensity,
                    low: "輕",
                    high: "重",
                    hint: "比觸底輕很多才像凸點，太重會變成兩下。",
                    sample: sample
                )
                DomyDivider()
                StrokeSlider(
                    title: "悶或脆",
                    value: $pre.sharpness,
                    low: "悶「咚」",
                    high: "脆「喀」",
                    hint: "凸點偏悶，喀要拉到最脆。",
                    sample: sample
                )
                DomyDivider()
                StrokeSlider(
                    title: "間隔",
                    value: $pre.gapMs,
                    range: KeyHapticTuning.gapRange,
                    step: KeyHapticTuning.gapStep,
                    format: { "\(Int($0)) 毫秒" },
                    low: "0",
                    high: "\(Int(KeyHapticTuning.gapRange.upperBound)) 毫秒",
                    hint: gapHint,
                    sample: sample
                )
            }
        }
    }
}

/// 觸底、回頂那一下的三條：力道、悶或脆、尾巴
private struct TapSliders: View {
    @Binding var tap: KeyHapticTuning.Tap
    let strengthHint: String
    /// 是這一塊的第一條（上面沒有切換鈕，不用分隔線）
    let first: Bool
    let sample: () -> Void

    var body: some View {
        if !first {
            DomyDivider()
        }
        StrokeSlider(title: "力道", value: $tap.intensity, low: "輕", high: "重", hint: strengthHint, sample: sample)
        DomyDivider()
        StrokeSlider(
            title: "悶或脆",
            value: $tap.sharpness,
            low: "悶「咚」",
            high: "脆「喀」",
            hint: "快打時脆一點比較不會糊成一片。",
            sample: sample
        )
        DomyDivider()
        StrokeSlider(
            title: "尾巴",
            value: $tap.tailMs,
            range: KeyHapticTuning.tailRange,
            step: KeyHapticTuning.tailStep,
            format: { $0 == 0 ? "沒有" : "\(Int($0)) 毫秒" },
            low: "沒有",
            high: "\(Int(KeyHapticTuning.tailRange.upperBound)) 毫秒",
            hint: "撞到底後拖一小段餘震，像鍵帽的厚度。太長快打會連成一串。",
            sample: sample
        )
    }
}

/// 一條：名字和值、滑桿（TuningSlider）、兩頭寫什麼、底下一行說明
private struct StrokeSlider: View {
    let title: String
    @Binding var value: Double
    var range = KeyHapticTuning.range
    var step = KeyHapticTuning.step
    var format: (Double) -> String = { String(format: "%.2f", $0) }
    let low: String
    let high: String
    let hint: String
    let sample: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            TuningSlider(title: title, value: $value, range: range, step: step, format: format, sample: sample)
            HStack {
                Text(low)
                Spacer(minLength: Gap.s2)
                Text(high)
            }
            .font(Typo.footnote.font)
            .foregroundStyle(Ink.textSecondary)
            .accessibilityHidden(true)
            Text(hint)
                .font(Typo.footnote.font)
                .foregroundStyle(Ink.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
                .padding(.top, Gap.s1)
        }
        .padding(.bottom, Gap.s2)
    }
}
