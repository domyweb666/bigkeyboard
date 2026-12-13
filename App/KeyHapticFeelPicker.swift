import SwiftUI

/// 進階細調的「手感」區：一組一組的起點（推薦、機械軸、配按鍵聲，各有小標）＋我的軸＋「＋ 存成我的軸」。
/// 點一張就換成那組震動參數；往下拉滑桿改過之後，可以存成新的一把我的軸（連現在的按鍵聲一起存），
/// 或者（從我的軸那張改的）直接更新那一張。長按我的軸：蓋過、重新命名、刪除。
/// 我的軸（KeyHapticSavedFeel）原本叫「自己存的」，2026-12-13 起也排在選擇機械軸七種軸下面
struct KeyHapticFeelPicker: View {
    @Binding var tuning: KeyHapticTuning
    /// 換了一張卡：震一下給手指摸
    let picked: () -> Void

    @State private var saved = KeyHapticSavedFeel.load()
    /// 最後點的那一張（顯示「從哪一張改過」用）
    @State private var origin: Origin?
    @State private var naming: Naming?
    @State private var draftName = ""

    private enum Origin: Equatable {
        case preset(String)
        case saved(UUID)
    }

    private enum Naming: Equatable {
        case new
        case rename(UUID)
    }

    private static let columns = [GridItem(.flexible(), spacing: Gap.s2), GridItem(.flexible())]

    var body: some View {
        DomySection("手感", footer: status) {
            VStack(alignment: .leading, spacing: Gap.s3) {
                ForEach(KeyHapticPresetGroup.groups) { group in
                    GroupHeader(title: group.title)
                    LazyVGrid(columns: Self.columns, spacing: Gap.s2) {
                        presetCards(group)
                    }
                    if group.title == KeyHapticPresetGroup.soundTitle {
                        FollowSoundRow { preset in
                            choose(.preset(preset.name), preset.tuning)
                        }
                    }
                }
                GroupHeader(title: "我的軸")
                LazyVGrid(columns: Self.columns, spacing: Gap.s2) {
                    savedCards
                    if saved.count < KeyHapticSavedFeel.limit {
                        AddFeelCard {
                            startNaming(.new, name: KeyHapticSavedFeel.nextName(in: saved))
                        }
                    }
                }
                if let feel = modifiedSaved {
                    Button("更新「\(feel.name)」") {
                        update(feel.id)
                    }
                    .buttonStyle(DomyButtonStyle(kind: .secondary, compact: true))
                }
            }
            .padding(.vertical, Gap.s3)
        }
        // presenting：按「存」時 isPresented 可能已經先被設成 false（naming 變 nil），所以把是哪一種帶進來
        .alert(namingTitle, isPresented: namingShown, presenting: naming) { kind in
            TextField("名字", text: $draftName)
            Button("存") {
                commitName(kind)
            }
            Button("取消", role: .cancel) {}
        }
    }

    /// 一組的卡。「推薦」小標只有推薦那一組有
    private func presetCards(_ group: KeyHapticPresetGroup) -> some View {
        let badge: String? = group.title == KeyHapticPresetGroup.recommendedTitle ? "推薦" : nil
        return ForEach(group.presets) { preset in
            FeelCard(name: preset.name, detail: preset.detail, badge: badge, selected: preset.tuning == tuning) {
                choose(.preset(preset.name), preset.tuning)
            }
        }
    }

    private var savedCards: some View {
        ForEach(saved) { feel in
            FeelCard(name: feel.name, detail: feel.tuning.shortLine, badge: nil, selected: feel.tuning == tuning) {
                // 這裡只換震動、不換按鍵聲：按鍵聲一換，「選按鍵聲時，震動跟著換」開著的話會把震動蓋掉。
                // 連聲音一起換到選擇機械軸點我的軸
                choose(.saved(feel.id), feel.tuning)
            }
            .contextMenu {
                Button("用現在的參數蓋過", systemImage: "square.and.arrow.down") {
                    update(feel.id)
                }
                Button("重新命名", systemImage: "pencil") {
                    startNaming(.rename(feel.id), name: feel.name)
                }
                Button("刪除", systemImage: "trash", role: .destructive) {
                    delete(feel.id)
                }
            }
        }
    }

    // MARK: - 狀態

    /// 現在的參數不是任何一張卡：從哪一張改的
    private var status: String {
        if tuning == .standard {
            return "現在是預設的震法（黑軸的震動）。點一張卡，再按上面的試打區摸摸看。"
        }
        let matches = KeyHapticPreset.all.contains { $0.tuning == tuning } || saved.contains { $0.tuning == tuning }
        if matches, saved.isEmpty {
            return "往下拉滑桿可以從這一張改。改好按「＋ 存成我的軸」留下來。"
        }
        if matches {
            return "長按我的軸：蓋過、重新命名、刪除。"
        }
        if saved.count >= KeyHapticSavedFeel.limit, modifiedSaved == nil {
            return "我的軸已經 \(KeyHapticSavedFeel.limit) 把，長按一把刪掉或蓋過，才存得下這組。"
        }
        if let name = originName {
            if modifiedSaved != nil {
                return "從「\(name)」改過，還沒存。按下面的「更新」存回那一張，或「＋ 存成我的軸」另存一把。"
            }
            return "從「\(name)」改過，還沒存。按「＋ 存成我的軸」留下來。"
        }
        return "這組還沒存。按「＋ 存成我的軸」留下來。"
    }

    private var originName: String? {
        switch origin {
        case let .preset(name): name
        case let .saved(id): saved.first { $0.id == id }?.name
        case nil: nil
        }
    }

