import AppKit
import SwiftUI

@MainActor
struct ProfilesPage: View {
    @ObservedObject var model: DashboardModel
    @Environment(\.appColorMode) private var colorMode
    let onNewProfile: () -> Void
    let onDuplicate: (UUID) -> Void

    let onRename: (KeyProfile) -> Void

    @State private var deleting: KeyProfile?
    @FocusState private var focusedRowID: UUID?
    @State private var query = ""
    @State private var previewedID: UUID?

    private let secondaryText = SettingsStyle.secondaryLabel

    private var secondaryButton: SettingsActionButtonStyle {
        SettingsActionButtonStyle()
    }

    var body: some View {
        let bindings = Dictionary(grouping: model.configuration.harnesses, by: \.profileID)
        let profiles = matchingProfiles(bindings: bindings)
        let selected = profiles.first { $0.id == previewedID }
            ?? profiles.first { $0.id == model.selectedProfileID }
            ?? profiles.first
        let selectedID = selected?.id

        SettingsWorkspace {
            library(profiles, selectedID: selectedID, bindings: bindings)
        } detail: {
            if let selected {
                GeometryReader { pane in
                    // Size the cards against the pane, including room for a native scroll bar.
                    let gutter = NSScroller.scrollerWidth(for: .regular, scrollerStyle: .legacy)
                    ScrollView {
                        VStack(spacing: SettingsStyle.Spacing.groups) {
                            profileDetails(selected, bindings: bindings[selected.id] ?? [])
                            keyPreview(selected)
                        }
                        .frame(maxWidth: 880)
                        .padding(SettingsStyle.Spacing.groups)
                        .frame(width: max(0, pane.size.width - gutter))
                        .frame(maxWidth: .infinity, alignment: .leading)
                    }
                }
            } else {
                SettingsEmpty(symbol: "magnifyingglass", title: "没有匹配的方案",
                              detail: "试试其他方案名称或绑定应用名称。")
                    .padding(SettingsStyle.Spacing.groups)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(SettingsStyle.panelBackground)
        .clipShape(.rect(cornerRadius: SettingsStyle.panelRadius))
        .overlay {
            RoundedRectangle(cornerRadius: SettingsStyle.panelRadius)
                .strokeBorder(SettingsStyle.workspaceDivider)
                .allowsHitTesting(false)
        }
        .font(SettingsStyle.Typography.body)
        .onChange(of: model.controllerProfile.id) {
            focusedRowID = nil
        }
        .confirmationDialog("删除按键方案？", isPresented: Binding(get: { deleting != nil }, set: { if !$0 { deleting = nil } }),
                            titleVisibility: .visible, presenting: deleting) { profile in
            Button("删除方案", role: .destructive) {
                model.deleteProfile(profile.id)
                deleting = nil
            }
            Button("取消", role: .cancel) { deleting = nil }
        } message: { profile in Text(deletionMessage(profile)) }
    }

    private func matchingProfiles(bindings: [UUID: [HarnessBinding]]) -> [KeyProfile] {
        let search = query.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !search.isEmpty else { return model.configuration.profiles }
        return model.configuration.profiles.filter { profile in
            profile.name.localizedStandardContains(search)
                || (bindings[profile.id] ?? []).contains { $0.name.localizedStandardContains(search) }
        }
    }

    private func library(_ profiles: [KeyProfile], selectedID: UUID?,
                         bindings: [UUID: [HarnessBinding]]) -> some View {
        VStack(spacing: 0) {
            SettingsLibraryHeader(title: "方案库", count: profiles.count) {
                Button(action: onNewProfile) {
                    Image(systemName: "plus").frame(width: 20)
                }
                .buttonStyle(secondaryButton)
                .disabled(!model.canAddProfile)
                .accessibilityLabel("新建方案")
                .help(model.canAddProfile ? "新建方案" : "已达到自定义方案上限")
            }

            SettingsSearchField(prompt: "搜索方案或应用", query: $query)
                .onExitCommand { query = "" }
                .padding(.horizontal, SettingsStyle.Spacing.groups)
                .padding(.bottom, SettingsStyle.Spacing.controls)
            Divider()
            ScrollViewReader { proxy in
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(profiles) { profile in
                            libraryRow(profile, selected: profile.id == selectedID, bindings: bindings[profile.id] ?? [])
                                .id(profile.id)
                                .onKeyPress(.upArrow) { browseLibrary(-1, in: profiles, using: proxy) }
                                .onKeyPress(.downArrow) { browseLibrary(1, in: profiles, using: proxy) }
                        }
                    }
                    .padding(SettingsStyle.Spacing.inline)
                }
                .onChange(of: selectedID, initial: true) { _, id in
                    if let id { proxy.scrollTo(id) }
                }
            }
        }
    }

