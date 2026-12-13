import SwiftUI
import UIKit

/// 觸覺實驗室（「選擇機械軸」最下面點進來）。
/// 2026-12-13 多米選了改版設計稿「方向 C：二選一配一把軸」：一題一題給 A、B 兩組（震動＋按鍵聲），
/// 各按幾下比較、挑喜歡的，五題配出一把軸（題目和每題調哪些參數在 KeyLabQuiz）。
/// 配好了看最接近哪一種現成的軸，可以取名存成「我的軸」、直接用，或進進階細調再拉（KeyLabResultView）。
/// 「再細調」「進階細調」進改版稿 B 的行程圖那頁（KeyStrokeTuneView）：配好了那頁進去，起點是剛取名的那一把；
/// 右上 ⋯ 進去，起點是鍵盤現在用的那一把。原本一整頁滑桿（KeyHapticConsoleView）收在那頁的 ⋯「全部參數」。
/// 「複製這組參數」「回到預設」也收進 ⋯
struct KeyLabView: View {
    @State private var quiz = KeyLabQuiz()
    /// 正在答哪一題；nil 是五題都答完，看配好了
    @State private var question: KeyLabQuiz.Question? = .weight
    @State private var sounds = KeyLabSounds()
    /// 配好了那頁打的名字（回去重選一題再回來，打過的還在）
    @State private var name = ""
    @State private var showAdvanced = false
    /// 進細調那頁時從哪一把開始
    @State private var tuneStart = KeyTuneStart.current
    @State private var copied = false
    @Environment(\.dismiss) private var dismiss

    private var player: KeyHapticPlayer {
        .app
    }

    var body: some View {
        Group {
            if let asking = question {
                KeyLabQuestionView(quiz: quiz, question: asking, sounds: sounds) { pick in
                    answer(asking, pick)
                } jump: { earlier in
                    question = earlier
                }
            } else {
                KeyLabResultView(quiz: quiz, sound: sounds.a, name: $name) { earlier in
                    question = earlier
                } restart: {
                    quiz = KeyLabQuiz()
                    name = ""
                    question = .weight
                } refine: {
                    KeyHapticSavedFeel.use(tuning: quiz.resultTuning, sound: quiz.resultSound)
                    let typed = name.trimmingCharacters(in: .whitespacesAndNewlines)
                    let title = typed.isEmpty ? KeyHapticSavedFeel.nextName(in: KeyHapticSavedFeel.load()) : typed
                    tuneStart = KeyTuneStart(
                        name: title,
                        tuning: quiz.resultTuning,
                        sound: quiz.resultSound,
                        newName: title
                    )
                    showAdvanced = true
                } done: {
                    dismiss()
                }
            }
        }
        .background(Brand.theme.canvas)
        .tabBarClearance()
        .navigationTitle("觸覺實驗室")
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                moreMenu
            }
        }
        .navigationDestination(isPresented: $showAdvanced) {
            KeyStrokeTuneView(start: tuneStart) {
                dismiss()
            }
        }
        .onAppear {
            player.warmUp()
            loadSounds()
        }
        // 離開這頁就關引擎、關聲音，不空轉（選擇機械軸、進階細調要震時會自己再開）。
        // 共用的播放器換回存著的震動：按過 A、B 留下的是沒存的試震，直接切到主題頁 3D 鍵盤會照它震
        .onDisappear {
            player.apply(.saved)
            player.stop()
            sounds.stop()
        }
        .onChange(of: question) {
            loadSounds()
        }
        .onChange(of: quiz) {
            loadSounds()
        }
    }

    private var moreMenu: some View {
        Menu {
            Button("進階細調", systemImage: "slider.horizontal.3") {
                tuneStart = .current
                showAdvanced = true
            }
            KeyLabMenuActions(copied: $copied, resetTitle: "回到預設（\(MechSwitch.standard.title)）") {
                MechSwitch.standard.apply()
                player.apply(MechSwitch.standard.tuning)
                player.warmUp()
                player.play(.press(big: false))
            }
        } label: {
            Image(systemName: "ellipsis.circle")
                .accessibilityLabel("更多")
        }
    }

    private func answer(_ asked: KeyLabQuiz.Question, _ pick: KeyLabQuiz.Pick) {
        quiz.answer(asked, pick)
        question = quiz.nextQuestion
    }

    /// 換題、改了答案：兩邊的聲音先讀好，按第一下就有聲音
    private func loadSounds() {
        guard let asking = question else {
            sounds.load(a: quiz.resultSound, b: quiz.resultSound)
            return
        }
        sounds.load(a: quiz.sound(for: .a, of: asking), b: quiz.sound(for: .b, of: asking))
    }
}

