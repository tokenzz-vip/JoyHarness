import SwiftUI

/// Shared semantic styles for settings pages and their custom editors.
/// Native control metrics, artwork calibration and scaled diagrams own their geometry;
/// these values describe repeated layout roles, not a mandatory grid for every number.
enum SettingsStyle {
    static let sidebarWidth: CGFloat = 108
    static let pageHeaderHeight: CGFloat = 76
    static let pagePadding: CGFloat = 20
    static let panelPadding: CGFloat = 16
    static let controlPadding: CGFloat = 12
    static let compactControlPadding: CGFloat = 8
    static let panelRadius: CGFloat = 10
    static let controlRadius: CGFloat = 6
    static let panelInsets = EdgeInsets(top: panelPadding, leading: panelPadding,
                                       bottom: panelPadding, trailing: panelPadding)

    /// Gaps between related elements, control groups, panels and page sections.
    enum Spacing {
        static let inline: CGFloat = 8
        static let controls: CGFloat = 12
        static let groups: CGFloat = 16
        static let sections: CGFloat = 24
    }

    enum Typography {
        static let pageTitle = Font.system(size: 20, weight: .semibold)
        static let panelTitle = Font.system(size: 15, weight: .semibold)
        static let dialogTitle = Font.system(size: 18, weight: .semibold)
        static let bodySize: CGFloat = 13
        static let body = Font.system(size: bodySize)
        static let listTitle = body.weight(.medium)
        static let caption = Font.system(size: 12)
    }

    // Surface tokens deliberately stay neutral. The selected color mode owns state and
    // action emphasis, while surfaces keep content hierarchy stable across themes.
    static let pageBackground = Color(nsColor: .adaptive(light: 0xFFFFFF, dark: 0x1F1F1F))
    static let panelBackground = Color(nsColor: .adaptive(light: 0xF9F9F9, dark: 0x2B2B2B))
    static let navigationBackground = Color(nsColor: .adaptive(light: 0xF4F4F4, dark: 0x242424))
    static let secondaryLabel = Color(nsColor: .adaptive(light: 0x555555, dark: 0xCCCCCC))

    enum Status {
        // Keep the bright teal for symbols. Small labels need stronger contrast on the mint fill.
        static let success = Color(nsColor: .adaptive(light: 0x1CAA93, dark: 0x40D3BA))
        static let successText = Color(nsColor: .adaptive(light: 0x007664, dark: 0x5BE4CD))
        static let successBackground = Color(nsColor: .adaptive(light: 0xD7F5EE, dark: 0x17443D))
        static let warning = Color(nsColor: .adaptive(light: 0x814907, dark: 0xF7C273))
        static let error = Color(nsColor: .adaptive(light: 0xAE2635, dark: 0xFF9B9D))
    }

    static let controlFill = Color(nsColor: .adaptive(light: 0xEFEFEF, dark: 0x343434))
    static let controlBorder = Color(nsColor: .adaptive(light: 0xD2D2D2, dark: 0x4D4D4D))
    static let libraryBackground = Color(nsColor: .adaptive(light: 0xF7F7F7, dark: 0x252525))
    static func interactionTint(pressed: Bool, hovered: Bool, color: Color = .primary) -> Color {
        color.opacity(pressed ? 0.07 : hovered ? 0.04 : 0)
    }

    static let workspaceDivider = Color(nsColor: .adaptive(light: 0xE3E3E3, dark: 0x414141))
    static let libraryWidth: CGFloat = 252
    static let subtle = Color.primary.opacity(0.045)
    static func shortcutPopoverBackground(in colorScheme: ColorScheme) -> Color {
        Color(white: colorScheme == .dark ? 0.11 : 0.99)
    }
    static let switchOff = Color(nsColor: .adaptive(light: 0x8B8B8B, dark: 0x777777))
    static func phrasePadKeyBackground(in colorScheme: ColorScheme) -> Color {
        Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.115)
    }
    /// The window and the narrow preview enforce the same minimum content size.
    static let minimumWindowSize = CGSize(width: 1040, height: 720)
}

