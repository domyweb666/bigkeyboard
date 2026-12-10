import SwiftUI
import UIKit

extension KeyHapticPlayer {
    /// App 裡共用的一個（震動操控台的試打區、主題頁的 3D 鍵盤），照 App Group 存的參數震
    static let app = KeyHapticPlayer(tuning: .saved, recordsStats: false)
}

/// 震動操控台（設定頁「按鍵震動」打開後多一列，點進來）。
/// 2026-12-10 多米：打字體感不好，很大一部分是震動沒調好，要能自己調參數找手感。
/// 最上面是試打區（不用切去別的 App）；底下挑起點、選震法、一條一條拉。
/// 每拉一下就存進 App Group、通知鍵盤：切到豆鍵在「用真的豆鍵打打看」打字，就是新的震法
struct KeyHapticConsoleView: View {
    @State private var tuning = KeyHapticTuning.saved
    @State private var typed = ""
    @State private var copied = false
    /// 上一次試震的時間（同一刻只震第一下）
    @State private var lastSample = Date.distantPast

    /// 換起點、回到原本的會一次改好幾條：每條滑桿、震法的 onChange 都會叫 sample，這段時間內的只震第一下
    private static let sampleGap: TimeInterval = 0.03

    private var player: KeyHapticPlayer {
        .app
    }

    var body: some View {
        VStack(spacing: 0) {
            KeyHapticTryPad(player: player)
                .padding(.horizontal, Metric.screenMargin)
                .padding(.vertical, Gap.s3)
            ScrollView {
                VStack(alignment: .leading, spacing: Gap.s6) {
                    realKeyboardSection
                    presetSection
                    engineSection
                    tapSection("字鍵（注音、英文、標點）", tap: $tuning.letter, kind: .press(big: false))
                    tapSection("大鍵（空白、刪除、換行、切換）", tap: $tuning.big, kind: .press(big: true))
                    tapSection("放開（力道 0 就不震）", tap: $tuning.release, kind: .release)
                    repeatSection
                    actionSection
                    KeyHapticExplainer()
                }
                .padding(.horizontal, Metric.screenMargin)
                .padding(.vertical, Gap.s4)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .background(Brand.theme.canvas)
        .tabBarClearance()
        .navigationTitle("震動操控台")
        .navigationBarTitleDisplayMode(.inline)
        .onAppear {
            player.apply(tuning)
            player.warmUp()
        }
        // 離開這頁就關引擎，不空轉（主題頁 3D 鍵盤要震時會自己再開）
        .onDisappear {
            player.stop()
        }
        .onChange(of: tuning) {
            tuning.save()
            player.apply(tuning)
        }
    }

    /// 照現在的參數震一下（拉滑桿、換起點時）。直接讀 tuning：拿到的是剛改好的值
    private func sample(_ kind: KeyHapticPlayer.Kind) {
        let now = Date()
        guard now.timeIntervalSince(lastSample) > Self.sampleGap else { return }
        lastSample = now
        player.apply(tuning)
        player.warmUp()
        player.play(kind)
    }

    // MARK: - 區塊

    private static let realKeyboardFooter = "切到豆鍵打字：這頁改了什麼，鍵盤馬上照新的震。要先開「允許完全取用」。"

    private var realKeyboardSection: some View {
        DomySection("用真的豆鍵打打看", footer: Self.realKeyboardFooter) {
            TextField("點這裡叫出鍵盤", text: $typed, axis: .vertical)
                .font(Typo.body.font)
                .lineLimit(2 ... 4)
                .padding(.vertical, Gap.s3)
        }
    }

    private var presetSection: some View {
        DomySection("先挑一個接近的") {
            LazyVGrid(columns: [GridItem(.flexible(), spacing: Gap.s2), GridItem(.flexible())], spacing: Gap.s2) {
                ForEach(KeyHapticPreset.all) { preset in
                    PresetCard(preset: preset, selected: preset.tuning == tuning) {
                        tuning = preset.tuning
                        sample(.press(big: false))
                    }
                }
            }
            .padding(.vertical, Gap.s3)
        }
    }

    private var engineSection: some View {
        DomySection("震法", footer: engineFooter) {
            VStack(alignment: .leading, spacing: Gap.s3) {
                Picker("震法", selection: $tuning.engine) {
                    ForEach(KeyHapticTuning.Engine.allCases) { engine in
                        Text(engine.title).tag(engine)
                    }
                }
                .pickerStyle(.segmented)
                if tuning.engine == .system {
                    Picker("樣式", selection: $tuning.style) {
                        ForEach(KeyHapticTuning.Style.allCases) { style in
                            Text(style.title).tag(style)
                        }
                    }
                    .pickerStyle(.segmented)
                }
            }
            .padding(.vertical, Gap.s3)
            .onChange(of: tuning.engine) {
                sample(.press(big: false))
            }
            .onChange(of: tuning.style) {
                sample(.press(big: false))
            }
        }
    }

    private var engineFooter: String {
        switch tuning.engine {
        case .fine: "細調用 Core Haptics：力道、銳利度、尾巴都能調。"
        case .system: "系統輕點是 iPhone 內建的五種輕點，只能調樣式和力道。改版前一直是「輕」。"
        }
    }

    private func tapSection(
        _ title: String,
        tap: Binding<KeyHapticTuning.Tap>,
        kind: KeyHapticPlayer.Kind
    ) -> some View {
        DomySection(title) {
            TuningSlider(title: "力道", value: tap.intensity, sample: { sample(kind) })
            if tuning.engine == .fine {
                DomyDivider()
                TuningSlider(title: "銳利度", value: tap.sharpness, sample: { sample(kind) })
                DomyDivider()
                TuningSlider(
                    title: "尾巴",
                    value: tap.tailMs,
                    range: KeyHapticTuning.tailRange,
                    step: KeyHapticTuning.tailStep,
                    format: { $0 == 0 ? "沒有" : "\(Int($0)) 毫秒" },
                    sample: { sample(kind) }
                )
            }
        }
    }

    private var repeatSection: some View {
        DomySection("按住刪除連刪，每刪一下") {
            TuningSlider(title: "力道", value: $tuning.repeatIntensity, sample: { sample(.repeatTick) })
        }
    }

    private var actionSection: some View {
        VStack(spacing: Gap.s3) {
            Button(copied ? "已複製" : "複製這組參數") {
                UIPasteboard.general.string = tuning.summary
                copied = true
            }
            .buttonStyle(DomyButtonStyle())
            Button("回到原本的震法") {
                tuning = .standard
                sample(.press(big: false))
            }
            .buttonStyle(DomyButtonStyle(kind: .secondary))
        }
        .onChange(of: tuning) {
            copied = false
        }
    }
}

/// 一條參數：名字、現在的值、滑桿。拉的時候每一格震一下，放開再震一下
private struct TuningSlider: View {
    let title: String
    @Binding var value: Double
    var range = KeyHapticTuning.range
    var step = KeyHapticTuning.step
    var format: (Double) -> String = { String(format: "%.2f", $0) }
    let sample: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: Gap.s1) {
            HStack {
                Text(title)
                    .font(Typo.body.font)
                    .foregroundStyle(Ink.textPrimary)
                Spacer()
                Text(format(value))
                    .font(Typo.callout.font.monospacedDigit())
                    .foregroundStyle(Ink.textSecondary)
            }
            Slider(value: $value, in: range, step: step) { editing in
                if !editing {
                    sample()
                }
            }
            .tint(Brand.theme.accent)
            .accessibilityLabel(title)
            .accessibilityValue(format(value))
        }
        .padding(.vertical, Gap.s2)
        .onChange(of: value) {
            sample()
        }
    }
}

