import StoreKit
import SwiftUI

/// 字典頁：自動學到的詞和手動加的詞，可篩選、搜尋，依時間分組；點詞看詳細，左滑刪除，標題右邊＋加詞
struct DictionaryView: View {
    enum Filter: CaseIterable {
        case all
        case auto
        case manual

        var title: String {
            switch self {
            case .all: "全部"
            case .auto: "自動"
            case .manual: "手動"
            }
        }

        var icon: String? {
            switch self {
            case .all: nil
            case .auto: "sparkle"
            case .manual: "pencil"
            }
        }
    }

    @Environment(\.scenePhase) private var scenePhase
    @Environment(\.requestReview) private var requestReview
    @State private var file = UserDictionary.File()
    /// file.words 照新的在上面排好的一份：讀進字典時排一次，搜尋每打一個字只篩選、不重排
    @State private var newestFirst: [UserDictionary.Word] = []
    /// 還在背景寫的改動數：還有沒寫完的，先寫完的那次結果不換上畫面（不然連刪兩個，第二個會閃回來）
    @State private var pendingWrites = 0
    /// 鍵盤最後一次用到字典的時間
    @State private var keyboardSeen: Date?
    @State private var filter = Filter.all
    @State private var search = ""
    @State private var adding = false
    /// 這次加詞視窗是按「加入」收起的（不是取消）
    @State private var justAdded = false
    @State private var saveFailed = false
    /// 點開詳細的那個詞
    @State private var selected: UserDictionary.Word?

    var body: some View {
        list
            .sheet(isPresented: $adding, onDismiss: afterAdding) {
                AddWordView { text, reading in
                    change { $0.addManual(text, reading: reading) }
                    justAdded = true
                }
            }
            .sheet(item: $selected) { word in
                WordDetailSheet(word: word) {
                    change { $0.remove(word) }
                }
            }
            .alert("字典存不進去", isPresented: $saveFailed) {
                Button("好") {}
            } message: {
                Text("App 跟鍵盤共用的資料夾打不開，請截圖給開發者。")
            }
            .onAppear(perform: reload)
            .onReceive(NotificationCenter.default.publisher(for: DictionarySync.didChangeLocal)) { _ in
                reloadInBackground()
            }
            .onChange(of: scenePhase) {
                if scenePhase == .active {
                    reloadInBackground()
                }
            }
            // 字典頁出現（或從背景回來）停一下才問；切走分頁、進背景時 task 會被取消
            .task(id: scenePhase) {
                guard scenePhase == .active else { return }
                await askForReviewIfReady(after: .seconds(1.5))
            }
    }

    private func afterAdding() {
        guard justAdded else { return }
        justAdded = false
        // 成就「親手種的」「小農」：加詞視窗關掉後才算（排在寫檔後面），拿到的那一條不會被視窗擋住
        Achievements.check()
        Task { await askForReviewIfReady(after: .seconds(0.6)) }
    }

    /// 評分提示：條件見 ReviewPrompt；加詞視窗開著時不問
    private func askForReviewIfReady(after delay: Duration) async {
        try? await Task.sleep(for: delay)
        guard !Task.isCancelled, !adding else { return }
        let autoWords = file.words.filter { $0.source == .auto }.count
        guard ReviewPrompt.shouldAsk(autoWords: autoWords, keyboardSeen: keyboardSeen) else { return }
        ReviewPrompt.markAsked()
        requestReview()
    }

    /// 上半段（標題、搜尋、狀態、篩選）是透明底的列；下面每組是一列透明底的小標＋一段白卡的詞。左滑刪除要 List 才有
    private var list: some View {
        let groups = groups
        return List {
            Section {
                DomyTitle("字典") {
                    DomyHeaderButton(icon: "plus", label: "加詞", kind: .primary) {
                        adding = true
                    }
                }
                DomySearchField(prompt: "搜尋字詞或注音", text: $search)
                statusRow
                filterRow
            }
            .listRowBackground(Color.clear)
            .listRowSeparator(.hidden)
            .listRowInsets(EdgeInsets(top: Gap.s2, leading: 0, bottom: Gap.s2, trailing: 0))
            if groups.isEmpty {
                Section {
                    emptyRow
                }
            }
            ForEach(groups) { group in
                section(group)
            }
        }
        .listStyle(.insetGrouped)
        .listSectionSpacing(Gap.s2)
        // 小標那列只有一行小字，不要被撐到系統預設的 44 高
        .environment(\.defaultMinListRowHeight, 0)
        .scrollContentBackground(.hidden)
        .background(Brand.theme.canvas)
        .tabBarClearance()
    }

    /// 鍵盤寫過資料：顯示「自動學習中」和詞數；還沒：教你讓豆鍵開始工作
    @ViewBuilder private var statusRow: some View {
        if let seen = keyboardSeen {
            LearningStatusCard(seen: seen, wordCount: file.words.count)
        } else {
            FullAccessCard()
        }
    }

    /// 一組：小標自己一段（透明底），下面的詞才是一張上下都圓角的白卡
    @ViewBuilder private func section(_ group: WordGroup) -> some View {
        Section {
            Text(group.period.title)
                .font(Typo.footnote.font.weight(.semibold))
                .foregroundStyle(Ink.textSecondary)
                .accessibilityAddTraits(.isHeader)
        }
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
        .listRowInsets(EdgeInsets(top: Gap.s3, leading: Gap.s4, bottom: 0, trailing: Gap.s4))
        Section {
            ForEach(group.words) { word in
                Button {
                    selected = word
                } label: {
                    WordRow(word: word)
                }
                .swipeActions {
                    Button("刪除", role: .destructive) {
                        change { $0.remove(word) }
                    }
                }
            }
            .listRowBackground(Ink.surface)
            .listRowSeparatorTint(Ink.separator)
            .listRowInsets(EdgeInsets(top: Gap.s3, leading: Gap.s4, bottom: Gap.s3, trailing: Gap.s4))
        }
    }

