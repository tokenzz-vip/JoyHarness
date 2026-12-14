import AppKit
import SwiftUI
import XCTest
@testable import JoyHarness

@MainActor
final class SettingsAppearanceTests: XCTestCase {
    func testClassicGrayStaysNeutralInBothAppearances() throws {
        let palette = AppColorMode.joyConGray.palette
        let colors = [
            palette.actionTint, palette.actionLabel, palette.selectionTint, palette.selectionBackground,
            palette.graphicTint, SettingsStyle.pageBackground, SettingsStyle.panelBackground,
            SettingsStyle.navigationBackground, SettingsStyle.libraryBackground, SettingsStyle.secondaryLabel,
            SettingsStyle.controlFill, SettingsStyle.controlBorder, SettingsStyle.workspaceDivider, SettingsStyle.switchOff
        ]
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            let appearance = try XCTUnwrap(NSAppearance(named: name))
            appearance.performAsCurrentDrawingAppearance {
                for color in colors {
                    guard let rgb = NSColor(color).usingColorSpace(.sRGB) else {
                        XCTFail("Cannot resolve \(color) in sRGB")
                        continue
                    }
                    XCTAssertEqual(rgb.saturationComponent, 0, accuracy: 0.001, "\(name), \(rgb)")
                }
            }
        }
    }

    func testPaletteContrastInBothAppearances() throws {
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            let appearance = try XCTUnwrap(NSAppearance(named: name))
            appearance.performAsCurrentDrawingAppearance {
                let panel = SettingsStyle.panelBackground
                let page = SettingsStyle.pageBackground
                let field = SettingsStyle.controlFill
                let surfaces = [panel, page, field, SettingsStyle.libraryBackground, SettingsStyle.navigationBackground]
                for background in surfaces {
                    checkContrast(SettingsStyle.secondaryLabel, on: background, minimum: 4.5, "Secondary text, \(name)")
                }
                for background in [page, panel, .white] {
                    checkContrast(SettingsStyle.switchOff, on: background, minimum: 3, "Off switch, \(name)")
                }
                checkContrast(SettingsStyle.Status.successText, on: SettingsStyle.Status.successBackground,
                              minimum: 4.5, "Success badge with increased contrast, \(name)")
                for status in [SettingsStyle.Status.successText, SettingsStyle.Status.warning, SettingsStyle.Status.error] {
                    for background in [panel, page, field] {
                        checkContrast(status, on: background, minimum: 4.5, "Status, \(name)")
                    }
                }
                for mode in AppColorMode.allCases {
                    let palette = mode.palette
                    let context = "\(mode.title), \(name)"
                    checkContrast(palette.actionLabel, on: palette.actionTint, minimum: 4.5, "Action, \(context)")
                    for background in surfaces + [palette.selectionBackground] {
                        checkContrast(palette.selectionTint, on: background, minimum: 4.5, "Selection, \(context)")
                        checkContrast(palette.actionTint, on: background, minimum: 3, "Solid control, \(context)")
                    }
                    checkContrast(SettingsStyle.secondaryLabel, on: palette.selectionBackground, minimum: 4.5, "Detail, \(context)")
                    checkContrast(palette.graphicTint, on: page, minimum: 3, "Progress, \(context)")
                    checkContrast(palette.graphicTint, on: panel, minimum: 3, "Chart, \(context)")
                }
            }
        }
    }

    func testSelectedRowsAndButtonsRemainReadableDuringInteraction() throws {
        for name in [NSAppearance.Name.aqua, .darkAqua] {
            let appearance = try XCTUnwrap(NSAppearance(named: name))
            appearance.performAsCurrentDrawingAppearance {
                let foreground: Color = name == .aqua ? .black : .white
                for pressed in [false, true] {
                    let tint = SettingsStyle.interactionTint(pressed: pressed, hovered: true, color: foreground)
                    let state = "\(name), \(pressed ? "pressed" : "hovered")"
                    func tinted(_ background: Color) -> Color {
                        let alpha = NSColor(tint).alphaComponent
                        let base = NSColor(background).usingColorSpace(.sRGB)
                        let overlay = NSColor(foreground).usingColorSpace(.sRGB)
                        guard let base, let overlay else {
                            XCTFail("Cannot resolve interaction colors in sRGB")
                            return background
                        }
                        return Color(.sRGB, red: base.redComponent * (1 - alpha) + overlay.redComponent * alpha,
                                     green: base.greenComponent * (1 - alpha) + overlay.greenComponent * alpha,
                                     blue: base.blueComponent * (1 - alpha) + overlay.blueComponent * alpha)
                    }
                    checkContrast(SettingsStyle.Status.error, on: tinted(SettingsStyle.controlFill),
                                  minimum: 4.5, "Destructive action, \(state)")
                    for mode in AppColorMode.allCases {
                        let palette = mode.palette
                        let context = "\(mode.title), \(state)"
                        let selected = tinted(palette.selectionBackground)
                        checkContrast(palette.selectionTint, on: selected, minimum: 4.5, "Title, \(context)")
                        checkContrast(SettingsStyle.secondaryLabel, on: selected, minimum: 4.5, "Detail, \(context)")
                        checkContrast(palette.actionLabel, on: tinted(palette.actionTint), minimum: 4.5, "Button, \(context)")
                    }
                }
            }
        }
    }

    private func checkContrast(_ text: Color, on background: Color, minimum: CGFloat, _ context: String,
                               line: UInt = #line) {
        func luminance(_ color: Color) -> CGFloat {
            guard let rgb = NSColor(color).usingColorSpace(.sRGB) else {
                XCTFail("Cannot resolve \(context) in sRGB", line: line)
                return 0
            }
            func linear(_ c: CGFloat) -> CGFloat {
                c <= 0.04045 ? c / 12.92 : pow((c + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * linear(rgb.redComponent) + 0.7152 * linear(rgb.greenComponent) + 0.0722 * linear(rgb.blueComponent)
        }
        let a = luminance(text), b = luminance(background)
        XCTAssertGreaterThanOrEqual((max(a, b) + 0.05) / (min(a, b) + 0.05), minimum, context, line: line)
    }

    func testMappingStatusDistinguishesSwitchFromReadiness() throws {
        let suite = "JoyHarness.MappingStatus.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = DashboardModel(defaults: defaults, preview: true)
        let index = try XCTUnwrap(model.devices.firstIndex { $0.id == model.controllerSelection.deviceID })
        model.accessibility = false
        XCTAssertEqual(model.mappingStatus, .permissionRequired)
        model.accessibility = true
        XCTAssertEqual(model.mappingStatus, .permissionRequired)
        model.bluetoothGranted = true
        XCTAssertEqual(model.mappingStatus, .active)
        model.devices[index].ready = false
        XCTAssertEqual(model.mappingStatus, .disconnected)
        model.setEnabled(false)
        XCTAssertEqual(model.mappingStatus, .paused)
        model.devices[index].ready = true
        XCTAssertEqual(model.mappingStatus, .paused)
        model.setEnabled(true)
        XCTAssertEqual(model.mappingStatus, .active)
        model.selectControllerProfile(JoyConProfile.all[0])
        XCTAssertEqual(model.mappingStatus, .permissionRequired)
        model.inputMonitoring = true
        model.bluetoothGranted = false
        XCTAssertEqual(model.mappingStatus, .active)
    }
}
