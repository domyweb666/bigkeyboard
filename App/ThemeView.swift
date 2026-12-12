import StoreKit
import SwiftUI

/// 一款主題在主題頁上的狀態
enum ThemeStatus: Equatable {
    /// 擁有，而且鍵盤正在用
    case inUse
    /// 擁有，沒在用
    case owned
    /// 沒買，Apple 給的價格
    case price(String)
    /// 沒買，還在跟 Apple 問價格
    case loading
    /// 沒買，價格沒載到（逾時、沒網路）
    case unavailable
}

/// 主題頁（改版 A）：選鍵盤的鍵帽配色、字體、圓角。冷灰免費，其他主題要先買（App 內購買，非消耗性）。
/// 上面一張白卡是大預覽（3D 鍵盤、主題名、淺色｜深色、說明），下面一排橫滑的縮圖，點了上面馬上換成那款；
/// 再下面一顆照狀態變字的按鈕（使用中／換成這款／買下這款）。選好後鍵盤下次叫出來就換上
struct ThemeView: View {
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.scenePhase) private var scenePhase
    @State private var selected = KeyboardTheme.saved
    /// 大預覽正在看的那款（點縮圖換）；一打開是鍵盤正在用的那款
    @State private var previewed = KeyboardTheme.saved
    /// 預覽看淺色還是深色；nil 是還沒切過，跟著目前的外觀
    @State private var previewDark: Bool?
    /// 跟 Apple 拿到的商品（價格），以產品 ID 為 key
    @State private var products: [String: Product] = [:]
    /// 擁有的付費主題產品 ID
    @State private var owned: Set<String> = []
    /// 價格載入中：轉圈。載不到（逾時、沒網路）改顯示「點一下重試」，不能讓人看著一直轉
    @State private var loading = true
    /// 購買、恢復購買進行中：整頁先不能點
    @State private var busy = false
    @State private var reloading = false
    @State private var message: String?

    var body: some View {
        // 一般字級整頁放得下、不捲（basedOnSize）；字放大放不下才捲，手指在 3D 鍵盤上拖只轉鍵盤（ThemeKeyboard3DView）
        ScrollView {
            VStack(alignment: .leading, spacing: 0) {
                DomyTitle("主題")
                ThemeHero(theme: previewed, dark: dark) { previewDark = $0 }
                    .padding(.top, Gap.s3 + Gap.s1 / 2)
                thumbnails
                    .padding(.top, Gap.s3)
                actionButton
                    .padding(.top, Gap.s3 + Gap.s1 / 2)
                note
                    .padding(.top, Gap.s3)
                restoreButton
                    .padding(.top, Gap.s1 / 2)
            }
            .padding(.horizontal, Metric.screenMargin)
            .padding(.top, PageMetric.titleTop)
        }
        .scrollBounceBehavior(.basedOnSize)
        .background(Brand.theme.canvas)
        .tabBarClearance()
        .disabled(busy)
        .alert(message ?? "", isPresented: messageShown) {
            Button("好") {}
        }
        .task {
            await reload()
        }
        .onChange(of: scenePhase) {
            if scenePhase == .active {
                Task { await reload() }
            }
        }
    }

    /// 預覽和縮圖用淺色還是深色：切過就照切的，沒切過跟著 App 目前的外觀
    private var dark: Bool {
        previewDark ?? (colorScheme == .dark)
    }

    /// 8 款主題排成一條橫滑列，滑到螢幕邊。點一格，上面大預覽換成那款
    private var thumbnails: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: Gap.s4) {
                    ForEach(KeyboardTheme.allCases) { theme in
                        Button {
                            pick(theme)
                        } label: {
                            ThemeCard(theme: theme, dark: dark, status: status(theme), selected: theme == previewed)
                        }
                        .buttonStyle(.plain)
                        .accessibilityAddTraits(theme == previewed ? .isSelected : [])
                        .id(theme)
                    }
                }
                // 同一排的格子一樣高（字放大時名稱折行，整排跟著最高的那格）
                .fixedSize(horizontal: false, vertical: true)
                .background(PromptTouches())
            }
            .contentMargins(.horizontal, Metric.screenMargin, for: .scrollContent)
            .padding(.horizontal, -Metric.screenMargin)
            // 鍵盤正在用的是後面幾款時，一打開就看得到它那格
            .onAppear {
                proxy.scrollTo(previewed, anchor: .center)
            }
        }
    }

    /// 整寬的主按鈕：照大預覽那款的狀態變字
    @ViewBuilder private var actionButton: some View {
        switch status(previewed) {
        case .inUse:
            Button("使用中") {}
                .buttonStyle(DomyButtonStyle())
                .disabled(true)
        case .owned:
            Button("換成這款") {
                Task { await tap(previewed) }
            }
            .buttonStyle(DomyButtonStyle())
        case let .price(price):
            Button("買下這款　\(price)") {
                Task { await tap(previewed) }
            }
            .buttonStyle(DomyButtonStyle())
        case .loading:
            ProgressView()
                .frame(maxWidth: .infinity, minHeight: Metric.button)
                .accessibilityLabel("價格載入中")
        case .unavailable:
            Button {
                Task { await tap(previewed) }
            } label: {
                Label("價格沒載入，點一下重試", systemImage: "arrow.clockwise")
            }
            .buttonStyle(DomyButtonStyle(kind: .secondary))
        }
    }

    /// 按鈕下面一行小字：沒買的寫一次買斷；擁有的寫怎麼換上（沒開完全取用時鍵盤一律用冷灰）
    @ViewBuilder private var note: some View {
        switch status(previewed) {
        case .price:
            noteText("一次買斷，換手機用「恢復購買」拿回來")
        case .inUse, .owned:
            noteText(Self.ownedNote)
        case .loading, .unavailable:
            EmptyView()
        }
    }

    private static let ownedNote = "鍵盤正開著的話，收起來再叫出來就會換上。要開「允許完全取用」，鍵盤才換得了主題；沒開時鍵盤一律用冷灰。"

    private func noteText(_ text: String) -> some View {
        Text(text)
            .font(Typo.footnote.font)
            .foregroundStyle(Ink.textSecondary)
            .multilineTextAlignment(.center)
            .frame(maxWidth: .infinity)
    }

    /// 最下面一行置中的文字鈕：換手機或重裝 App 後，把買過的主題拿回來
    private var restoreButton: some View {
        Button {
            Task { await restore() }
        } label: {
            Text("恢復購買")
                .font(Typo.body.font)
                .foregroundStyle(Brand.theme.strong)
                .frame(maxWidth: .infinity, minHeight: Metric.touch)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
    }

    private var messageShown: Binding<Bool> {
        Binding(
            get: { message != nil },
            set: { shown in
                if !shown {
                    message = nil
                }
            }
        )
    }

    /// 點縮圖：大預覽換成這款。成就「試衣間」算看過這款
    private func pick(_ theme: KeyboardTheme) {
        previewed = theme
        Achievements.recordTheme(theme)
    }

    private func status(_ theme: KeyboardTheme) -> ThemeStatus {
        if isOwned(theme) {
            return theme == selected ? .inUse : .owned
        }
        if let id = theme.productID, let product = products[id] {
            return .price(product.displayPrice)
        }
        return loading ? .loading : .unavailable
    }

    private func isOwned(_ theme: KeyboardTheme) -> Bool {
        theme.productID.map(owned.contains) ?? true
    }

    /// 主按鈕：擁有的就換上；沒買的跳出 Apple 的購買視窗，買到就直接換上
    private func tap(_ theme: KeyboardTheme) async {
        if isOwned(theme) {
            select(theme)
            return
        }
        guard let id = theme.productID, let product = products[id] else {
            // 價格沒載入時點了就重新跟 Apple 要一次
            await reload()
            return
        }
        busy = true
        let outcome = await ThemePurchases.buy(product)
        busy = false
        switch outcome {
        case .purchased:
            owned.insert(id)
            select(theme)
            // 付款視窗剛關不接著跳評分視窗；新主題也還沒在鍵盤上看過
            ReviewPrompt.hold()
        case .pending:
            message = "購買等待確認中（例如等家長同意），確認後回到這頁就會解鎖。"
        case .failed:
            message = "購買沒有完成，請稍後再試。"
            ReviewPrompt.hold()
        case .cancelled:
            break
        }
    }

    private func select(_ theme: KeyboardTheme) {
        selected = theme
        theme.save()
    }

    /// 跟 Apple 對一次：價格、擁有哪些主題；選中的主題不再擁有就換回冷灰。
    /// 兩件同時問，都有時限：價格最久約 20 秒（試兩次）、購買紀錄最久約 10 秒，時間到一定停止轉圈
    private func reload() async {
        // 打開 App 時 .task 和回到前景會同時叫，正在載就不再疊一次
        guard !reloading else { return }
        reloading = true
        loading = true
        async let freshOwned = ThemePurchases.owned()
        // 這次沒拿到就留著上次的價格
        if let fetched = await ThemePurchases.products() {
            products = fetched
        }
        loading = false
        // 購買紀錄沒讀完是「不知道」，不是「沒買」：不能拿來把主題換回冷灰
        if let fresh = await freshOwned {
            owned = fresh
            ThemePurchases.checkSavedTheme(owned: fresh)
            selected = KeyboardTheme.saved
        }
        reloading = false
    }

    private func restore() async {
        busy = true
        let restored = await ThemePurchases.restore()
        busy = false
        guard let restored else {
            message = "恢復失敗，請確認已登入 Apple 帳號後再試。"
            ReviewPrompt.hold()
            return
        }
        owned = restored
        message = restored.isEmpty ? "這個 Apple 帳號沒有買過主題。" : "已恢復 \(restored.count) 款主題。"
    }
}