    /// 從自己存的那一張改過、還沒存回去：給「更新」按鈕用
    private var modifiedSaved: KeyHapticSavedFeel? {
        guard case let .saved(id) = origin, let feel = saved.first(where: { $0.id == id }),
              feel.tuning != tuning
        else { return nil }
        return feel
    }

    private var namingTitle: String {
        naming == .new ? "幫這把軸取個名字" : "重新命名"
    }

    private var namingShown: Binding<Bool> {
        Binding(
            get: { naming != nil },
            set: { shown in
                if !shown {
                    naming = nil
                }
            }
        )
    }

    // MARK: - 動作

    private func choose(_ card: Origin, _ new: KeyHapticTuning) {
        origin = card
        tuning = new
        picked()
    }

    private func startNaming(_ kind: Naming, name: String) {
        draftName = name
        naming = kind
    }

    private func commitName(_ kind: Naming) {
        let name = draftName.trimmingCharacters(in: .whitespacesAndNewlines)
        defer { naming = nil }
        guard !name.isEmpty else { return }
        switch kind {
        case .new:
            let feel = KeyHapticSavedFeel(name: name, tuning: tuning, sound: KeySoundStyle.saved.rawValue)
            saved.append(feel)
            origin = .saved(feel.id)
        case let .rename(id):
            guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
            saved[index].name = name
        }
        KeyHapticSavedFeel.store(saved)
    }

    private func update(_ id: UUID) {
        guard let index = saved.firstIndex(where: { $0.id == id }) else { return }
        saved[index].tuning = tuning
        saved[index].sound = KeySoundStyle.saved.rawValue
        origin = .saved(id)
        KeyHapticSavedFeel.store(saved)
    }

    private func delete(_ id: UUID) {
        saved.removeAll { $0.id == id }
        if origin == .saved(id) {
            origin = nil
        }
        KeyHapticSavedFeel.store(saved)
    }
}

private extension KeyHapticTuning {
    /// 我的軸卡上那一行小字：一眼看出大概是哪一種
    var shortLine: String {
        switch engine {
        case .fine:
            String(format: "細調｜力道 %.2f、銳利 %.2f", letter.intensity, letter.sharpness)
                + (pre.isActive ? "，觸底前\(pre.kind.title)" : "")
                + (release.intensity > 0 || releasePre.isActive ? "，放開也震" : "")
        case .system:
            String(format: "系統輕點・%@｜力道 %.2f", style.title, letter.intensity)
        }
    }
}

/// 「配按鍵聲」那組底下的開關：開著的話，在設定頁換按鍵聲，震動跟著換成同名那張。
/// 打開的當下就換成現在這套聲音配的那張（沒有配的不換）。底下一行寫現在的按鍵聲配哪一張
private struct FollowSoundRow: View {
    /// 打開時換成這一張
    let turnedOn: (KeyHapticPreset) -> Void

    @AppStorage(KeyHapticFollowsSound.storageKey, store: SpaceKeySetting.defaults)
    private var follows = false

    var body: some View {
        VStack(alignment: .leading, spacing: Gap.s1) {
            VeggieToggleRow(icon: "speaker.wave.2", title: "選按鍵聲時，震動跟著換", isOn: $follows)
            Text(note)
                .font(Typo.footnote.font)
                .foregroundStyle(Ink.textSecondary)
                .fixedSize(horizontal: false, vertical: true)
        }
        .onChange(of: follows) { _, on in
            guard on, let preset = KeyHapticPreset.matched(for: KeySoundStyle.saved) else { return }
            turnedOn(preset)
        }
    }

    private var note: String {
        let sound = KeySoundStyle.saved
        guard KeyHapticPreset.matched(for: sound) != nil else {
            return "現在的按鍵聲「\(sound.title)」沒有配好的震動，換它時震動不變。"
        }
        return "現在的按鍵聲「\(sound.title)」配同名那張。"
    }
}

/// 卡片上面那一組的小標（推薦、機械軸、配按鍵聲、我的軸）
private struct GroupHeader: View {
    let title: String

    var body: some View {
        Text(title)
            .font(Typo.footnote.font.weight(.semibold))
            .foregroundStyle(Ink.textSecondary)
            .accessibilityAddTraits(.isHeader)
    }
}

/// 一張手感卡：名字（推薦的多一個小標）＋一句話。選中的產品色框
private struct FeelCard: View {
    let name: String
    let detail: String
    let badge: String?
    let selected: Bool
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            VStack(alignment: .leading, spacing: Gap.s1) {
                HStack(spacing: Gap.s1) {
                    Text(name)
                        .font(Typo.callout.font.weight(.semibold))
                        .foregroundStyle(Ink.textPrimary)
                        .lineLimit(1)
                    if let badge {
                        DomyPill(text: badge, tone: .soft)
                    }
                }
                Text(detail)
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

/// 「＋ 存成我的軸」：把現在的參數和按鍵聲存成一把我的軸
private struct AddFeelCard: View {
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Label("存成我的軸", systemImage: "plus")
                .font(Typo.callout.font.weight(.semibold))
                .foregroundStyle(Brand.theme.accent)
                .padding(Gap.s3)
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .overlay {
                    RoundedRectangle(cornerRadius: Corner.lg)
                        .strokeBorder(Brand.theme.accent, style: StrokeStyle(lineWidth: 1.5, dash: [5, 4]))
                }
                .contentShape(RoundedRectangle(cornerRadius: Corner.lg))
        }
        .buttonStyle(.plain)
    }
}