    private func libraryRow(_ profile: KeyProfile, selected: Bool, bindings: [HarnessBinding]) -> some View {
        let name = profile.name
        let bindingSummary = bindings.isEmpty ? "未绑定应用" : bindings.map(\.name).joined(separator: "、")
        let isDefault = profile.id == model.defaultProfile.id
        let isActive = profile.id == model.activeProfile.id
        return Button {
            previewedID = profile.id
        } label: {
            HStack(spacing: SettingsStyle.Spacing.inline) {
                Image(systemName: bindings.isEmpty ? "keyboard" : "app")
                    .font(SettingsStyle.Typography.panelTitle)
                    .foregroundStyle(selected ? colorMode.palette.selectionTint : secondaryText)
                    .frame(width: 32, height: 32)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 4) {
                    Text(name)
                        .font(SettingsStyle.Typography.body.weight(.medium))
                        .foregroundStyle(selected ? colorMode.palette.selectionTint : .primary)
                        .lineLimit(1)
                    Text(bindingSummary)
                        .font(SettingsStyle.Typography.caption)
                        .foregroundStyle(secondaryText)
                        .lineLimit(1)
                }
                Spacer(minLength: 0)
                if isActive {
                    Image(systemName: model.mappingStatus == .active ? "checkmark.circle.fill" : model.enabled ? "circle.dotted" : "pause.circle")
                        .foregroundStyle(model.mappingStatus == .active ? SettingsStyle.Status.success : secondaryText)
                        .accessibilityLabel(model.mappingStatus == .active ? "当前生效" : model.mappingStatus.rawValue)
                }
                if isDefault {
                    Text("默认")
                        .font(SettingsStyle.Typography.caption)
                        .foregroundStyle(secondaryText)
                        .fixedSize()
                }
            }
            .padding(.horizontal, SettingsStyle.Spacing.inline)
            .frame(minHeight: 52)
        }
        .buttonStyle(SettingsSidebarRowStyle(selected: selected, focused: focusedRowID == profile.id))
        .focused($focusedRowID, equals: profile.id)
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help("\(name) · \(bindingSummary)")
        .contextMenu {
            Button(isDefault ? "当前默认方案" : "设为默认方案") { model.setDefaultProfile(profile.id) }
                .disabled(isDefault)
        }
    }

    private func browseLibrary(_ offset: Int, in profiles: [KeyProfile], using proxy: ScrollViewProxy) -> KeyPress.Result {
        guard let index = profiles.firstIndex(where: { $0.id == focusedRowID }) else { return .ignored }
        guard profiles.indices.contains(index + offset) else { return .handled }
        let id = profiles[index + offset].id
        proxy.scrollTo(id)
        previewedID = id
        focusedRowID = id
        return .handled
    }

    private func profileHeader(_ profile: KeyProfile, iconHarness: HarnessBinding?) -> some View {
        let isDefault = profile.id == model.defaultProfile.id
        let isActive = profile.id == model.activeProfile.id
        let isMapping = model.mappingStatus == .active
        return HStack(spacing: SettingsStyle.Spacing.groups) {
            profileIcon(iconHarness, size: 36)
                .frame(width: 48, height: 48)
                .accessibilityHidden(true)
            HStack(spacing: SettingsStyle.Spacing.inline) {
                Text(profile.name)
                    .font(SettingsStyle.Typography.dialogTitle)
                    .lineLimit(2)
                    .textSelection(.enabled)
                    .accessibilityAddTraits(.isHeader)
                if isDefault {
                    SettingsStatus(title: "默认", color: colorMode.palette.selectionTint)
                        .fixedSize(horizontal: true, vertical: false)
                        .help("前台应用未绑定方案或已停用绑定时使用此方案。")
                }
                if isActive {
                    if isMapping {
                        SettingsStatus(success: "当前生效")
                    } else {
                        SettingsStatus(title: model.mappingStatus.rawValue, color: secondaryText)
                    }
                }
            }
            Spacer(minLength: 0)
            Button("编辑按键", systemImage: "pencil") {
                model.selectProfile(profile.id)
                model.page = .mapping
            }
            .buttonStyle(SettingsActionButtonStyle(prominent: true))
            .fixedSize()
        }
        .accessibilityElement(children: .contain)
    }

    private func keyPreviewItems(profile: KeyProfile) -> [KeyPreviewItem] {
        let controller = model.controllerProfile
        let inputs = model.controllerInputs + ControllerInput.stickDirections(for: controller.side)
        let mapping = model.configuration.effectiveMapping(profile.mapping, for: controller)
        let globalInputs = Set(model.globalButtons.compactMap(\.input))
        let voice = model.voiceButton
        return inputs.map { input in
            let isVoice = input == voice.input
            let assigned = Gesture.allCases.compactMap { gesture -> (Gesture, String)? in
                let action = mapping[input, gesture]
                guard action.action != .disabled else { return nil }
                let title = isVoice ? "\(voice.mode.title) · \(voice.shortcut.label)" : model.mappingSummary(action)
                return (gesture, title)
            }
            return KeyPreviewItem(input: input, isGlobal: isVoice || globalInputs.contains(input), assigned: assigned)
        }
    }

    /// Read-only summary of regular and global buttons.
    /// Uses Grid so each row's height is driven by whichever cell is taller.
    private func keyPreview(_ profile: KeyProfile) -> some View {
        let items = keyPreviewItems(profile: profile)
        let configured = items.filter { !$0.assigned.isEmpty }.count
        let half = (items.count + 1) / 2
        let left = items.prefix(half)
        let right = Array(items.dropFirst(half))
        return SettingsPanel(spacing: SettingsStyle.Spacing.controls) {
            HStack(alignment: .firstTextBaseline, spacing: SettingsStyle.Spacing.controls) {
                SettingsPanelHeading(title: "按键预览", symbol: "keyboard")
                Text("已设置 \(configured) / \(items.count) 个按键")
                    .font(SettingsStyle.Typography.caption)
                    .foregroundStyle(secondaryText)
            }
            Grid(alignment: .topLeading, horizontalSpacing: 0, verticalSpacing: 0) {
                ForEach(0..<left.count, id: \.self) { i in
                    if i > 0 {
                        GridRow {
                            Rectangle()
                                .fill(SettingsStyle.workspaceDivider)
                                .frame(height: 0.5)
                                .gridCellColumns(3)
                        }
                    }
                    GridRow {
                        keyCell(left[i])
                        Rectangle()
                            .fill(SettingsStyle.workspaceDivider)
                            .frame(width: 0.5)
                        if i < right.count {
                            keyCell(right[i])
                        } else {
                            Color.clear
                        }
                    }
                }
            }
            .background(SettingsStyle.pageBackground,
                        in: .rect(cornerRadius: SettingsStyle.controlRadius))
            .overlay {
                RoundedRectangle(cornerRadius: SettingsStyle.controlRadius)
                    .strokeBorder(SettingsStyle.workspaceDivider)
                    .allowsHitTesting(false)
            }
        }
    }

    private func keyCell(_ item: KeyPreviewItem) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            HStack(alignment: .top, spacing: SettingsStyle.Spacing.inline) {
                Label(item.input.label, systemImage: item.input.symbol)
                    .font(SettingsStyle.Typography.body.weight(.medium))
                    .lineLimit(1)
                    .frame(maxWidth: .infinity, alignment: .leading)
                if item.isGlobal {
                    Text("全局")
                        .font(SettingsStyle.Typography.caption.weight(.medium))
                        .foregroundStyle(colorMode.palette.selectionTint)
                        .padding(.horizontal, 6).padding(.vertical, 2)
                        .background(colorMode.palette.selectionBackground, in: Capsule())
                        .fixedSize()
                }
            }
            if item.assigned.isEmpty {
                Text("未设置")
                    .font(SettingsStyle.Typography.caption)
                    .foregroundStyle(secondaryText)
            } else {
                ForEach(item.assigned, id: \.0) { trigger, title in
                    HStack(spacing: 4) {
                        if item.assigned.count > 1 || trigger != .single {
                            Text(trigger.label)
                                .font(SettingsStyle.Typography.caption)
                                .foregroundStyle(secondaryText)
                                .frame(width: 24, alignment: .leading)
                        }
                        Text(title)
                            .font(SettingsStyle.Typography.caption)
                            .foregroundStyle(secondaryText)
                            .lineLimit(1)
                            .help(title)
                    }
                }
            }
        }
        .padding(.horizontal, SettingsStyle.Spacing.controls)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .accessibilityElement(children: .combine)
    }

    private func profileDetails(_ profile: KeyProfile, bindings: [HarnessBinding]) -> some View {
        let actions = profileActions(profile)

        return SettingsPanel(spacing: SettingsStyle.Spacing.controls) {
            profileHeader(profile, iconHarness: bindings.first)
            ViewThatFits(in: .horizontal) {
                HStack(spacing: SettingsStyle.Spacing.inline) {
                    profileBindings(bindings, scrollable: false)
                        .fixedSize(horizontal: true, vertical: false)
                    Spacer(minLength: 0)
                    actions
                }
                VStack(alignment: .leading, spacing: SettingsStyle.Spacing.controls) {
                    profileBindings(bindings, scrollable: true)
                    actions.frame(maxWidth: .infinity, alignment: .trailing)
                }
            }
        }
    }

    private func profileBindings(_ bindings: [HarnessBinding], scrollable: Bool) -> some View {
        let icons = HStack(spacing: SettingsStyle.Spacing.inline) {
            ForEach(bindings) { harness in
                let label = harness.enabled ? harness.name : "\(harness.name)（已停用）"
                ZStack(alignment: .bottomTrailing) {
                    profileIcon(harness, size: 24)
                        .frame(width: 28, height: 28)
                        .opacity(harness.enabled ? 1 : 0.65)
                    if !harness.enabled {
                        Image(systemName: "pause.circle.fill")
                            .font(SettingsStyle.Typography.caption)
                            .foregroundStyle(secondaryText)
                            .background(SettingsStyle.pageBackground, in: Circle())
                    }
                }
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(label)
                .help(label)
            }
        }

        return HStack(spacing: SettingsStyle.Spacing.inline) {
            Label("绑定应用", systemImage: "link")
                .font(SettingsStyle.Typography.body.weight(.semibold))
                .accessibilityAddTraits(.isHeader)
                .fixedSize()
            if bindings.isEmpty {
                Text("未绑定应用")
                    .foregroundStyle(secondaryText)
                    .fixedSize()
            } else if scrollable {
                ScrollView(.horizontal) { icons }
                    .scrollBounceBehavior(.basedOnSize)
                    .frame(height: 28)
            } else {
                icons
            }
        }
    }

    private func profileActions(_ profile: KeyProfile) -> some View {
        HStack(spacing: SettingsStyle.Spacing.inline) {
            if profile.id != model.defaultProfile.id {
                Button("设为默认") { model.setDefaultProfile(profile.id) }
            }
            Button("复制方案") { onDuplicate(profile.id) }
                .disabled(!model.canAddProfile)
            Button("重命名") { onRename(profile) }
            if model.configuration.profiles.count > 1 {
                Button("删除方案", role: .destructive) { deleting = profile }
            }
            Button("管理绑定") { model.page = .harnesses }
        }
        .buttonStyle(secondaryButton)
        .fixedSize()
    }

    private func profileIcon(_ harness: HarnessBinding?, size: CGFloat) -> some View {
        Group {
            if let url = harness?.installedApplicationURL {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path))
                    .resizable()
                    .scaledToFit()
                    .frame(width: size, height: size)
            } else if harness != nil {
                HarnessIcon(size: size * 0.76)
                    .foregroundStyle(colorMode.palette.selectionTint)
            } else {
                Image(systemName: "keyboard")
                    .font(.system(size: size * 0.68))
                    .foregroundStyle(colorMode.palette.selectionTint)
            }
        }
        .accessibilityHidden(true)
    }
    private func deletionMessage(_ profile: KeyProfile) -> String {
        let bindings = model.configuration.harnesses.filter { $0.profileID == profile.id }
        let builtIns = bindings.filter(\.isBuiltIn).map(\.name)
        let custom = bindings.filter { !$0.isBuiltIn }.map(\.name)
        let fallback = profile.id == model.defaultProfile.id
            ? (model.configuration.profiles.first { $0.id != profile.id } ?? model.defaultProfile) : model.defaultProfile
        var lines = ["将删除「\(profile.name)」。"]
        if profile.id == model.defaultProfile.id { lines.append("默认方案将改为「\(fallback.name)」。") }
        if !builtIns.isEmpty { lines.append("\(builtIns.joined(separator: "、")) 将改用「\(fallback.name)」，启用状态保留。") }
        if !custom.isEmpty { lines.append("同时移除应用绑定：\(custom.joined(separator: "、"))。") }
        lines.append("此操作无法撤销。")
        return lines.joined(separator: "\n")
    }
}

private struct KeyPreviewItem {
    let input: ControllerInput
    let isGlobal: Bool
    let assigned: [(Gesture, String)]
}
