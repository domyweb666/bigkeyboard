import SwiftUI
import UIKit

/// 剪貼簿頁（簡化版 Google Keep）：鍵盤存下來的文字和自己新增的素材。
/// 預設單欄清單（分「固定」「最近」，每張卡下面有時間），可以切成兩欄格狀。
/// 可搜尋、照標籤篩選；點卡片編輯（改字、標籤、固定、刪除）；標題右邊管理標籤、＋新增
struct ClipboardView: View {
    enum Filter: Hashable {
        case all
        case pinned
        case tag(String)
    }

    /// 顯示方式：單欄清單或兩欄格狀
    enum Layout: String {
        case list
        case grid

        static let storageKey = "clipboardLayout"
    }

    @Environment(\.scenePhase) private var scenePhase
    @AppStorage(Layout.storageKey) private var layout = Layout.list
    @State private var file = ClipboardHistory.File()
    @State private var filter = Filter.all
    @State private var search = ""
    /// 正在編輯的那筆；新增時是一筆還沒存的空白
    @State private var editing: ClipboardHistory.Entry?
    @State private var managingTags = false
    @State private var saveFailed = false

    var body: some View {
        content
            // 成就「備料」「分門別類」「釘起來」：視窗關掉後才算，拿到的那一條不會被視窗擋住
            .sheet(item: $editing, onDismiss: Achievements.check) { entry in
                NoteEditorView(
                    entry: entry,
                    isNew: !file.entries.contains { $0.id == entry.id },
                    allTags: file.tags
                ) {
                    change($0)
                }
                .domySheet()
            }
            .sheet(isPresented: $managingTags, onDismiss: Achievements.check) {
                TagManagerView(tags: file.tags, counts: tagCounts) {
                    change($0)
                }
                .domySheet()
            }
            .alert("剪貼簿存不進去", isPresented: $saveFailed) {
                Button("好") {}
            } message: {
                Text("App 跟鍵盤共用的資料夾打不開，請截圖給開發者。")
            }
            .onAppear(perform: reload)
            .onChange(of: scenePhase) {
                if scenePhase == .active {
                    reload()
                }
            }
    }

