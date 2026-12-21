import AppKit

enum CloseTarget {
    case application(URL, String)
    case folder(URL)
    case folderNamed(String)
    case unavailable(String)

    static func resolve(_ name: String) -> CloseTarget {
        let (key, desktopOnly) = DesktopItems.splitName(name)
        if !desktopOnly {
            switch InstalledApps.match(name) {
            case .found(let url, let title): return .application(url, title)
            case .ambiguous: return .unavailable("有同名软件，请先给要关的那一个取个叫法。")
            case .missing: break
            }
            if let url = DesktopItems.boundItem(named: key), let folder = folderURL(url) { return .folder(folder) }
            let folder = key.hasSuffix("文件夹") && key.count > 3 ? String(key.dropLast(3)) : key
            return .folderNamed(folder)
        }
        switch DesktopItems.match(name) {
        case .application(let url, let title): return .application(url, title)
        case .duplicateApplications: return .unavailable("有同名软件，请先给要关的那一个取个叫法。")
        case .desktop(let urls):
            let folders = urls.compactMap { folderURL($0) }
            if folders.count == 1 { return .folder(folders[0]) }
            if folders.count > 1 { return .unavailable("有多个同名文件夹，请说得更具体一些。") }
        case .unreadable(let reason): return .unavailable(reason)
        default: break
        }
        return .unavailable("没有找到这个桌面文件夹。")
    }

    static func folderURL(_ url: URL) -> URL? {
        var target = url
        if (try? url.resourceValues(forKeys: [.isAliasFileKey]).isAliasFile) == true {
            guard let resolved = try? URL(resolvingAliasFileAt: url, options: [.withoutUI, .withoutMounting]) else { return nil }
            target = resolved
        }
        target = target.resolvingSymlinksInPath().standardizedFileURL
        let properties = try? target.resourceValues(forKeys: [.isDirectoryKey, .isPackageKey])
        return properties?.isDirectory == true && properties?.isPackage != true ? target : nil
    }

    func perform() -> String {
        switch self {
        case .unavailable(let message): return message
        case .application(let url, let name):
            guard let id = Bundle(url: url)?.bundleIdentifier else { return "无法确认这个软件。" }
            if id == "com.apple.finder" { return "想关哪个访达窗口？请说文件夹名。" }
            let apps = NSRunningApplication.runningApplications(withBundleIdentifier: id).filter { !$0.isTerminated }
            guard !apps.isEmpty else { return "「" + name + "」已经退出了。" }
            guard apps.count == 1 else { return "有多个「" + name + "」正在运行，请在软件里选择要关的窗口。" }
            return apps[0].terminate() ? "已请求退出「" + name + "」。" : "「" + name + "」未接受退出请求。"
        case .folder(let url): return closeFolder(kind: "path", value: url.path)
        case .folderNamed(let name): return closeFolder(kind: "name", value: name)
        }
    }

    private func closeFolder(kind: String, value: String) -> String {
        guard !NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.finder").isEmpty,
              let script = Bundle.main.url(forResource: "close-folder", withExtension: "js") else { return "访达窗口不可用。" }
        let p = Process(), out = Pipe(), errors = Pipe()
        p.executableURL = URL(fileURLWithPath: "/usr/bin/osascript")
        p.arguments = ["-l", "JavaScript", script.path, kind, value]
        p.standardOutput = out
        p.standardError = errors
        do { try p.run() } catch { return "未能向访达发送指令。" }
        let data = out.fileHandleForReading.readDataToEndOfFile()
        let error = errors.fileHandleForReading.readDataToEndOfFile()
        p.waitUntilExit()
        if p.terminationStatus != 0 {
            if String(decoding: error, as: UTF8.self).contains("-1743") { return "请在「系统设置 → 隐私与安全性 → 自动化」允许夏目控制访达。" }
            return "访达没有完成这次关闭。"
        }
        switch String(decoding: data, as: UTF8.self).trimmingCharacters(in: .whitespacesAndNewlines) {
        case "closed": return "已关上文件夹窗口。"
        case "ambiguous": return "有多个匹配的窗口，请明确要关哪个文件夹。"
        default: return "没找到打开着的这个文件夹。"
        }
    }
}
