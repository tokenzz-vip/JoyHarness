import AppKit
import SwiftUI

enum AppThemeMode: String, CaseIterable, Identifiable {
    case system, light, dark
    var id: String { rawValue }
    var title: String { switch self { case .system: "跟随系统"; case .light: "浅色"; case .dark: "深色" } }
    var appearance: NSAppearance? {
        switch self {
        case .system: nil
        case .light: NSAppearance(named: .aqua)
        case .dark: NSAppearance(named: .darkAqua)
        }
    }
}

enum AppColorMode: String, CaseIterable, Identifiable {
    case joyConGray, joyConNeonBlue, teal, iris

    static let defaultMode: AppColorMode = .joyConGray

    var id: String { rawValue }

    // Resolve old preferences on read. Only an explicit new selection rewrites the stored ID.
    init?(identifier: String) {
        switch identifier {
        case "cobalt", "safari", "joyConNeonBlueRed":
            self = .joyConNeonBlue
        case "graphite", "joyConOLEDWhite", "caramel", "joyConNeonOrange":
            self = .joyConGray
        case "joyConNeonGreen":
            self = .teal
        case "electricPurple", "joyConNeonPurple", "joyConNeonPurpleOrange", "plum",
             "joyConNeonRed", "raspberry", "joyConNeonPink", "joyConNeonPinkGreen":
            self = .iris
        default:
            self.init(rawValue: identifier)
        }
    }

    var title: String {
        switch self {
        case .joyConNeonBlue: "钴蓝"
        case .joyConGray: "经典灰"
        case .teal: "湖蓝绿"
        case .iris: "鸢尾紫"
        }
    }

    var palette: AppColorPalette {
        switch self {
        case .joyConNeonBlue:
            .init(action: (0x225AC2, 0x8DBAFF), ink: (0x18479A, 0xBAD7FF),
                  fill: (0xDAE8FF, 0x253F64), graphic: (0x356BC9, 0x83AEF4))
        case .joyConGray:
            .init(action: (0x404040, 0xD4D4D4), ink: (0x303030, 0xF0F0F0),
                  fill: (0xDEDEDE, 0x454545), graphic: (0x666666, 0xB5B5B5))
        case .teal:
            .init(action: (0x006D7E, 0x65CBD9), ink: (0x005565, 0x99E3EC),
                  fill: (0xD1EDF0, 0x14434D), graphic: (0x0B8190, 0x61BACB))
        case .iris:
            .init(action: (0x7247AF, 0xC5A3F8), ink: (0x5D338E, 0xDBCAFC),
                  fill: (0xEEE2FA, 0x43335C), graphic: (0x8259B9, 0xB69BEB))
        }
    }
}

struct AppColorPalette {
    typealias AppearancePair = (light: UInt32, dark: UInt32)

    // Solid controls, text/focus, selection surfaces and graphics need distinct contrast.
    let action: AppearancePair
    let ink: AppearancePair
    let fill: AppearancePair
    let graphic: AppearancePair

    var actionTint: Color { Color(nsColor: .adaptive(light: action.light, dark: action.dark)) }
    var actionLabel: Color { Color(nsColor: .adaptive(light: 0xFFFFFF, dark: 0x202020)) }
    var graphicTint: Color { Color(nsColor: .adaptive(light: graphic.light, dark: graphic.dark)) }
    var selectionTint: Color { Color(nsColor: selectionInk) }
    var selectionBackground: Color { Color(nsColor: selectionFill) }
    var selectionInk: NSColor { .adaptive(light: ink.light, dark: ink.dark) }
    var selectionFill: NSColor { .adaptive(light: fill.light, dark: fill.dark) }
}

extension NSColor {
    static func adaptive(light: UInt32, dark: UInt32) -> NSColor {
        let lightColor = rgb(light)
        let darkColor = rgb(dark)
        return NSColor(name: nil) { appearance in
            appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua ? darkColor : lightColor
        }
    }

    private static func rgb(_ hex: UInt32) -> NSColor {
        NSColor(srgbRed: CGFloat((hex >> 16) & 0xff) / 255,
                green: CGFloat((hex >> 8) & 0xff) / 255,
                blue: CGFloat(hex & 0xff) / 255, alpha: 1)
    }
}

extension EnvironmentValues {
    @Entry var appColorMode: AppColorMode = .defaultMode
}

extension View {
    func appColorMode(_ mode: AppColorMode) -> some View {
        buttonStyle(SettingsActionButtonStyle())
            .environment(\.appColorMode, mode)
            .accentColor(mode.palette.selectionTint)
            .tint(mode.palette.selectionTint)
    }
}