/// A、B 兩邊各一個按鍵聲播放器。最後一題兩邊是不同的聲音，共用一個的話每換一邊都要重讀音檔，
/// 換過去的第一下會沒聲音
@MainActor
final class KeyLabSounds {
    let a = KeySoundPlayer()
    let b = KeySoundPlayer()

    func load(a styleA: KeySoundStyle, b styleB: KeySoundStyle) {
        guard let bundle = KeySoundPreview.keyboardBundle else { return }
        for (player, style) in [(a, styleA), (b, styleB)] {
            player.gain = KeySoundVolume.gain
            player.load(pack: style.pack, from: bundle)
        }
    }

    func stop() {
        a.stop()
        b.stop()
    }
}

/// 右上 ⋯ 裡的「複製這組參數」「回到預設」（觸覺實驗室、進階細調都有）。
/// 複製的是鍵盤現在用的震動參數加按鍵聲，貼回對話用。
/// 回到預設：觸覺實驗室換回預設那一軸（黑軸）的震動和聲音；進階細調照舊只換震動
/// （那頁有按鍵聲選單，聲音一換，「選按鍵聲時，震動跟著換」開著的話會跟著蓋震動）
struct KeyLabMenuActions: View {
    @Binding var copied: Bool
    let resetTitle: String
    let reset: () -> Void

    var body: some View {
        Button(copied ? "已複製" : "複製這組參數", systemImage: "doc.on.doc") {
            UIPasteboard.general.string = KeyHapticTuning.saved.summary + "\n按鍵聲：\(KeySoundStyle.saved.title)"
            copied = true
        }
        Button(resetTitle, systemImage: "arrow.counterclockwise") {
            copied = false
            reset()
        }
    }
}

/// 一題：第幾題、題目、A／B 兩邊的小鍵盤和「選 A」「選 B」、差不多都可以、到目前為止答了什麼。
/// 小鍵盤不放在捲動區裡（在捲動區裡按下去要等系統判斷是不是要捲，第一下會慢）：放得下就整頁不捲，
/// 字放大到放不下才整頁放進捲動區，墊 PromptTouches 讓手指一碰就交給鍵（一滑起來照樣捲）
private struct KeyLabQuestionView: View {
    private static let letters = ["ㄅ", "ㄉ", "ㄚ"]

