import SwiftUI

/// 觸覺實驗室五題答完：「配好了」。最上面試打區照配好的震、照配好的聲音響（放在捲動區外面，第一下才不會慢）；
/// 底下取名字、最接近哪一種軸、五題各選了什麼（點一項回去重選），
/// 再來是存成我的軸並換上、直接用不存、再細調（換上之後進行程圖那頁，起點是這裡取的名字）、重新配
struct KeyLabResultView: View {
    let quiz: KeyLabQuiz
    /// 試打區用的按鍵聲播放器（觸覺實驗室已經照配好的聲音讀好）
    let sound: KeySoundPlayer
    /// 取的名字（空的話先填「我的軸 N」）
    @Binding var name: String
    /// 點「你選的」其中一項：回去重選那一題
    let redo: (KeyLabQuiz.Question) -> Void
    let restart: () -> Void
    /// 換上之後進行程圖那頁細調
    let refine: () -> Void
    /// 存好或換上了：回選擇機械軸
    let done: () -> Void

    @State private var saved = KeyHapticSavedFeel.load()

    private static let fullNote = "我的軸最多 \(KeyHapticSavedFeel.limit) 把。"
        + "到「選擇機械軸」長按一把刪掉，才存得下新的。"

    var body: some View {
        VStack(spacing: 0) {
            KeyHapticTryPad(player: .app, tuning: quiz.resultTuning, sound: sound)
                .padding(.horizontal, Metric.screenMargin)
                .padding(.vertical, Gap.s3)
            ScrollView {
                VStack(alignment: .leading, spacing: Gap.s6) {
                    nameCard
                    answers
                    actions
                }
                .padding(.horizontal, Metric.screenMargin)
                .padding(.vertical, Gap.s4)
            }
            .scrollDismissesKeyboard(.interactively)
        }
        .onAppear {
            saved = KeyHapticSavedFeel.load()
            if name.isEmpty {
                name = KeyHapticSavedFeel.nextName(in: saved)
            }
        }
    }

    /// 名字（可以直接改）＋最接近哪一種軸
    private var nameCard: some View {
        let mech = quiz.nearest
        return VStack(alignment: .leading, spacing: Gap.s2) {
            Text("配好了，幫它取個名字")
                .font(Typo.footnote.font.weight(.semibold))
                .foregroundStyle(Brand.theme.strong)
            TextField("名字", text: $name)
                .font(Typo.title2.font)
                .foregroundStyle(Ink.textPrimary)
                .submitLabel(.done)
                .padding(.bottom, Gap.s1)
                .overlay(alignment: .bottom) {
                    Rectangle()
                        .fill(Brand.theme.bright)
                        .frame(height: Metric.hairline * 2)
                }
                .accessibilityLabel("這把軸的名字")
            Text("最接近\(mech.title)（\(mech.detail)）。按鍵聲是「\(quiz.resultSound.shortTitle)」。")
                .font(Typo.footnote.font)
                .foregroundStyle(Brand.theme.strong)
                .fixedSize(horizontal: false, vertical: true)
        }
        .padding(Gap.s4)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Brand.theme.tint, in: RoundedRectangle(cornerRadius: Corner.xl))
        .overlay {
            RoundedRectangle(cornerRadius: Corner.xl)
                .strokeBorder(Brand.theme.soft, lineWidth: Metric.hairline)
        }
    }

    /// 五題各選了什麼，點一項回去重選
    private var answers: some View {
        DomySection("你選的（點一項回去重選）") {
            ForEach(KeyLabQuiz.Question.allCases) { question in
                if question != .weight {
                    DomyDivider()
                }
                Button {
                    redo(question)
                } label: {
                    HStack(spacing: Gap.s3) {
                        Text(question.title)
                            .foregroundStyle(Ink.textPrimary)
                        Spacer(minLength: Gap.s2)
                        Text(quiz.answerText(of: question) ?? "")
                            .foregroundStyle(Ink.textSecondary)
                        Image(systemName: "chevron.right")
                            .font(.footnote.weight(.semibold))
                            .foregroundStyle(Ink.textTertiary)
                            .accessibilityHidden(true)
                    }
                    .font(Typo.body.font)
                    .frame(minHeight: Metric.row)
                    .contentShape(Rectangle())
                }
                .buttonStyle(.plain)
                .accessibilityHint("回去重選這一題")
            }
        }
    }

    private var actions: some View {
        VStack(spacing: Gap.s3) {
            Button("存成我的軸，換上") {
                save()
            }
            .buttonStyle(DomyButtonStyle())
            .disabled(isFull || trimmedName.isEmpty)
            if isFull {
                Text(Self.fullNote)
                    .font(Typo.footnote.font)
                    .foregroundStyle(Ink.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Button("直接用，不存") {
                KeyHapticSavedFeel.use(tuning: quiz.resultTuning, sound: quiz.resultSound)
                done()
            }
            .buttonStyle(DomyButtonStyle(kind: .secondary))
            Button("再細調") {
                refine()
            }
            .buttonStyle(DomyButtonStyle(kind: .secondary))
            Button("重新配") {
                restart()
            }
            .buttonStyle(DomyButtonStyle(kind: .secondary, compact: true))
        }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var isFull: Bool {
        saved.count >= KeyHapticSavedFeel.limit
    }

    /// 存成一把我的軸（名字、震動、按鍵聲），換上，回選擇機械軸（那邊會在我的軸打勾）
    private func save() {
        guard !trimmedName.isEmpty, !isFull else { return }
        let feel = KeyHapticSavedFeel(name: trimmedName, tuning: quiz.resultTuning, sound: quiz.resultSound.rawValue)
        saved.append(feel)
        KeyHapticSavedFeel.store(saved)
        feel.apply()
        done()
    }
}
