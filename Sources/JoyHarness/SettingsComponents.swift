import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Keeps an enabled switch visibly on even when its window is inactive.
struct SettingsSwitchStyle: ToggleStyle {
    func makeBody(configuration: ToggleStyleConfiguration) -> some View {
        SettingsSwitchBody(configuration: configuration)
    }
}

private struct SettingsSwitchBody: View {
    @Environment(\.appColorMode) private var colorMode
    let configuration: ToggleStyleConfiguration
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @FocusState private var focused: Bool

    var body: some View {
        Button {
            configuration.isOn.toggle()
        } label: {
            LabeledContent {
                // Let the native switch supply metrics for the current control size.
                // Opacity keeps it laid out; hidden() would use fallback metrics.
                Toggle("", isOn: .constant(configuration.isOn))
                    .labelsHidden()
                    .toggleStyle(.switch)
                    .controlSize(controlSize)
                    .disabled(true)
                    .opacity(0)
                    .accessibilityHidden(true)
                    .overlay {
                        Capsule()
                            .fill(configuration.isOn ? colorMode.palette.actionTint : SettingsStyle.switchOff)
                            .overlay(alignment: configuration.isOn ? .trailing : .leading) {
                                Circle()
                                    .fill(configuration.isOn ? colorMode.palette.actionLabel : .white)
                                    .shadow(color: .black.opacity(0.15), radius: 1, y: 1)
                                    .padding(2)
                            }
                            .overlay {
                                if focused {
                                    Capsule().inset(by: -2).strokeBorder(colorMode.palette.selectionTint, lineWidth: 2)
                                }
                            }
                            .opacity(isEnabled ? 1 : 0.5)
                            .animation(reduceMotion ? nil : .easeInOut(duration: 0.15), value: configuration.isOn)
                    }
            } label: {
                configuration.label
            }
            .fixedSize()
        }
        .buttonStyle(SettingsInlineButtonStyle())
        .focusable(isEnabled)
        .focused($focused)
        .focusEffectDisabled()
        .onKeyPress(.space) {
            guard isEnabled else { return .ignored }
            configuration.isOn.toggle()
            return .handled
        }
        .accessibilityRepresentation {
            Toggle(configuration).toggleStyle(.switch)
        }
    }
}

/// Feedback for controls whose label already supplies its shape, such as a keycap or icon.
struct SettingsInlineButtonStyle: ButtonStyle {
    var feedbackColor: Color = .primary

    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        InlineButton(configuration: configuration, feedbackColor: feedbackColor)
    }

    private struct InlineButton: View {
        let configuration: ButtonStyleConfiguration
        let feedbackColor: Color
        @State private var hovered = false
        @Environment(\.isEnabled) private var enabled

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: SettingsStyle.controlRadius)
            configuration.label
                .contentShape(shape)
                .overlay {
                    shape.fill(SettingsStyle.interactionTint(pressed: configuration.isPressed, hovered: hovered, color: feedbackColor))
                        .opacity(enabled ? 1 : 0)
                        .allowsHitTesting(false)
                }
                .onHover { hovered = $0 }
        }
    }
}

struct SettingsActionButtonStyle: ButtonStyle {
    var prominent = false

    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        Action(configuration: configuration, prominent: prominent)
    }

    private struct Action: View {
        @Environment(\.appColorMode) private var colorMode
        let configuration: ButtonStyleConfiguration
        let prominent: Bool
        @Environment(\.isEnabled) private var enabled
        @Environment(\.controlSize) private var size
        @Environment(\.colorScheme) private var scheme
        @State private var hovered = false

        private var height: CGFloat {
            switch size {
            case .mini: 22
            case .small: 24
            case .large, .extraLarge: 32
            default: 28
            }
        }

        var body: some View {
            let palette = colorMode.palette
            let shape = RoundedRectangle(cornerRadius: SettingsStyle.controlRadius)
            let compact = size == .small || size == .mini
            let ink = configuration.role == .destructive ? SettingsStyle.Status.error : Color.primary
            let stateTint = scheme == .dark ? Color.white : Color.black
            configuration.label
                .font(.system(size: compact ? 12 : 13, weight: prominent ? .semibold : .medium))
                .foregroundStyle(prominent ? palette.actionLabel : ink)
                .padding(.horizontal, compact ? 8 : 10)
                .frame(minWidth: height, minHeight: height)
                .background {
                    shape.fill(prominent ? palette.actionTint : SettingsStyle.controlFill)
                        .overlay {
                            if enabled {
                                shape.fill(SettingsStyle.interactionTint(pressed: configuration.isPressed,
                                                                        hovered: hovered, color: stateTint))
                            }
                        }
                        .overlay {
                            if !prominent { shape.strokeBorder(SettingsStyle.workspaceDivider) }
                        }
                }
                .contentShape(shape)
                .opacity(enabled ? 1 : 0.46)
                .onHover { hovered = $0 }
        }
    }
}

