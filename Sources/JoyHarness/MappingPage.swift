import AppKit
import SwiftUI

@MainActor
struct MappingPage: View {
    static let maximumWidth: CGFloat = 1120

    @Environment(\.appColorMode) private var colorMode
    @ObservedObject var model: DashboardModel
    let editing: ControllerInput?
    let onRenameProfile: () -> Void
    let onEdit: (ControllerInput, Gesture) -> Void
    var body: some View {
        VStack(spacing: SettingsStyle.Spacing.controls) {
            HStack(spacing: SettingsStyle.Spacing.controls) {
                Picker("编辑方案", selection: Binding(get: { model.selectedProfileID }, set: { model.selectProfile($0) })) {
                    ForEach(model.configuration.profiles) { Text($0.name).tag($0.id) }
                }
                .font(SettingsStyle.Typography.body)
                .tint(colorMode.palette.selectionTint)
                .frame(minWidth: 195, idealWidth: 270, maxWidth: 300)
                Button(action: onRenameProfile) { Image(systemName: "pencil") }
                    .accessibilityLabel("重命名当前按键方案")
                    .help("重命名当前按键方案")
                Divider().frame(height: 20)
                activeProfileStatus
                    .layoutPriority(1)
                Spacer(minLength: 0)
                bindingStatus
                Button("管理绑定") { model.page = .harnesses }
                    .fixedSize()
            }
            .buttonStyle(SettingsActionButtonStyle())
            .padding(.horizontal, SettingsStyle.controlPadding)
            .padding(.vertical, SettingsStyle.Spacing.inline)
            .background(SettingsStyle.panelBackground, in: .rect(cornerRadius: SettingsStyle.panelRadius))
            .overlay {
                RoundedRectangle(cornerRadius: SettingsStyle.panelRadius)
                    .strokeBorder(SettingsStyle.workspaceDivider).allowsHitTesting(false)
            }
            ControllerMappingDiagram(model: model, editing: editing, onEdit: onEdit)
        }
        .frame(maxWidth: Self.maximumWidth, maxHeight: .infinity, alignment: .top)
    }

    private var activeProfileStatus: some View {
        let profile = model.activeProfile
        let isEditingActiveProfile = profile.id == model.selectedProfileID
        let ready = model.mappingStatus == .active
        let title = ready ? (isEditingActiveProfile ? "当前生效" : "生效方案") : "当前方案"
        return Group {
            if model.enabled {
                HStack(spacing: 6) {
                    Label {
                        Text(title).foregroundStyle(ready ? SettingsStyle.Status.successText : SettingsStyle.secondaryLabel)
                    } icon: {
                        Image(systemName: ready ? "checkmark.circle.fill" : "rectangle.3.group")
                            .foregroundStyle(ready ? SettingsStyle.Status.success : SettingsStyle.secondaryLabel)
                    }
                    .fixedSize()
                    if !isEditingActiveProfile {
                        Text(profile.name)
                            .lineLimit(1)
                            .truncationMode(.tail)
                    }
                }
                .help("当前方案为「\(profile.name)」")
                .accessibilityElement(children: .ignore)
                .accessibilityLabel(ready ? "生效方案" : "当前方案")
                .accessibilityValue(profile.name)
            } else {
                Label("映射已暂停", systemImage: "pause.circle")
                    .foregroundStyle(.secondary)
            }
        }
        .font(SettingsStyle.Typography.body.weight(.semibold))
    }

    private var bindingStatus: some View {
        let bindings = model.configuration.harnesses.filter { $0.profileID == model.selectedProfileID }
        let description = bindings.isEmpty ? "编辑方案未绑定应用" : "编辑方案已绑定 \(bindings.map(\.name).joined(separator: "、"))"
        return HStack(spacing: SettingsStyle.Spacing.inline) {
            if bindings.isEmpty {
                Text("未绑定应用").foregroundStyle(.secondary).fixedSize()
            } else {
                ViewThatFits(in: .horizontal) {
                    bindingIcons(bindings).fixedSize(horizontal: true, vertical: false)
                    ScrollView(.horizontal) { bindingIcons(bindings) }.frame(height: 26)
                }
                Text("已绑定").foregroundStyle(SettingsStyle.secondaryLabel).fixedSize()
            }
        }
        .font(SettingsStyle.Typography.body)
        .frame(maxWidth: 200, alignment: .trailing)
        .help(description)
        .accessibilityElement(children: .ignore)
        .accessibilityLabel(description)
    }