    private var content: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: Gap.s4) {
                DomyTitle("剪貼簿") {
                    DomyHeaderButton(icon: "tag", label: "管理標籤") {
                        managingTags = true
                    }
                    DomyHeaderButton(icon: "plus", label: "新增", kind: .primary, action: addNew)
                }
                DomySearchField(prompt: "搜尋文字", text: $search)
                filterRow
                if shown.isEmpty {
                    DomyEmptyState(
                        icon: file.entries.isEmpty ? "doc.on.clipboard" : nil,
                        title: file.entries.isEmpty ? "還沒有東西" : "找不到符合的",
                        message: file.entries.isEmpty ? Self.emptyHint : "換個關鍵字或篩選看看。"
                    )
                } else if layout == .list {
                    list
                } else {
                    columns
                }
            }
            .padding(.horizontal, Metric.screenMargin)
            .padding(.top, PageMetric.titleTop)
        }
        .background(Brand.theme.canvas)
        .tabBarClearance()
    }

    // MARK: - 篩選

    /// 篩選膠囊橫向一排，可以滑到螢幕左邊外；最右邊固定「清單｜格狀」，不跟著滑
    private var filterRow: some View {
        HStack(spacing: Gap.s2) {
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Gap.s2) {
                    chip(.all, title: "全部", count: file.entries.count)
                    chip(.pinned, title: "固定", icon: "pin", count: file.entries.filter(\.pinned).count)
                    ForEach(file.tags, id: \.self) { tag in
                        chip(.tag(tag), title: "＃" + tag, count: tagCounts[tag] ?? 0)
                    }
                }
                .padding(.leading, Metric.screenMargin)
                .padding(.trailing, Gap.s6)
            }
            .padding(.leading, -Metric.screenMargin)
            // 右邊淡出：看得出後面還有，可以滑
            .overlay(alignment: .trailing) {
                LinearGradient(
                    colors: [Brand.theme.canvas.opacity(0), Brand.theme.canvas],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                .frame(width: Gap.s6 + Gap.s1)
                .allowsHitTesting(false)
                .accessibilityHidden(true)
            }
            LayoutPicker(layout: $layout)
        }
    }

    private func chip(_ item: Filter, title: String, icon: String? = nil, count: Int) -> some View {
        DomyFilterChip(title: title, icon: icon, count: count, selected: filter == item) {
            filter = item
        }
    }

    // MARK: - 單欄清單

    /// 「固定」一組、「最近」一組；哪組沒有就不出現
    private var list: some View {
        let entries = shown
        let pinned = entries.filter(\.pinned)
        let recent = entries.filter { !$0.pinned }
        return VStack(alignment: .leading, spacing: Gap.s5) {
            if !pinned.isEmpty {
                group("固定", pinned)
            }
            if !recent.isEmpty {
                group("最近", recent)
            }
        }
    }

    private func group(_ title: String, _ entries: [ClipboardHistory.Entry]) -> some View {
        VStack(alignment: .leading, spacing: Gap.s2) {
            Text(title)
                .font(Typo.footnote.font.weight(.semibold))
                .foregroundStyle(Ink.textSecondary)
                .padding(.leading, Gap.s4)
                .accessibilityAddTraits(.isHeader)
            LazyVStack(spacing: Gap.s2 + Gap.s1 / 2) {
                ForEach(entries) { entry in
                    card(entry, lines: 3)
                }
            }
        }
    }

    // MARK: - 兩欄格狀

    /// 兩欄：每張放進目前估起來比較矮的那欄（像 Google Keep）
    private var columns: some View {
        let split = Self.split(shown)
        return HStack(alignment: .top, spacing: Gap.s2 + Gap.s1 / 2) {
            column(split[0])
            column(split[1])
        }
    }

    private func column(_ entries: [ClipboardHistory.Entry]) -> some View {
        LazyVStack(spacing: Gap.s2 + Gap.s1 / 2) {
            ForEach(entries) { entry in
                card(entry, lines: 8)
            }
        }
        .frame(maxWidth: .infinity, alignment: .top)
    }

    /// 一張卡片：點了編輯、長按選單（清單和格狀一樣）
    private func card(_ entry: ClipboardHistory.Entry, lines: Int) -> some View {
        NoteCard(entry: entry, lines: lines)
            .onTapGesture {
                editing = entry
            }
            .contextMenu {
                cardMenu(entry)
            }
    }

    @ViewBuilder private func cardMenu(_ entry: ClipboardHistory.Entry) -> some View {
        Button {
            UIPasteboard.general.string = entry.text
        } label: {
            Label("複製", systemImage: "doc.on.doc")
        }
        Button {
            change { $0.togglePin(entry.id) }
            // 「釘起來」那張貼紙：長按選單固定的當下就算，不用等回到前景
            Achievements.check()
        } label: {
            Label(entry.pinned ? "取消固定" : "固定", systemImage: entry.pinned ? "pin.slash" : "pin")
        }
        Button(role: .destructive) {
            change { $0.remove(entry.id) }
        } label: {
            Label("刪除", systemImage: "trash")
        }
    }

    /// 估每張卡片的高：字數換算成行數（最多 8 行），加上時間那一行
    private static func split(_ entries: [ClipboardHistory.Entry]) -> [[ClipboardHistory.Entry]] {
        var out: [[ClipboardHistory.Entry]] = [[], []]
        var heights = [0, 0]
        for entry in entries {
            let lines = min(8, entry.text.count / 10 + 1) + 1 + 2
            let column = heights[0] <= heights[1] ? 0 : 1
            out[column].append(entry)
            heights[column] += lines
        }
        return out
    }

    private static let emptyHint = "在別的 App 複製文字後，打字時按豆鍵工具列的剪貼簿鍵，就會存到這裡。"
        + "也可以按右上角的＋自己新增常用的文字。"

    // MARK: - 資料

    /// 篩選＋搜尋後要顯示的，固定的在上面、新的在前
    private var shown: [ClipboardHistory.Entry] {
        let query = search.trimmingCharacters(in: .whitespaces)
        return file.sorted.filter { entry in
            let matches = switch filter {
            case .all: true
            case .pinned: entry.pinned
            case let .tag(name): entry.tags.contains(name)
            }
            return matches && (query.isEmpty || entry.text.localizedCaseInsensitiveContains(query))
        }
    }

    /// 每個標籤有幾筆（篩選膠囊的數量、管理標籤那頁顯示用）
    private var tagCounts: [String: Int] {
        var counts: [String: Int] = [:]
        for entry in file.entries {
            for tag in entry.tags {
                counts[tag, default: 0] += 1
            }
        }
        return counts
    }

    /// 按＋：開一筆還沒存的空白
    private func addNew() {
        editing = ClipboardHistory.Entry(id: UUID(), text: "", pinned: false, updated: Date(), manual: true)
    }

    private func change(_ edit: (inout ClipboardHistory.File) -> Void) {
        if ClipboardHistory.update(edit) == nil {
            saveFailed = true
        }
        reload()
    }

    private func reload() {
        file = ClipboardHistory.load()
        if case let .tag(name) = filter, !file.tags.contains(name) {
            filter = .all
        }
    }
}