/// Surface shared by pop-up fields; their SwiftUI or AppKit control owns activation.
struct SettingsMenuField: ViewModifier {
    var isOpen = false
    @Environment(\.appColorMode) private var colorMode
    @Environment(\.isEnabled) private var enabled
    @State private var hovered = false

    func body(content: Content) -> some View {
        let shape = RoundedRectangle(cornerRadius: SettingsStyle.controlRadius)
        content
            .background {
                shape.fill(SettingsStyle.controlFill)
                    .overlay { shape.fill(SettingsStyle.interactionTint(pressed: false, hovered: enabled && hovered)) }
                    .overlay { shape.strokeBorder(isOpen ? colorMode.palette.selectionTint : SettingsStyle.controlBorder) }
            }
            .contentShape(shape)
            .opacity(enabled ? 1 : 0.46)
            .onHover { hovered = $0 }
    }
}

/// Popovers draw focus in the field. Native device menus use the rounded focus mask.
final class SettingsMenuButton: NSButton {
    var onFocusChange: ((Bool) -> Void)?

    override func becomeFirstResponder() -> Bool {
        guard super.becomeFirstResponder() else { return false }
        onFocusChange?(true)
        return true
    }

    override func resignFirstResponder() -> Bool {
        guard super.resignFirstResponder() else { return false }
        onFocusChange?(false)
        return true
    }

    override var focusRingMaskBounds: NSRect { bounds }

    override func drawFocusRingMask() {
        NSBezierPath(roundedRect: bounds, xRadius: SettingsStyle.controlRadius,
                     yRadius: SettingsStyle.controlRadius).fill()
    }
}

struct SettingsLinkStyle: ButtonStyle {
    var underlined = true
    @Environment(\.appColorMode) private var colorMode

    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            .underline(underlined)
            .foregroundStyle(colorMode.palette.selectionTint)
            .opacity(configuration.isPressed ? 0.7 : 1)
    }
}

struct SettingsSidebarRowStyle: ButtonStyle {
    let selected: Bool
    var focused = false

    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        Row(configuration: configuration, selected: selected, focused: focused)
    }

    private struct Row: View {
        @Environment(\.appColorMode) private var colorMode
        let configuration: ButtonStyleConfiguration
        let selected: Bool
        let focused: Bool
        @State private var hovered = false

        var body: some View {
            let shape = RoundedRectangle(cornerRadius: SettingsStyle.controlRadius)
            configuration.label
                .foregroundStyle(selected ? colorMode.palette.selectionTint : .primary)
                .background {
                    shape.fill(selected ? colorMode.palette.selectionBackground : .clear)
                        .overlay { shape.fill(SettingsStyle.interactionTint(pressed: configuration.isPressed, hovered: hovered)) }
                }
                .overlay {
                    if focused {
                        shape.strokeBorder(colorMode.palette.selectionTint, lineWidth: 2).allowsHitTesting(false)
                    }
                }
                .onHover { hovered = $0 }
        }
    }
}

struct SettingsWorkspace<Library: View, Detail: View>: View {
    @ViewBuilder let library: () -> Library
    @ViewBuilder let detail: () -> Detail