    private func bindingIcons(_ bindings: [HarnessBinding]) -> some View {
        HStack(spacing: -4) {
            ForEach(bindings) { bindingIcon($0) }
        }
    }

    private func bindingIcon(_ binding: HarnessBinding) -> some View {
        Group {
            if let url = binding.installedApplicationURL {
                Image(nsImage: NSWorkspace.shared.icon(forFile: url.path)).resizable().scaledToFit().padding(2)
            } else {
                HarnessIcon(size: 14).foregroundStyle(colorMode.palette.selectionTint)
            }
        }
        .frame(width: 20, height: 20)
        .background(Color(nsColor: .controlBackgroundColor), in: Circle())
        .overlay { Circle().strokeBorder(Color.primary.opacity(0.12)) }
        .opacity(!binding.enabled ? 0.45 : 1)
    }
}

@MainActor
struct ControllerMappingDiagram: View {
    @Environment(\.appColorMode) private var colorMode
    @ObservedObject var model: DashboardModel
    var editing: ControllerInput? = nil
    var onEdit: ((ControllerInput, Gesture) -> Void)? = nil
    @State private var hoveredCard: ControllerInput?
    @State private var hoveredArtwork: ControllerInput?
    @FocusState private var focusedTrigger: TriggerFocus?
    @FocusState private var focusedArtwork: ControllerInput?

    private struct TriggerFocus: Hashable {
        let input: ControllerInput
        let gesture: Gesture
    }

    private var previewInput: ControllerInput? {
        editing ?? hoveredArtwork ?? hoveredCard ?? focusedArtwork ?? focusedTrigger?.input
    }
    private var emphasized: Set<ControllerInput> { model.pressed.union(previewInput.map { [$0] } ?? []) }
    private var side: JoyConSide { model.controllerProfile.side }
    private var columns: [[ControllerInput]] {
        let inputs: [[ControllerInput]] = side == .left
            ? [[.l, .leftStick, .up, .left, .down], [.zl, .minus, .leftSL, .right, .leftSR, .capture]]
            : [[.zr, .plus, .rightSR, .y, .rightSL, .c], [.r, .x, .a, .b, .rightStick, .home]]
        return inputs.map { $0.filter(model.controllerInputs.contains) }
    }

