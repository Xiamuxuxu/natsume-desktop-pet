import AppKit

let app = NSApplication.shared
let pet = Bundle.main.bundleURL.deletingLastPathComponent().appendingPathComponent("夏目桌宠.app")
guard let bundle = Bundle(url: pet), bundle.bundleIdentifier == "local.natsume.desktoppet",
      let request = bundle.url(forResource: "listen-once", withExtension: "natsumevoice") else {
    let alert = NSAlert()
    alert.messageText = "请把「呼叫夏目」和「夏目桌宠」放在同一个文件夹里。"
    alert.runModal()
    exit(1)
}
NSWorkspace.shared.open([request], withApplicationAt: pet, configuration: .init()) { _, error in
    if let error { NSAlert(error: error).runModal() }
    app.terminate(nil)
}
app.run()
