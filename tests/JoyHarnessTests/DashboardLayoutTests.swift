import AppKit
import SwiftUI
import XCTest
@testable import JoyHarness

@MainActor
final class DashboardLayoutTests: XCTestCase {
    private func menuButtons(in view: NSView) -> [SettingsMenuButton] {
        if let button = view as? SettingsMenuButton { return [button] }
        return view.subviews.flatMap { menuButtons(in: $0) }
    }

    func testOpenSelectionPopoverTracksAppearanceChanges() throws {
        struct Probe: NSViewRepresentable {
            let view: NSView
            func makeNSView(context: Context) -> NSView { view }
            func updateNSView(_ nsView: NSView, context: Context) {}
        }
        let app = NSApplication.shared
        let previousAppearance = app.appearance
        defer { app.appearance = previousAppearance }
        app.appearance = NSAppearance(named: .aqua)
        let probe = NSView()
        let picker = SettingsSelectionPopover(title: "选项", accessibilityLabel: "选项", identifier: "appearance-picker") { _, _ in
            Probe(view: probe).frame(height: 28)
        }
        let host = NSHostingView(rootView: picker)
        let window = NSWindow(contentRect: NSRect(x: 160, y: 180, width: 220, height: 80),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        let button = try XCTUnwrap(menuButtons(in: host).first)
        button.performClick(nil)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
        let popoverWindow = try XCTUnwrap(probe.window)
        defer { button.performClick(nil) }
        for name in [NSAppearance.Name.aqua, .darkAqua, .aqua] {
            app.appearance = NSAppearance(named: name)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
            XCTAssertTrue(popoverWindow.isVisible)
            XCTAssertEqual(probe.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]), name)
        }
    }

    func testMappingResetAvailabilityWhileSetupAndSheetsOpen() throws {
        let suite = "JoyHarness.ResetAvailability." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = DashboardModel(defaults: defaults, preview: true, transports: [])
        XCTAssertTrue(MappingResetDialog.canPresent(for: model, in: nil))
        model.presentSetup()
        XCTAssertFalse(MappingResetDialog.canPresent(for: model, in: nil))
        model.pauseSetup()
        let window = ApplicationDelegate.dashboardWindow(rootView: Text("设置"))
        defer { window.close() }
        let sheet = NSWindow()
        window.orderFront(nil)
        window.beginSheet(sheet)
        XCTAssertFalse(MappingResetDialog.canPresent(for: model, in: window))
        window.endSheet(sheet)
        RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.35))
        XCTAssertTrue(MappingResetDialog.canPresent(for: model, in: window))
    }

    func testMenuButtonsFollowSwiftUIEnabledStateAndExposeTheFieldForFocus() throws {
        let suite = "JoyHarness.MenuButtons." + UUID().uuidString
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = DashboardModel(defaults: defaults, preview: true, transports: [])

        func fields(disabled: Bool) -> some View {
            VStack {
                ControllerDeviceMenu(model: model) { Text("手柄") }
                SettingsSingleSelectionPicker(selection: .constant("a"),
                    options: [SettingsSelectionOption(value: "a", title: "A")],
                    accessibilityLabel: "选项", identifier: "test-picker")
            }
            .disabled(disabled)
            .appColorMode(.joyConGray)
        }
        let view = NSHostingView(rootView: fields(disabled: false))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 240, height: 120),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = view
        window.orderFront(nil)
        defer { window.close() }
        for disabled in [false, true, false] {
            view.rootView = fields(disabled: disabled)
            view.layoutSubtreeIfNeeded()
            let buttons = menuButtons(in: view)
            XCTAssertEqual(buttons.count, 2)
            for button in buttons {
                XCTAssertEqual(button.isEnabled, !disabled)
                if button.identifier?.rawValue == "test-picker" {
                    XCTAssertEqual(button.focusRingType, .none)
                } else {
                    XCTAssertEqual(button.focusRingType, .exterior)
                    XCTAssertFalse(button.focusRingMaskBounds.isEmpty)
                }
                if !disabled {
                    XCTAssertTrue(window.makeFirstResponder(button))
                    XCTAssertTrue(window.firstResponder === button)
                }
            }
        }
    }

    func testSelectionPopoverOnlyRestoresExistingKeyboardFocus() throws {
        let picker = SettingsSingleSelectionPicker(selection: .constant(AppColorMode.iris),
            options: [.init(value: .iris, title: "鸢尾紫", swatch: AppColorMode.iris.palette.actionTint)],
            accessibilityLabel: "颜色模式", identifier: "settings-color-mode")
            .frame(width: 240).padding(16).appColorMode(.iris)
        let host = NSHostingView(rootView: picker)
        let window = NSWindow(contentRect: NSRect(x: 160, y: 180, width: 272, height: 60),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        window.contentView = host
        window.makeKeyAndOrderFront(nil)
        defer { window.close() }
        host.layoutSubtreeIfNeeded()
        let button = try XCTUnwrap(menuButtons(in: host).first)
        func fieldAfterDismissal(focused: Bool) throws -> Data {
            XCTAssertTrue(window.makeFirstResponder(focused ? button : nil))
            button.performClick(nil)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
            button.performClick(nil)
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
            XCTAssertEqual(window.firstResponder === button, focused)
            let bitmap = try XCTUnwrap(host.bitmapImageRepForCachingDisplay(in: host.bounds))
            host.cacheDisplay(in: host.bounds, to: bitmap)
            return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        }
        let idle = try fieldAfterDismissal(focused: false)
        XCTAssertNotEqual(try fieldAfterDismissal(focused: true), idle, "Keyboard focus must be visible inside the field")
        XCTAssertEqual(try fieldAfterDismissal(focused: false), idle, "Focus styling must clear when leaving the field")
    }

    func testDashboardImmediatelyResumesInheritingAppearance() throws {
        let suite = "JoyHarness.DashboardAppearance.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        let app = NSApplication.shared
        let previousAppearance = app.appearance
        defer {
            app.appearance = previousAppearance
            defaults.removePersistentDomain(forName: suite)
        }
        app.appearance = nil
        let systemAppearance = app.effectiveAppearance.bestMatch(from: [.aqua, .darkAqua])
        defaults.set(AppThemeMode.dark.rawValue, forKey: "JoyHarness.theme")
        let model = DashboardModel(defaults: defaults, preview: true)
        model.page = .settings
        let window = ApplicationDelegate.dashboardWindow(rootView: HarnessRootView(model: model, setup: model.setup))
        defer { window.close() }
        let themeSubscription = ApplicationDelegate.bindTheme(to: model)
        defer { themeSubscription.cancel() }
        window.orderFront(nil)

        func expectAppearance(_ name: NSAppearance.Name?, line: UInt = #line) {
            let appearances = [window.effectiveAppearance, window.contentView?.effectiveAppearance]
            for appearance in appearances {
                XCTAssertEqual(appearance?.bestMatch(from: [.aqua, .darkAqua]), name, line: line)
            }
        }

        expectAppearance(.darkAqua)
        XCTAssertEqual(app.appearance?.name, .darkAqua)
        model.themeMode = .system
        XCTAssertNil(app.appearance)
        expectAppearance(systemAppearance)
        model.themeMode = .light
        expectAppearance(.aqua)
        XCTAssertEqual(app.appearance?.name, .aqua)
        model.themeMode = .system
        XCTAssertNil(app.appearance)
        expectAppearance(systemAppearance)
    }

    func testProfileEditButtonStaysAlignedWhenScrollingBecomesNecessary() throws {
        let suite = "JoyHarness.ProfileLayout.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = DashboardModel(defaults: defaults, preview: true)
        let short = KeyProfile(name: "Short", mapping: RemoteMapping())
        var long = KeyProfile(name: "Long", mapping: RemoteMapping())
        for input in ControllerInput.allCases {
            for gesture in Gesture.allCases { long.mapping[input, gesture] = .init(action: .copy) }
        }
        model.configuration.profiles.append(contentsOf: [short, long])
        model.selectProfile(short.id)
        model.page = .profiles
        // AppKit can shrink the window on small CI displays. Fix the dashboard's layout
        // size so only the long profile needs a scroller.
        let size = CGSize(width: 1120, height: 820)
        let window = ApplicationDelegate.dashboardWindow(
            rootView: DashboardView(model: model).frame(width: size.width, height: size.height),
            size: size
        )
        defer { window.close() }
        let view = try XCTUnwrap(window.contentView)
        window.orderFront(nil)
        func settle() {
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.1))
            view.layoutSubtreeIfNeeded()
        }
        settle()
        func scrollViews(in view: NSView) -> [NSScrollView] {
            (view as? NSScrollView).map { [$0] } ?? view.subviews.flatMap { scrollViews(in: $0) }
        }
        let detail = try XCTUnwrap(scrollViews(in: view).filter(\.hasVerticalScroller).max {
            $0.convert($0.bounds, to: view).minX < $1.convert($1.bounds, to: view).minX
        })
        // Compare the rendered edit button in window coordinates. The clip view and
        // SwiftUI content can have different widths when a legacy scroller appears.
        func editButtonRegion() throws -> Data {
            let pane = detail.convert(detail.bounds, to: view)
            let height: CGFloat = 84
            let top = view.isFlipped ? pane.minY : pane.maxY - height
            let region = CGRect(x: pane.maxX - 164, y: top, width: 132, height: height)
            let bitmap = try XCTUnwrap(view.bitmapImageRepForCachingDisplay(in: region))
            view.cacheDisplay(in: region, to: bitmap)
            return try XCTUnwrap(bitmap.representation(using: .png, properties: [:]))
        }
        // Legacy scroll bars take up layout space, including on Macs using a mouse.
        for style in [NSScroller.Style.legacy, .overlay] {
            detail.scrollerStyle = style
            settle()
            let document = try XCTUnwrap(detail.documentView)
            let button = try editButtonRegion()
            XCTAssertLessThanOrEqual(document.bounds.height, detail.contentSize.height)
            model.selectProfile(long.id)
            settle()
            XCTAssertGreaterThan(document.bounds.height, detail.contentSize.height)
            XCTAssertEqual(try editButtonRegion(), button)
            detail.contentView.scroll(to: CGPoint(x: 0, y: document.bounds.height - detail.contentSize.height))
            detail.reflectScrolledClipView(detail.contentView)
            XCTAssertGreaterThan(detail.contentView.bounds.minY, 0)
            model.selectProfile(short.id)
            settle()
            XCTAssertEqual(try editButtonRegion(), button)
        }
    }

    func testDashboardKeepsMinimumContentSizeAcrossPages() throws {
        let suite = "JoyHarness.DashboardLayout.\(UUID())"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suite))
        defer { defaults.removePersistentDomain(forName: suite) }
        let model = DashboardModel(defaults: defaults, preview: true)
        let size = SettingsStyle.minimumWindowSize
        let window = ApplicationDelegate.dashboardWindow(rootView: DashboardView(model: model), size: size)
        defer { window.close() }
        let view = try XCTUnwrap(window.contentView)
        window.orderFront(nil)

        let undersized = window.frame.insetBy(dx: 50, dy: 50)
        window.setFrame(undersized, display: true)
        XCTAssertEqual(view.bounds.size, size)

        for page in DashboardPage.allCases {
            model.page = page
            RunLoop.main.run(until: Date(timeIntervalSinceNow: 0.05))
            view.layoutSubtreeIfNeeded()
            XCTAssertEqual(view.bounds.size, size, "\(page) must fit the minimum content size")
        }
    }
}