    var body: some View {
        let columns = columns
        let rowCount = CGFloat(columns.map(\.count).max() ?? 1)
        let maximumRowHeight: CGFloat = 68
        VStack(spacing: 0) {
            GeometryReader { proxy in
                let centerWidth = min(256, max(176, proxy.size.width * 0.22))
                let gaps = rowCount - 1
                let availableGap = (proxy.size.height - rowCount * maximumRowHeight) / max(1, gaps)
                let rowSpacing = min(SettingsStyle.Spacing.controls, max(SettingsStyle.Spacing.inline, availableGap))
                let rowHeight = max(0, (proxy.size.height - gaps * rowSpacing) / rowCount)
                let columnWidth = (proxy.size.width - centerWidth) / 2
                let artworkScale = min(proxy.size.height * 0.83 / JoyConArtwork.faceHeight,
                                       (centerWidth - 36) / JoyConArtwork.faceWidth)
                HStack(alignment: .top, spacing: 0) {
                    cardColumn(columns[0], height: rowHeight, spacing: rowSpacing).frame(width: columnWidth)
                    JoyConArtwork(side: side, pressed: emphasized,
                                  onSelect: onEdit.map { edit in { edit($0, .single) } },
                                  onHover: { if editing == nil { hoveredArtwork = $0 } },
                                  generation: model.controllerProfile.generation, showsStickDirections: true,
                                  focusedInput: $focusedArtwork)
                        .fixedSize()
                        .scaleEffect(artworkScale)
                        .frame(width: centerWidth, height: proxy.size.height)
                        .accessibilityHidden(onEdit == nil)
                    cardColumn(columns[1], height: rowHeight, spacing: rowSpacing).frame(width: columnWidth)
                }
                .overlayPreferenceValue(JoyConControlBounds.self) { anchors in
                    GeometryReader { geometry in
                        ZStack {
                            ForEach(connectors(columns: columns, anchors: anchors, in: geometry,
                                               columnWidth: columnWidth, centerWidth: centerWidth,
                                               faceWidth: JoyConArtwork.faceWidth * artworkScale,
                                               rowHeight: rowHeight, rowSpacing: rowSpacing)) { connector in
                                let highlighted = emphasized.contains(connector.id)
                                let color = highlighted ? colorMode.palette.selectionTint : SettingsStyle.workspaceDivider
                                let width: CGFloat = model.pressed.contains(connector.id) ? 2.5 : highlighted ? 2 : 1
                                connector.path
                                    .stroke(color, style: StrokeStyle(lineWidth: width, lineCap: .round, lineJoin: .round))
                                    .background {
                                        if highlighted {
                                            connector.path.stroke(SettingsStyle.pageBackground, lineWidth: width + 1.5)
                                        }
                                    }
                                    .zIndex(highlighted ? 1 : 0)
                            }
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    }
                    .allowsHitTesting(false)
                    .accessibilityHidden(true)
                }
            }
            .frame(maxHeight: rowCount * maximumRowHeight + (rowCount - 1) * SettingsStyle.Spacing.controls)
            Spacer(minLength: SettingsStyle.Spacing.sections)
            stickCards
        }
        .frame(maxHeight: .infinity, alignment: .top)
        .onDisappear(perform: clearHover)
        .onChange(of: editing) { _, _ in clearHover() }
        .onChange(of: focusedTrigger) { _, focus in if focus != nil { clearHover() } }
        .onChange(of: focusedArtwork) { _, focus in if focus != nil { clearHover() } }
        .onChange(of: model.controllerProfile.id) { _, _ in
            clearHover()
            focusedTrigger = nil
            focusedArtwork = nil
        }
    }

    private func clearHover() {
        hoveredCard = nil
        hoveredArtwork = nil
    }

    private struct Connector: Identifiable {
        let id: ControllerInput
        let path: Path
    }

    // SwiftUI strokes avoid the Canvas renderer on Intel virtual machines.
    private func connectors(columns: [[ControllerInput]], anchors: [ControllerInput: Anchor<CGRect>],
                            in geometry: GeometryProxy, columnWidth: CGFloat, centerWidth: CGFloat,
                            faceWidth: CGFloat, rowHeight: CGFloat, rowSpacing: CGFloat) -> [Connector] {
        let highlighted = emphasized
        return columns.enumerated().flatMap { column, inputs in
            let fromLeft = column == 0
            let direction: CGFloat = fromLeft ? 1 : -1
            let startX = fromLeft ? columnWidth + 3 : columnWidth + centerWidth - 3
            let faceEdge = geometry.size.width / 2 - direction * faceWidth / 2
            let stride = rowHeight + rowSpacing
            let firstCenterY = rowHeight / 2
            return inputs.enumerated().compactMap { row, input -> Connector? in
                guard let anchor = anchors[input] else { return nil }
                let target = geometry[anchor]
                let offsets = connectorOffsets(for: input)
                let scale = faceWidth / JoyConArtwork.faceWidth
                let start = CGPoint(x: startX, y: firstCenterY + CGFloat(row) * stride)
                let end = CGPoint(x: (fromLeft ? target.minX : target.maxX) + direction * offsets.inset * scale,
                                  y: target.midY + offsets.tipY * scale)
                let edge = fromLeft ? min(faceEdge, end.x) : max(faceEdge, end.x)
                let entry = CGPoint(x: edge, y: target.midY + offsets.entryY * scale)
                let lane = edge - direction * 12
                var path = Path()
                path.move(to: start)
                path.addCurve(to: entry, control1: CGPoint(x: lane, y: start.y),
                              control2: CGPoint(x: lane, y: entry.y))
                if highlighted.contains(input) {
                    if entry.y == end.y {
                        path.addLine(to: end)
                    } else {
                        path.addCurve(to: end, control1: CGPoint(x: end.x - direction * 14, y: entry.y),
                                      control2: CGPoint(x: end.x - direction * 7, y: end.y))
                    }
                    path.move(to: CGPoint(x: end.x - direction * 4, y: end.y - 2.5))
                    path.addLine(to: end)
                    path.addLine(to: CGPoint(x: end.x - direction * 4, y: end.y + 2.5))
                }
                return Connector(id: input, path: path)
            }
        }
    }

    private func connectorOffsets(for input: ControllerInput) -> (inset: CGFloat, tipY: CGFloat, entryY: CGFloat) {
        let isSecondGeneration = model.controllerProfile.generation == .second
        switch input {
        case .minus, .plus: return (4, 0, 0)
        case .y: return (5, 7, 36) // Pass below SR.
        case .leftStick, .rightStick: return (7, 15, 15) // Pass below the horizontal stick direction.
        case .capture: return (3, 3, isSecondGeneration ? 12 : 3) // Pass below the lower rail button.
        default: return (3, 0, 0)
        }
    }

    private func cardColumn(_ inputs: [ControllerInput], height: CGFloat, spacing: CGFloat) -> some View {
        VStack(spacing: spacing) {
            ForEach(inputs) { mappingCard($0, height: height) }
        }
    }

    private func mappingCard(_ input: ControllerInput, height: CGFloat) -> some View {
        let active = emphasized.contains(input)
        let pressed = model.pressed.contains(input)
        let shape = RoundedRectangle(cornerRadius: SettingsStyle.controlRadius)
        return Group {
            if model.voiceInput == input {
                voiceCard(input)
            } else {
                VStack(alignment: .leading, spacing: 2) {
                    cardTitle(input)
                        .padding(.horizontal, 4)
                        .fixedSize(horizontal: false, vertical: true)
                    HStack(spacing: 0) {
                        ForEach(Gesture.allCases) { trigger in
                            triggerButton(input, trigger: trigger)
                            if trigger != Gesture.allCases.last {
                                SettingsStyle.workspaceDivider.frame(width: 1)
                                    .padding(.vertical, 3).accessibilityHidden(true)
                            }
                        }
                    }
                }
                .padding(.horizontal, SettingsStyle.compactControlPadding)
                .padding(.vertical, height < 60 ? 3 : 5)
            }
        }
        .frame(maxWidth: .infinity)
        .frame(height: height)
        .background(active ? colorMode.palette.selectionBackground : SettingsStyle.panelBackground, in: shape)
        .overlay {
            shape.strokeBorder(active ? colorMode.palette.selectionTint : SettingsStyle.workspaceDivider,
                               lineWidth: pressed ? 2 : 1)
                .allowsHitTesting(false)
        }
        .contentShape(shape)
        .onHover { updateHover($0, input: input) }
    }

    private func cardTitle(_ input: ControllerInput) -> some View {
        HStack(spacing: 5) {
            if model.voiceInput == input {
                Image(systemName: "mic").font(.system(size: 11))
                    .foregroundStyle(.secondary).accessibilityHidden(true)
            }
            Text(input.label).font(SettingsStyle.Typography.body.weight(.semibold))
                .foregroundStyle(emphasized.contains(input) ? colorMode.palette.selectionTint : .primary)
            Spacer(minLength: 0)
            if model.globalButton(for: input) != nil || model.voiceInput == input {
                Text("全局").font(.system(size: 11, weight: .medium)).foregroundStyle(colorMode.palette.selectionTint)
            }
            if model.pressed.contains(input) {
                Circle().fill(colorMode.palette.selectionTint).frame(width: 5, height: 5)
                    .accessibilityLabel("已按下")
            }
        }
    }

    private func updateHover(_ hovering: Bool, input: ControllerInput) {
        guard editing == nil else { return }
        if hovering { hoveredCard = input }
        else if hoveredCard == input { hoveredCard = nil }
    }

    private var stickCards: some View {
        VStack(alignment: .leading, spacing: SettingsStyle.Spacing.inline) {
            HStack(spacing: SettingsStyle.Spacing.inline) {
                Label("摇杆方向", systemImage: "dpad").font(SettingsStyle.Typography.body.weight(.semibold))
                    .accessibilityAddTraits(.isHeader)
                if model.currentStickMode(for: side) == .pointer {
                    Text(onEdit == nil ? "鼠标模式 · 方向绑定暂停" : "鼠标模式已开启")
                        .font(SettingsStyle.Typography.caption).foregroundStyle(.secondary)
                }
                SettingsStyle.workspaceDivider.frame(height: 1).accessibilityHidden(true)
            }
            HStack(spacing: SettingsStyle.Spacing.inline) {
                ForEach(ControllerInput.stickDirections(for: side)) { input in
                    mappingCard(input, height: 72)
                }
            }
        }
    }

    private func voiceCard(_ input: ControllerInput) -> some View {
        let shortcut = model.voiceButton.shortcut
        let summary = "\(shortcut.mode.title) · \(shortcut.label)"
        let label = VStack(alignment: .leading, spacing: 4) {
            cardTitle(input)
            Text(summary).font(.system(size: 12, weight: .medium))
                .foregroundStyle(.primary).lineLimit(2)
        }
        .padding(.horizontal, SettingsStyle.controlPadding)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
        .contentShape(Rectangle())

        return Group {
            if let onEdit {
                Button { onEdit(input, .single) } label: { label }
                    .buttonStyle(.plain)
                    .focused($focusedTrigger, equals: .init(input: input, gesture: .single))
                    .help("编辑语音模式和快捷键")
            } else {
                label.help(summary).accessibilityElement(children: .ignore)
            }
        }
        .accessibilityLabel("\(input.label)，全局语音按键")
        .accessibilityValue(summary)
    }

    private func triggerButton(_ input: ControllerInput, trigger: Gesture) -> some View {
        let mapping = onEdit == nil
            ? model.activeMapping(for: input, gesture: trigger)
            : model.mappingForEditing(input, gesture: trigger)
        let configured = mapping.action != .disabled
        let title = model.mappingSummary(mapping)
        let scope = model.globalButton(for: input) == nil ? "" : "全局按键，"
        let focus = TriggerFocus(input: input, gesture: trigger)
        let label = VStack(alignment: .leading, spacing: 1) {
            Text(trigger.label)
                .font(.system(size: 11)).foregroundStyle(SettingsStyle.secondaryLabel)
                .fixedSize(horizontal: false, vertical: true)
            if configured {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundStyle(.primary)
                    .lineLimit(1)
                    .minimumScaleFactor(0.92)
            } else {
                Image(systemName: onEdit == nil ? "minus" : "plus")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                    .accessibilityHidden(true)
            }
        }
        .padding(.horizontal, 4)
        .frame(minWidth: 0, maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .contentShape(Rectangle())

        return Group {
            if let onEdit {
                Button { onEdit(input, trigger) } label: { label }
                    .buttonStyle(MappingTriggerButtonStyle(isFocused: focusedTrigger == focus))
                    .focused($focusedTrigger, equals: focus)
                    .focusEffectDisabled()
            } else {
                label.accessibilityElement(children: .ignore)
            }
        }
        .help("\(input.label) · \(trigger.label)：\(title)")
        .accessibilityLabel("\(scope)\(input.label)\(trigger.label)")
        .accessibilityValue(configured ? title : "未设置")
    }
}

private struct MappingTriggerButtonStyle: ButtonStyle {
    let isFocused: Bool

    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        TriggerButton(configuration: configuration, isFocused: isFocused)
    }

    private struct TriggerButton: View {
        @Environment(\.appColorMode) private var colorMode
        let configuration: ButtonStyleConfiguration
        let isFocused: Bool
        @State private var hovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: SettingsStyle.controlRadius)
            let color = SettingsStyle.interactionTint(pressed: configuration.isPressed, hovered: hovered)
            configuration.label.background {
                shape.fill(color)
                    .overlay { shape.strokeBorder(isFocused ? colorMode.palette.selectionTint : .clear, lineWidth: 2) }
                    .allowsHitTesting(false)
            }
            .onHover { hovered = $0 }
        }
    }
}

struct JoyConControlBounds: PreferenceKey {
    static let defaultValue: [ControllerInput: Anchor<CGRect>] = [:]

    static func reduce(value: inout [ControllerInput: Anchor<CGRect>], nextValue: () -> [ControllerInput: Anchor<CGRect>]) {
        value.merge(nextValue()) { _, latest in latest }
    }
}
