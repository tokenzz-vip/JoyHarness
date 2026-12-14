import AppKit
import SwiftUI

/// Shared anchored dropdown for single and multiple selection lists.
@MainActor
struct SettingsSelectionPopover<Label: View, Content: View>: View {
    @Environment(\.appColorMode) private var colorMode
    let title: String
    let accessibilityLabel: String
    let identifier: String
    var accessibilityValue: String? = nil
    var accessibilityHelp = "打开选择列表"
    @ViewBuilder var label: () -> Label
    @ViewBuilder var content: (CGFloat, @escaping () -> Void) -> Content
    @State private var isPresented = false
    @State private var isFocused = false

    var body: some View {
        HStack(spacing: SettingsStyle.Spacing.inline) {
            label()
                .lineLimit(1)
                .truncationMode(.tail)
                .frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.down")
                .font(.system(size: 10, weight: .semibold))
                .foregroundStyle(.secondary)
                .fixedSize()
        }
        .font(SettingsStyle.Typography.body)
        .padding(.horizontal, SettingsStyle.Spacing.inline)
        .frame(height: 28)
        .accessibilityHidden(true)
        .overlay {
            SettingsSelectionPopoverAnchor(isPresented: $isPresented, isFocused: $isFocused,
                    accessibilityLabel: accessibilityLabel, accessibilityValue: accessibilityValue ?? title,
                    accessibilityHelp: accessibilityHelp, identifier: identifier, colorMode: colorMode, content: content)
        }
        .modifier(SettingsMenuField(isOpen: isPresented || isFocused))
    }
}

extension SettingsSelectionPopover where Label == Text {
    init(title: String, accessibilityLabel: String, identifier: String,
         accessibilityValue: String? = nil, accessibilityHelp: String = "打开选择列表",
         @ViewBuilder content: @escaping (CGFloat, @escaping () -> Void) -> Content) {
        self.title = title
        self.accessibilityLabel = accessibilityLabel
        self.identifier = identifier
        self.accessibilityValue = accessibilityValue
        self.accessibilityHelp = accessibilityHelp
        self.label = { Text(title) }
        self.content = content
    }
}

@MainActor
private struct SettingsSelectionPopoverAnchor<Content: View>: NSViewRepresentable {
    @Binding var isPresented: Bool
    @Binding var isFocused: Bool
    let accessibilityLabel: String
    let accessibilityValue: String
    let accessibilityHelp: String
    let identifier: String
    let colorMode: AppColorMode
    let content: (CGFloat, @escaping () -> Void) -> Content

    func makeCoordinator() -> Coordinator { Coordinator(configuration: self) }

    func makeNSView(context: Context) -> NSButton {
        let button = SettingsMenuButton(title: "", target: context.coordinator, action: #selector(Coordinator.toggle(_:)))
        button.isBordered = false
        button.isTransparent = true
        button.focusRingType = .none
        button.onFocusChange = { [weak coordinator = context.coordinator] focused in
            // Disabling the button during a SwiftUI update can resign first responder.
            DispatchQueue.main.async { coordinator?.configuration.isFocused = focused }
        }
        button.identifier = NSUserInterfaceItemIdentifier(identifier)
        button.setAccessibilityRole(.popUpButton)
        button.setAccessibilityHelp(accessibilityHelp)
        return button
    }

    func updateNSView(_ button: NSButton, context: Context) {
        context.coordinator.configuration = self
        button.isEnabled = context.environment.isEnabled
        button.setAccessibilityLabel(accessibilityLabel)
        button.setAccessibilityValue(accessibilityValue)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView: NSButton, context: Context) -> CGSize? {
        CGSize(width: proposal.width ?? 0, height: proposal.height ?? 28)
    }

    static func dismantleNSView(_ view: NSButton, coordinator: Coordinator) {
        coordinator.popover.delegate = nil
        coordinator.popover.close()
    }

    @MainActor
    final class Coordinator: NSObject, NSPopoverDelegate {
        var configuration: SettingsSelectionPopoverAnchor<Content>
        let popover = NSPopover()
        private weak var focusedAnchor: NSButton?

        init(configuration: SettingsSelectionPopoverAnchor<Content>) {
            self.configuration = configuration
            super.init()
            popover.behavior = .transient
            popover.animates = false
            popover.delegate = self
        }

        @objc func toggle(_ sender: NSButton) {
            if popover.isShown { popover.performClose(nil); return }
            guard let window = sender.window, let screen = window.screen else { return }
            focusedAnchor = window.firstResponder === sender ? sender : nil
            let anchorRect = window.convertToScreen(sender.convert(sender.bounds, to: nil))
            let spaceBelow = anchorRect.minY - screen.visibleFrame.minY - 40
            let spaceAbove = screen.visibleFrame.maxY - anchorRect.maxY - 40
            let availableHeight = max(28, min(320, max(spaceBelow, spaceAbove)))
            let content = configuration.content(availableHeight, { [weak self] in self?.popover.performClose(nil) })
                .appColorMode(configuration.colorMode)
                .frame(width: sender.bounds.width)
                .background(Color(nsColor: .windowBackgroundColor))
            let controller = NSHostingController(rootView: content)
            popover.contentViewController = controller
            let height = controller.view.fittingSize.height
            popover.contentSize = NSSize(width: sender.bounds.width, height: height)
            let below: NSRectEdge = sender.isFlipped ? .maxY : .minY
            let above: NSRectEdge = sender.isFlipped ? .minY : .maxY
            configuration.isPresented = true
            popover.show(relativeTo: sender.bounds, of: sender,
                         preferredEdge: height > spaceBelow && spaceAbove > spaceBelow ? above : below)
        }

        func popoverDidClose(_ notification: Notification) {
            configuration.isPresented = false
            if let anchor = focusedAnchor, anchor.window?.isKeyWindow == true {
                anchor.window?.makeFirstResponder(anchor)
            }
        }
    }
}

@MainActor
struct SettingsSelectionRow: View {
    let title: String
    let selected: Bool
    var swatch: Color? = nil
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) {
                Image(systemName: "checkmark")
                    .font(.system(size: 11, weight: .semibold))
                    .opacity(selected ? 1 : 0)
                    .frame(width: 14)
                if let swatch { SettingsColorSwatch(color: swatch) }
                Text(title).lineLimit(1).truncationMode(.tail)
                Spacer(minLength: 0)
            }
            .font(.system(size: 13))
            .padding(.horizontal, SettingsStyle.Spacing.inline)
            .frame(height: 28)
            .contentShape(Rectangle())
        }
        .buttonStyle(SettingsSelectionRowStyle())
        .accessibilityLabel(title)
        .accessibilityValue(selected ? "已选" : "未选")
        .accessibilityAddTraits(selected ? .isSelected : [])
        .help(title)
    }
}

private struct SettingsSelectionRowStyle: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        Row(configuration: configuration)
    }

    private struct Row: View {
        @Environment(\.appColorMode) private var colorMode
        let configuration: ButtonStyleConfiguration
        @State private var hovering = false
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .foregroundStyle(!isEnabled ? Color.secondary : hovering || configuration.isPressed ? colorMode.palette.selectionTint : Color.primary)
                .background(isEnabled && (hovering || configuration.isPressed) ? colorMode.palette.selectionBackground : .clear,
                            in: RoundedRectangle(cornerRadius: 4))
                .onHover { hovering = $0 }
        }
    }
}