    var body: some View {
        HStack(spacing: 0) {
            library()
                .frame(width: SettingsStyle.libraryWidth)
                .frame(maxHeight: .infinity, alignment: .top)
                .background(SettingsStyle.libraryBackground)
            SettingsStyle.workspaceDivider.frame(width: 1)
            detail()
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

struct SettingsLibraryHeader<Actions: View>: View {
    let title: String
    var count: Int? = nil
    @ViewBuilder let actions: () -> Actions

    var body: some View {
        HStack(spacing: SettingsStyle.Spacing.inline) {
            Text(title).font(SettingsStyle.Typography.panelTitle)
                .accessibilityAddTraits(.isHeader)
            if let count {
                Text(count, format: .number).font(SettingsStyle.Typography.caption).monospacedDigit()
                    .foregroundStyle(.secondary)
            }
            Spacer(minLength: 0)
            actions()
        }
        .padding(.horizontal, SettingsStyle.Spacing.groups)
        .frame(height: 48)
    }
}

struct SettingsSearchField: View {
    @Environment(\.appColorMode) private var colorMode
    let prompt: String
    @Binding var query: String
    @FocusState private var focused: Bool

    var body: some View {
        HStack(spacing: SettingsStyle.Spacing.inline) {
            Image(systemName: "magnifyingglass")
                .foregroundStyle(.secondary)
                .accessibilityHidden(true)
            TextField(prompt, text: $query)
                .textFieldStyle(.plain)
                .focused($focused)
            if !query.isEmpty {
                Button {
                    query = ""
                    focused = true
                } label: {
                    Image(systemName: "xmark.circle.fill").frame(width: 20, height: 22)
                }
                .buttonStyle(SettingsInlineButtonStyle())
                .foregroundStyle(.secondary)
                .accessibilityLabel("清除搜索")
            }
        }
        .font(SettingsStyle.Typography.body)
        .padding(.horizontal, SettingsStyle.Spacing.inline)
        .frame(height: 30)
        .background(SettingsStyle.panelBackground, in: RoundedRectangle(cornerRadius: SettingsStyle.controlRadius))
        .overlay {
            RoundedRectangle(cornerRadius: SettingsStyle.controlRadius)
                .strokeBorder(focused ? colorMode.palette.selectionTint : SettingsStyle.controlBorder)
                .allowsHitTesting(false)
        }
    }
}

struct SettingsPanelHeading: View {
    let title: String
    var symbol: String?

    var body: some View {
        HStack(spacing: 9) {
            if let symbol {
                Image(systemName: symbol)
                    .font(.system(size: 14, weight: .regular))
                    .foregroundStyle(SettingsStyle.secondaryLabel)
                    .frame(width: 18)
                    .accessibilityHidden(true)
            }
            Text(title).font(SettingsStyle.Typography.panelTitle)
                .accessibilityAddTraits(.isHeader)
        }
    }
}

struct SettingsPanel<Content: View>: View {
    let title: String
    let symbol: String?
    let contentPadding: EdgeInsets
    let spacing: CGFloat
    @ViewBuilder var content: Content
    init(_ title: String = "", symbol: String? = nil,
         contentPadding: EdgeInsets = SettingsStyle.panelInsets,
         spacing: CGFloat = SettingsStyle.Spacing.groups,
         @ViewBuilder content: () -> Content) {
        self.title = title
        self.symbol = symbol
        self.contentPadding = contentPadding
        self.spacing = spacing
        self.content = content()
    }
    var body: some View {
        VStack(alignment: .leading, spacing: spacing) {
            if !title.isEmpty {
                SettingsPanelHeading(title: title, symbol: symbol)
            }
            content
        }
        .padding(contentPadding)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(SettingsStyle.panelBackground, in: .rect(cornerRadius: SettingsStyle.panelRadius))
        .overlay {
            RoundedRectangle(cornerRadius: SettingsStyle.panelRadius)
                .strokeBorder(SettingsStyle.workspaceDivider, lineWidth: 0.6)
                .allowsHitTesting(false)
        }
    }
}

struct SettingsStatus: View {
    @Environment(\.colorSchemeContrast) private var contrast
    let title: String
    let color: Color
    let fixedWidth: CGFloat?
    private let isSuccess: Bool

    init(title: String, color: Color = .secondary, fixedWidth: CGFloat? = nil) {
        self.title = title
        self.color = color
        self.fixedWidth = fixedWidth
        self.isSuccess = false
    }

    init(success title: String) {
        self.title = title
        self.color = SettingsStyle.Status.success
        self.fixedWidth = nil
        self.isSuccess = true
    }

    var body: some View {
        HStack(spacing: 4) {
            if isSuccess {
                Image(systemName: "checkmark.circle")
                    .accessibilityHidden(true)
            }
            Text(title)
        }
        .foregroundStyle(isSuccess && contrast == .increased ? SettingsStyle.Status.successText : color)
        .font(SettingsStyle.Typography.caption.weight(.medium))
        .lineLimit(1)
        .padding(.horizontal, 9).padding(.vertical, 5)
        .frame(width: fixedWidth)
        .fixedSize(horizontal: fixedWidth == nil, vertical: true)
        .background(isSuccess ? SettingsStyle.Status.successBackground : color.opacity(0.10), in: Capsule())
    }
}

struct SettingsPermissionRow: View {
    let title: String
    let detail: String
    let symbol: String
    let granted: Bool
    let action: () -> Void

    init(_ title: String, detail: String, symbol: String, granted: Bool, action: @escaping () -> Void) {
        self.title = title
        self.detail = detail
        self.symbol = symbol
        self.granted = granted
        self.action = action
    }

    var body: some View {
        SettingsPreference(symbol: symbol, title: title, detail: detail) {
            HStack(spacing: SettingsStyle.Spacing.controls) {
                if granted {
                    SettingsStatus(success: "已授权")
                } else {
                    SettingsStatus(title: "待授权", color: SettingsStyle.Status.warning)
                }
                Button(granted ? "系统设置" : "前往授权", action: action)
                    .frame(width: 84)
                    .accessibilityLabel(granted ? "打开\(title)设置" : "授权\(title)")
            }
        }
    }
}

struct SettingsPreference<Control: View>: View {
    let symbol: String
    let title: String
    let detail: String
    @ViewBuilder var control: Control
    var body: some View {
        HStack(spacing: SettingsStyle.Spacing.controls) {
            Image(systemName: symbol).font(.system(size: 15)).foregroundStyle(SettingsStyle.secondaryLabel)
                .frame(width: 22).accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 4) {
                Text(title).font(.system(size: 13, weight: .medium))
                if !detail.isEmpty {
                    Text(detail).font(SettingsStyle.Typography.caption).foregroundStyle(SettingsStyle.secondaryLabel)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer(minLength: 18)
            control
        }.padding(.vertical, 2)
    }
}

struct SettingsEmpty: View {
    @Environment(\.appColorMode) private var colorMode
    let symbol: String
    let title: String
    let detail: String
    var body: some View {
        VStack(spacing: SettingsStyle.Spacing.inline) {
            Image(systemName: symbol)
                .font(.system(size: 23, weight: .light)).foregroundStyle(colorMode.palette.selectionTint)
                .frame(width: 54, height: 54)
                .accessibilityHidden(true)
                .padding(.bottom, 5)
            Text(title).font(.headline)
            Text(detail).font(.callout).foregroundStyle(.secondary).multilineTextAlignment(.center).frame(maxWidth: 360)
        }
        .frame(maxWidth: .infinity).padding(.vertical, 35)
    }
}

func batterySymbol(for percent: Int) -> String {
    switch percent {
    case 88...: "battery.100percent"
    case 63...: "battery.75percent"
    case 38...: "battery.50percent"
    case 13...: "battery.25percent"
    default: "battery.0percent"
    }
}

enum AppInfo {
    static var version: String {
        let version = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? "开发版本"
        guard let suffix = Bundle.main.object(forInfoDictionaryKey: "JoyHarnessPrerelease") as? String else { return version }
        return "\(version)-\(suffix)"
    }
    static var build: String { Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String ?? "dev" }
    static let repository = URL(string: "https://github.com/tokenzz-vip/JoyHarness")!
    static let website = URL(string: "https://joyharness.tokenzz.vip")!
}

