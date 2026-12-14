import AppKit

@MainActor
enum MappingResetDialog {
    static func canPresent(for model: DashboardModel, in window: NSWindow?) -> Bool {
        !model.setup.isPresented && window?.attachedSheet == nil && NSApp.modalWindow == nil
    }

    static func present(for model: DashboardModel, in window: NSWindow?) {
        guard canPresent(for: model, in: window) else { return }
        let profile = model.selectedProfile
        let selection = model.controllerSelection
        let harnesses = model.configuration.harnesses.filter { $0.profileID == profile.id }.map(\.name)
        let alert = NSAlert()
        alert.alertStyle = .warning
        alert.messageText = "恢复「\(profile.name)」的默认映射？"
        alert.informativeText = "将覆盖此方案在所有 Joy-Con 型号上的按键和摇杆方向映射。全局按键和语音快捷键仍按机型保存。"
        if !harnesses.isEmpty {
            alert.informativeText += "\n此方案已绑定 \(harnesses.joined(separator: "、"))。"
        }
        alert.addButton(withTitle: "取消").bezelColor = NSColor(model.colorMode.palette.actionTint)
        alert.addButton(withTitle: "恢复当前方案").hasDestructiveAction = true

        let confirm: (NSApplication.ModalResponse) -> Void = { response in
            guard response == .alertSecondButtonReturn else { return }
            model.restoreDefaultMapping(for: profile, selection: selection)
        }
        if let window, window.isVisible {
            alert.beginSheetModal(for: window, completionHandler: confirm)
        } else {
            confirm(alert.runModal())
        }
    }
}
