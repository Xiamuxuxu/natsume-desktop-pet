import AppKit

func notice(_ title: String, _ detail: String) {
    let alert = NSAlert()
    alert.messageText = title
    alert.informativeText = detail
    alert.addButton(withTitle: "好")
    alert.runModal()
}

func launchUninstaller() {
    let removal = PetRemoval(beside: Bundle.main.bundleURL.deletingLastPathComponent())
    guard FileManager.default.fileExists(atPath: removal.appURL.path) else {
        notice("没有找到夏目桌宠", "如果已经卸载，可以关闭此窗口。如果桌宠被移走了，请把卸载工具与桌宠放在同一文件夹再试。")
        return
    }
    do {
        try removal.validate()
        guard removal.confirm() else { return }
        try removal.moveToTrash()
        notice("夏目桌宠已移到废纸篓", "想再见到夏目，可以在废纸篓里选中应用，右键选择「放回原处」。")
    } catch {
        notice("未能卸载夏目桌宠", error.localizedDescription)
    }
}

let app = NSApplication.shared
app.setActivationPolicy(.regular)
app.activate(ignoringOtherApps: true)
launchUninstaller()