    private var filterRow: some View {
        DomySegmented {
            ForEach(Filter.allCases, id: \.self) { item in
                DomyFilterChip(
                    title: item.title,
                    icon: item.icon,
                    iconTint: item == .auto ? Brand.theme.accent : nil,
                    selected: filter == item,
                    inSegment: true
                ) {
                    filter = item
                }
            }
        }
    }

    private var emptyRow: some View {
        DomyEmptyState(
            icon: file.words.isEmpty ? "book" : nil,
            title: file.words.isEmpty ? "還沒有字詞" : "找不到符合的",
            message: file.words.isEmpty ? Self.emptyHint : "換個關鍵字或篩選看看。"
        )
        .listRowBackground(Color.clear)
        .listRowSeparator(.hidden)
    }

    /// 篩選＋搜尋後要顯示的詞，新的在上面
    private var shown: [UserDictionary.Word] {
        let query = search.trimmingCharacters(in: .whitespaces)
        return newestFirst.filter { word in
            let kept = switch filter {
            case .all: true
            case .auto: word.source == .auto
            case .manual: word.source == .manual
            }
            return kept && (query.isEmpty || word.text.contains(query) || word.displayReading.contains(query))
        }
    }

    /// 要顯示的詞照時間分組（搜尋時也一樣），每組裡還是新的在上面；沒有詞的組不出現
    private var groups: [WordGroup] {
        let byPeriod = Dictionary(grouping: shown) { WordPeriod.of($0.updated) }
        return WordPeriod.allCases.compactMap { period in
            guard let words = byPeriod[period] else { return nil }
            return WordGroup(period: period, words: words)
        }
    }

    private static let emptyHint = "你在鍵盤上一個字一個字選出來的詞，豆鍵會記下來，"
        + "下次直接排在候選第一個。也可以按右上角的＋自己加。"

    /// 畫面先照改好的樣子換掉（左滑刪詞馬上消失），讀檔、寫檔、同步排到背景
    private func change(_ edit: @escaping (inout UserDictionary.File) -> Void) {
        var shownNow = file
        edit(&shownNow)
        show(shownNow, sorted: Self.newestFirst(shownNow.words))
        pendingWrites += 1
        DictionarySync.fileQueue.async {
            // 寫檔前重讀一次：鍵盤這段時間可能寫過，edit 套在最新的那份上
            let written = UserDictionary.updatedFile(edit)
            let sorted = written.map { Self.newestFirst($0.words) }
            DispatchQueue.main.async {
                pendingWrites -= 1
                if let written, let sorted {
                    if pendingWrites == 0 {
                        show(written, sorted: sorted)
                    }
                    DictionarySync.sync()
                } else {
                    saveFailed = true
                    ReviewPrompt.hold()
                    reloadInBackground()
                }
            }
        }
    }

    /// 頁面出現時直接讀（不然會先閃一下「還沒有字詞」）
    private func reload() {
        let loaded = UserDictionary.load()
        show(loaded, sorted: Self.newestFirst(loaded.words))
    }

    /// 回到前景、iCloud 合併後：排在還沒寫完的檔後面讀，讀好再換畫面
    private func reloadInBackground() {
        DictionarySync.fileQueue.async {
            let loaded = UserDictionary.load()
            let sorted = Self.newestFirst(loaded.words)
            DispatchQueue.main.async {
                // 讀完之後又改了詞：等那次寫完的結果
                if pendingWrites == 0 {
                    show(loaded, sorted: sorted)
                }
            }
        }
    }

    private func show(_ loaded: UserDictionary.File, sorted: [UserDictionary.Word]) {
        file = loaded
        newestFirst = sorted
        keyboardSeen = KeyboardSeen.date(in: loaded)
    }

    private static func newestFirst(_ words: [UserDictionary.Word]) -> [UserDictionary.Word] {
        words.sorted { $0.updated > $1.updated }
    }
}

/// 字典裡的一列：詞在左（手動加的掛「手動」），注音鍵帽同一行靠右；放不下時鍵帽換到下一行靠右
private struct WordRow: View {
    let word: UserDictionary.Word

    var body: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Gap.s3) {
                title
                Spacer(minLength: 0)
                ZhuyinKeycaps(reading: word.reading)
            }
            VStack(alignment: .trailing, spacing: Gap.s1 + Gap.s1 / 2) {
                title
                    .frame(maxWidth: .infinity, alignment: .leading)
                ZhuyinKeycaps(reading: word.reading)
            }
        }
    }

    private var title: some View {
        HStack(spacing: Gap.s2) {
            Text(word.text)
                .font(Typo.title3.font.weight(.medium))
                .foregroundStyle(Ink.textPrimary)
            if word.source == .manual {
                DomyPill(text: "手動", tone: .muted)
            }
        }
    }
}

/// 字典列表的時間分組，照詞的 updated 分
private enum WordPeriod: CaseIterable {
    case today
    case week
    case earlier

    var title: String {
        switch self {
        case .today: "今天"
        case .week: "這週"
        case .earlier: "更早"
        }
    }

    static func of(_ date: Date) -> WordPeriod {
        let calendar = Calendar.current
        if calendar.isDateInToday(date) {
            return .today
        }
        if calendar.isDate(date, equalTo: .now, toGranularity: .weekOfYear) {
            return .week
        }
        return .earlier
    }
}

/// 一組：小標＋一張白卡的詞
private struct WordGroup: Identifiable {
    let period: WordPeriod
    let words: [UserDictionary.Word]

    var id: WordPeriod {
        period
    }
}