/// 一張卡片：文字（清單最多 3 行、格狀最多 8 行），下面一行時間＋標籤，固定的右上角有圖釘
private struct NoteCard: View {
    let entry: ClipboardHistory.Entry
    let lines: Int

    var body: some View {
        VStack(alignment: .leading, spacing: Gap.s2) {
            Text(entry.text)
                .font(Typo.subheadline.font)
                .foregroundStyle(Ink.textPrimary)
                .lineLimit(lines)
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.trailing, entry.pinned ? Gap.s4 : 0)
            meta
        }
        .padding(Gap.s3 + Gap.s1 / 2)
        .overlay(alignment: .topTrailing) {
            if entry.pinned {
                Image(systemName: "pin.fill")
                    .font(.caption2)
                    .foregroundStyle(Brand.theme.accent)
                    .padding(Gap.s3)
                    .accessibilityLabel("已固定")
            }
        }
        .background(Ink.surface, in: RoundedRectangle(cornerRadius: Corner.lg))
        .contentShape(RoundedRectangle(cornerRadius: Corner.lg))
    }

    /// 時間（多久前改過或讀到的）＋標籤膠囊；同一行放不下（格狀、字大）就把標籤排到下一行
    private var meta: some View {
        ViewThatFits(in: .horizontal) {
            HStack(spacing: Gap.s2) {
                time
                tags
            }
            VStack(alignment: .leading, spacing: Gap.s1) {
                time
                tags
            }
        }
    }

    private var time: some View {
        Text(entry.updated.formatted(.relative(presentation: .named)))
            .font(Typo.footnote.font)
            .foregroundStyle(Ink.textSecondary)
            .lineLimit(1)
    }

    @ViewBuilder private var tags: some View {
        if !entry.tags.isEmpty {
            DomyPill(text: entry.tags.map { "＃" + $0 }.joined(separator: " "))
        }
    }
}

/// 「清單｜格狀」小分段，只有圖示。淺灰膠囊槽，選中那格產品色淡底；每格點擊範圍 44pt
private struct LayoutPicker: View {
    @Binding var layout: ClipboardView.Layout

    var body: some View {
        HStack(spacing: 0) {
            option(.list, icon: "rectangle.grid.1x2", label: "清單")
            option(.grid, icon: "square.grid.2x2", label: "格狀")
        }
        .background {
            Capsule()
                .fill(Ink.surfaceMuted)
                .frame(height: Metric.buttonCompact)
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("顯示方式")
    }

    private func option(_ item: ClipboardView.Layout, icon: String, label: String) -> some View {
        let selected = layout == item
        return Button {
            layout = item
        } label: {
            Image(systemName: icon)
                .font(Typo.subheadline.font)
                .foregroundStyle(selected ? Brand.theme.strong : Ink.textSecondary)
                .frame(width: Metric.touch - Gap.s1 - Gap.s1 / 2, height: Metric.buttonCompact - Gap.s1 - Gap.s1 / 2)
                .background(selected ? Brand.theme.soft : Color.clear, in: Capsule())
                .frame(width: Metric.touch, height: Metric.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        // 圖示跟著字級放大，但格子大小固定，放到最大會擠出格子
        .dynamicTypeSize(...DynamicTypeSize.xxxLarge)
        .accessibilityLabel(label)
        .accessibilityAddTraits(selected ? .isSelected : [])
    }
}
