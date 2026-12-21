import AppKit

struct PetRemoval {
    let appURL: URL
    static let bundleID = "local.natsume.desktoppet"
    private let installationID: NSObjectProtocol?

    init(beside directory: URL) {
        self.init(appURL: directory.appendingPathComponent("夏目桌宠.app", isDirectory: true))
    }

    init(appURL: URL) {
        self.appURL = appURL.standardizedFileURL
        installationID = try? self.appURL.resourceValues(forKeys: [.fileResourceIdentifierKey]).fileResourceIdentifier
    }

    func confirm() -> Bool {
        let alert = NSAlert()
        alert.messageText = "卸载夏目桌宠？"
        alert.informativeText = "此应用会移到废纸篓，服装素材和源代码会保留。\n\n" + appURL.path
        alert.addButton(withTitle: "取消").keyEquivalent = "\r"
        alert.addButton(withTitle: "卸载").hasDestructiveAction = true
        return alert.runModal() == .alertSecondButtonReturn
    }

    func validate() throws {
        let currentURL = URL(fileURLWithPath: appURL.path)
        let attributes = try currentURL.resourceValues(forKeys: [.isSymbolicLinkKey, .isDirectoryKey, .fileResourceIdentifierKey])
        guard attributes.isDirectory == true, attributes.isSymbolicLink != true,
              let installationID, let currentID = attributes.fileResourceIdentifier,
              installationID.isEqual(currentID),
              Bundle(url: appURL)?.bundleIdentifier == Self.bundleID else {
            throw RemovalError.unrecognizedApp
        }
    }

    private var runningCopies: [NSRunningApplication] {
        let target = appURL.resolvingSymlinksInPath().standardizedFileURL.path
        return NSRunningApplication.runningApplications(withBundleIdentifier: Self.bundleID).filter {
            !$0.isTerminated && $0.bundleURL?.resolvingSymlinksInPath().standardizedFileURL.path == target
        }
    }

    func moveToTrash() throws {
        try validate()
        for app in runningCopies {
            app.terminate()
        }
        let deadline = ProcessInfo.processInfo.systemUptime + 6
        while !runningCopies.isEmpty && ProcessInfo.processInfo.systemUptime < deadline {
            RunLoop.current.run(until: Date(timeIntervalSinceNow: 0.1))
        }
        guard runningCopies.isEmpty else { throw RemovalError.stillRunning }
        try trashBundle()
    }

    func trashBundle() throws {
        try validate()
        try FileManager.default.trashItem(at: appURL, resultingItemURL: nil)
    }

    enum RemovalError: LocalizedError {
        case unrecognizedApp, stillRunning
        var errorDescription: String? {
            switch self {
            case .unrecognizedApp: return "原位置的桌宠已变更。请重新打开要卸载的那份桌宠后再试。"
            case .stillRunning: return "夏目还在运行。请在菜单栏选「夏目 → 退出桌宠」，然后重新打开卸载工具。"
            }
        }
    }
}