/// 一個起點：名字＋一句感覺。選中的產品色框
private struct PresetCard: View {
    let preset: KeyHapticPreset
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Gap.s1) {
                Text(preset.name)
                    .font(Typo.callout.font.weight(.semibold))
                    .foregroundStyle(Ink.textPrimary)
                Text(preset.detail)
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            .padding(Gap.s3)
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .background(Brand.theme.canvas, in: RoundedRectangle(cornerRadius: Corner.lg))
            .overlay {
                RoundedRectangle(cornerRadius: Corner.lg)
                    .strokeBorder(
                        selected ? Brand.theme.accent : Ink.separator,
                        lineWidth: selected ? 2 : Metric.hairline
                    )
            }
            .contentShape(RoundedRectangle(cornerRadius: Corner.lg))
        }
        .buttonStyle(.plain)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}

/// 最底下：每個參數是什麼
private struct KeyHapticExplainer: View {
    private static let lines = [
        ("力道", "震多大。原生鍵盤偏輕，太重打久了手會麻。"),
        ("銳利度", "低是悶悶的「咚」，高是乾脆的「喀」。快打時高一點比較不會糊成一片。"),
        ("尾巴", "點一下之後拖一小段慢慢變弱的震動，像鍵帽撞到底的厚度。太長的話快打會連成一串。"),
        ("放開", "手指離開時再輕震一下。真的機械鍵盤彈回來也有這一下，比按下輕很多才自然。"),
        ("大鍵", "空白、刪除、換行比字鍵悶一點、重一點，不用看就知道按到哪一類。"),
    ]

    var body: some View {
        DomySection("這些參數是什麼") {
            ForEach(Array(Self.lines.enumerated()), id: \.offset) { index, line in
                if index > 0 {
                    DomyDivider()
                }
                VStack(alignment: .leading, spacing: Gap.s1) {
                    Text(line.0)
                        .font(Typo.callout.font.weight(.semibold))
                        .foregroundStyle(Ink.textPrimary)
                    Text(line.1)
                        .font(Typo.footnote.font)
                        .foregroundStyle(Ink.textSecondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(.vertical, Gap.s3)
            }
        }
    }
}
