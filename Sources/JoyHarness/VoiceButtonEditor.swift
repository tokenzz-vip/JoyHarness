import SwiftUI

@MainActor
struct VoiceButtonEditor: View {
    @Environment(\.appColorMode) private var colorMode
    @ObservedObject var model: DashboardModel
    let input: ControllerInput
    @Environment(\.dismiss) private var dismiss
    @State private var controllerID: String
    @State private var draft: VoiceButton

    init(model: DashboardModel, input: ControllerInput) {
        self.model = model
        self.input = input
        _controllerID = State(initialValue: model.controllerProfile.id)
        _draft = State(initialValue: model.voiceButton)
    }

    private var scopeMatches: Bool {
        controllerID == model.controllerProfile.id && model.voiceInput == input
    }

    var body: some View {
        let outline = RoundedRectangle(cornerRadius: 20, style: .continuous)
        VStack(spacing: 0) {
            HStack(spacing: SettingsStyle.Spacing.controls) {
                Image(systemName: input.symbol)
                    .font(.system(size: 22)).foregroundStyle(colorMode.palette.selectionTint)
                    .frame(width: 44, height: 44)
                    .background(colorMode.palette.selectionBackground, in: RoundedRectangle(cornerRadius: SettingsStyle.controlRadius))
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 5) {
                    Text("\(input.label) · 语音模式").font(SettingsStyle.Typography.dialogTitle)
                    Text("此语音按键适用于当前手柄型号的所有方案。")
                        .font(SettingsStyle.Typography.body).foregroundStyle(.secondary)
                }
                Spacer(minLength: 0)
            }
            .padding(.horizontal, SettingsStyle.pagePadding)
            .padding(.vertical, SettingsStyle.Spacing.groups)
            Divider()
            ScrollView {
                VStack(alignment: .leading, spacing: SettingsStyle.Spacing.groups) {
                    Text("两种模式分别绑定快捷键，请与语音工具的设置保持一致。")
                        .font(.callout).foregroundStyle(.secondary)

                    VoiceButtonModeOptions(button: $draft)
                }
                .padding(SettingsStyle.pagePadding)
                .frame(maxWidth: .infinity, alignment: .leading)
            }
            Divider()
            HStack {
                if !scopeMatches {
                    Text("手柄或语音按键已更换，请重新打开编辑。")
                        .font(SettingsStyle.Typography.caption).foregroundStyle(.secondary)
                }
                Spacer()
                Button("取消", role: .cancel) { dismiss() }.keyboardShortcut(.cancelAction)
                    .accessibilityIdentifier("mapping-editor-cancel")
                Button("保存") {
                    if model.saveVoiceButton(draft, controllerID: controllerID) { dismiss() }
                }
                .buttonStyle(SettingsActionButtonStyle(prominent: true)).keyboardShortcut(.defaultAction)
                .accessibilityIdentifier("mapping-editor-save")
                .disabled(!scopeMatches)
            }
            .padding(.horizontal, SettingsStyle.pagePadding).padding(.vertical, SettingsStyle.Spacing.controls)
        }
        .buttonStyle(SettingsActionButtonStyle())
        .frame(width: 560, height: 560)
        .background(SettingsStyle.pageBackground)
        .clipShape(outline)
        .overlay { outline.strokeBorder(Color.primary.opacity(0.14)).allowsHitTesting(false) }
        .onAppear { model.beginEditing() }
        .onDisappear { model.endEditing() }
    }
}

struct VoiceButtonModeOptions: View {
    @Environment(\.appColorMode) private var colorMode
    @Binding var button: VoiceButton
    var sideBySide = false

    var body: some View {
        let layout = sideBySide
            ? AnyLayout(HStackLayout(alignment: .top, spacing: SettingsStyle.Spacing.controls))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: SettingsStyle.Spacing.groups))
        layout {
            modeCard(.hold, detail: "按住说话，松手结束。", keys: Binding(
                get: { [button.holdKey] },
                set: { if let key = $0.first { button.holdKey = key } }
            ))
            modeCard(.tap, detail: "按一次开始，再按语音键或其他手柄按键结束。", keys: $button.tapKeys)
        }
    }

    private func modeCard(_ mode: VoiceTriggerMode, detail: String, keys: Binding<Set<VoiceShortcutKey>>) -> some View {
        let selected = button.mode == mode
        return VStack(alignment: .leading, spacing: SettingsStyle.Spacing.inline) {
            Button { if !selected { button.mode = mode } } label: {
                Label(mode.title, systemImage: selected ? "largecircle.fill.circle" : "circle")
                    .font(.system(size: 14, weight: .semibold))
                    .foregroundStyle(selected ? colorMode.palette.selectionTint : Color.primary)
                    .frame(maxWidth: .infinity, minHeight: 24, alignment: .leading)
            }
            .buttonStyle(SettingsInlineButtonStyle())
            .accessibilityAddTraits(selected ? .isSelected : [])
            Text(detail).font(.caption).foregroundStyle(.secondary)
            VoiceShortcutPicker(mode: mode, keys: keys)
            Text(mode == .hold ? "选择一个按键。" : "选择一个按键，或两个不同按键的组合。")
                .font(.caption).foregroundStyle(.secondary)
        }
        .padding(SettingsStyle.controlPadding)
        .background(SettingsStyle.panelBackground, in: RoundedRectangle(cornerRadius: SettingsStyle.controlRadius))
        .overlay {
            RoundedRectangle(cornerRadius: SettingsStyle.controlRadius)
                .strokeBorder(selected ? colorMode.palette.graphicTint : SettingsStyle.workspaceDivider)
                .allowsHitTesting(false)
        }
    }
}
