import SwiftUI

/// 震動操控台的「觸底之前」「回頂之前」（只有細調有）：
/// 先選凸點、喀或無；選了才多三條：力道、銳利度、間隔（這一下到觸底或回頂隔多久）
struct KeyHapticPreSection: View {
    let title: String
    @Binding var pre: KeyHapticTuning.Pre
    /// 照現在的參數震一下（操控台的 sample，一次改好幾條時只震第一下）
    let sample: () -> Void

    var body: some View {
        DomySection(title) {
            Picker(title, selection: $pre.kind) {
                ForEach(KeyHapticTuning.Pre.Kind.allCases) { kind in
                    Text(kind.title).tag(kind)
                }
            }
            .pickerStyle(.segmented)
            .padding(.vertical, Gap.s3)
            .onChange(of: pre.kind) {
                sample()
            }
            if pre.kind != .none {
                DomyDivider()
                TuningSlider(title: "力道", value: $pre.intensity, sample: sample)
                DomyDivider()
                TuningSlider(title: "銳利度", value: $pre.sharpness, sample: sample)
                DomyDivider()
                TuningSlider(
                    title: "間隔",
                    value: $pre.gapMs,
                    range: KeyHapticTuning.gapRange,
                    step: KeyHapticTuning.gapStep,
                    format: { "\(Int($0)) 毫秒" },
                    sample: sample
                )
            }
        }
    }
}