    let quiz: KeyLabQuiz
    let question: KeyLabQuiz.Question
    let sounds: KeyLabSounds
    let answer: (KeyLabQuiz.Pick) -> Void
    /// 點「到目前為止」答過的那一題：回去重選
    let jump: (KeyLabQuiz.Question) -> Void
    @Environment(\.dynamicTypeSize) private var typeSize

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView {
                content
                    .background(PromptTouches())
            }
        }
    }

    private var content: some View {
        VStack(alignment: .leading, spacing: Gap.s5) {
            progress
            VStack(alignment: .leading, spacing: Gap.s2) {
                Text("哪一邊比較像你要的？")
                    .font(Typo.title2.font)
                    .foregroundStyle(Ink.textPrimary)
                    .accessibilityAddTraits(.isHeader)
                Text(hint)
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
            }
            .fixedSize(horizontal: false, vertical: true)
            sides
            Button("差不多，都可以") {
                answer(.either)
            }
            .buttonStyle(DomyButtonStyle(kind: .secondary, compact: true))
            .frame(maxWidth: .infinity)
            soFar
        }
        .padding(.horizontal, Metric.screenMargin)
        .padding(.vertical, Gap.s4)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }

    private var hint: String {
        if question == .sound {
            return "兩邊震動一樣，只差在按鍵聲。都按幾下，可以來回比。"
        }
        return "兩邊都按幾下，可以來回比。這一題只差在\(question.title)，其他都一樣。"
    }

    /// 第幾題＋五格進度：答過的深色、這一題淺色、還沒的灰
    private var progress: some View {
        VStack(alignment: .leading, spacing: Gap.s2) {
            Text("第 \(question.rawValue + 1) 題，共 \(KeyLabQuiz.Question.allCases.count) 題")
                .font(Typo.footnote.font)
                .foregroundStyle(Ink.textSecondary)
            HStack(spacing: Gap.s1) {
                ForEach(KeyLabQuiz.Question.allCases) { item in
                    Capsule()
                        .fill(barColor(item))
                        .frame(height: Gap.s1 + Gap.s1 / 2)
                }
            }
            .accessibilityHidden(true)
        }
    }

    private func barColor(_ item: KeyLabQuiz.Question) -> Color {
        if item == question {
            return Brand.theme.bright
        }
        return quiz.isAnswered(item) ? Brand.theme.accent : Ink.separator
    }

    /// A、B 並排；字放大到輔助字級改成上下排
    private var sides: some View {
        let layout = typeSize.isAccessibilitySize
            ? AnyLayout(VStackLayout(spacing: Gap.s3))
            : AnyLayout(HStackLayout(alignment: .top, spacing: Gap.s3))
        return layout {
            side(.a, name: "A", sound: sounds.a)
            side(.b, name: "B", sound: sounds.b)
        }
    }

    /// 一邊：A／B 圓標和名字、三個注音鍵加空白鍵（照這一邊的震動震、照這一邊的聲音響）、「選 A」
    private func side(_ pick: KeyLabQuiz.Pick, name: String, sound: KeySoundPlayer) -> some View {
        let tuning = quiz.tuning(for: pick, of: question)
        return VStack(alignment: .leading, spacing: Gap.s3) {
            HStack(spacing: Gap.s2) {
                Text(name)
                    .font(Typo.callout.font.weight(.bold))
                    .foregroundStyle(Brand.theme.onAccent)
                    .frame(width: Gap.s8, height: Gap.s8)
                    .background(Ink.textPrimary, in: Circle())
                    .accessibilityHidden(true)
                Text(quiz.label(for: pick, of: question))
                    .font(Typo.headline.font)
                    .foregroundStyle(Ink.textPrimary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            VStack(spacing: Gap.s2) {
                HStack(spacing: Gap.s1 + Gap.s1 / 2) {
                    ForEach(Self.letters, id: \.self) { letter in
                        TryKey(label: letter, big: false, player: .app, tuning: tuning, sound: sound)
                    }
                }
                TryKey(label: "空白", big: true, player: .app, tuning: tuning, sound: sound)
            }
            .padding(Gap.s2)
            .background(KeyHapticTryPad.board, in: RoundedRectangle(cornerRadius: Corner.lg))
            Button("選 \(name)") {
                answer(pick)
            }
            .buttonStyle(DomyButtonStyle(kind: .secondary))
            .accessibilityLabel("選 \(name)：\(quiz.label(for: pick, of: question))")
        }
        .padding(Gap.s3)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Ink.surface, in: RoundedRectangle(cornerRadius: Corner.xl))
    }

    /// 到目前為止：五題各一顆膠囊，答過的點了回去重選
    private var soFar: some View {
        VStack(alignment: .leading, spacing: Gap.s2) {
            Text("到目前為止")
                .font(Typo.footnote.font.weight(.semibold))
                .foregroundStyle(Ink.textSecondary)
                .padding(.leading, Gap.s4)
                .accessibilityAddTraits(.isHeader)
            FlowLayout(spacing: Gap.s2) {
                ForEach(KeyLabQuiz.Question.allCases) { item in
                    chip(item)
                }
            }
            .padding(Gap.s3)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(Ink.surface, in: RoundedRectangle(cornerRadius: Corner.xl))
        }
    }

    @ViewBuilder
    private func chip(_ item: KeyLabQuiz.Question) -> some View {
        let current = item == question
        let value = quiz.answerText(of: item)
        let label = HStack(spacing: Gap.s1) {
            Text(item.title)
            Text(current ? "這一題" : value ?? "還沒")
                .fontWeight(.semibold)
        }
        .font(Typo.subheadline.font)
        .foregroundStyle(current ? Brand.theme.onBright : value == nil ? Ink.textSecondary : Brand.theme.strong)
        .padding(.horizontal, Gap.s3)
        .frame(minHeight: Metric.buttonCompact)
        .background(current ? Brand.theme.bright : value == nil ? Ink.surfaceMuted : Brand.theme.soft, in: Capsule())
        if value != nil, !current {
            Button {
                jump(item)
            } label: {
                label
            }
            .buttonStyle(.plain)
            .accessibilityHint("回去重選這一題")
        } else {
            label
        }
    }
}
