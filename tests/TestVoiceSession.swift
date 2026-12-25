// Test the real menus, deadlines and turn routing without requesting mic access.
import AppKit

private final class ScriptedVoice: VoiceListening {
    @MainActor var send: ((String, Bool) -> Bool)?
    @MainActor var sessions = 0
    @MainActor var stops = 0
    @MainActor private var finished = false

    @MainActor private func run(ready: @escaping @MainActor () -> Void,
                                receive: @escaping @MainActor (String, Double, Double, Bool) -> Bool) async throws {
        precondition(send == nil)
        sessions += 1
        finished = false
        defer { send = nil; stops += 1 }
        send = { [weak self] text, final in
            let stop = receive(text, 0, 1, final)
            self?.finished = stop
            return stop
        }
        ready()
        while !finished { try await Task.sleep(for: .milliseconds(10)) }
    }

    func listen(hints: [String], useParaformer: Bool, ready: @escaping @MainActor () -> Void,
                receive: @escaping @MainActor (String, Double, Double, Bool) -> Bool) async throws {
        precondition(hints.contains("打开") && hints.contains("结束"))
        try await run(ready: ready, receive: receive)
    }
}

@main enum TestVoiceSession {
    @MainActor static func main() async throws {
        precondition(Bundle.main.bundleIdentifier == "local.natsume.test.voice")
        precondition(VoiceRequest.command.listeningLimit == 10 && VoiceRequest.continuous.listeningLimit == nil)
        let teach = VoiceRequest.teach(URL(fileURLWithPath: "/Applications/Test.app"))
        precondition(teach.turn("打开", final: true) == .teachName("打开"))
        precondition(teach.turn("结束", final: true) == .finish)
        for mode in [VoiceRequest.command, .continuous] {
            precondition(mode.turn("夏目，打开！", final: true) == .startContinuous)
            precondition(mode.turn("打开微信", final: true) == .perform(.open("微信")))
            precondition(mode.turn("打开结束报告", final: true) == .perform(.open("结束报告")))
            precondition(mode.turn("关闭飞书", final: true) == .perform(.close("飞书")))
            precondition(mode.turn("请帮我去左上角", final: true) == .perform(.move(.topLeft)))
            precondition(mode.turn("夏目，结束。", final: true) == .finish)
            precondition(mode.turn("结束", final: false) == .wait)
            precondition(mode.turn("打开", final: false) == .wait)
        }
        _ = NSApplication.shared
        UserDefaults.standard.set("winter",forKey:"outfitSeason")
        UserDefaults.standard.set(false,forKey:"idleSpringStroll")
        // Move only the disposable copy made by TestVoiceSession.sh.
        let original = Bundle.main.bundleURL
        let directory = original.deletingLastPathComponent()
        precondition(directory.lastPathComponent.hasPrefix("natsume-test-voice."))
        let moved = directory.appendingPathComponent("Moved.app")
        let files = FileManager.default
        let winter = original.appendingPathComponent("Contents/Resources/Looks/winter-2.png")
        let savedWinter = directory.appendingPathComponent("winter-2.png")
        try files.moveItem(at: winter, to: savedWinter)
        let app = AppDelegate(), input = ScriptedVoice()
        app.makeListener = { input }
        app.applicationDidFinishLaunching(Notification(name:NSApplication.didFinishLaunchingNotification))
        let pet = app.window.contentView as! PetView
        let menu = app.statusItem.menu!
        let other = pet.menu!
        func select(_ title: String, from source: NSMenu) {
            let item = source.item(withTitle:title)!
            precondition(!item.isHidden && NSApp.sendAction(item.action!, to:item.target, from:item))
        }
        precondition(pet.season == .spring && other.item(withTitle: "春季动作") != nil)
        precondition(UserDefaults.standard.string(forKey: "outfitSeason") == "winter")
        try files.moveItem(at: savedWinter, to: winter)
        select("冬季造型", from: menu.item(withTitle: "四季衣橱")!.submenu!)
        precondition(pet.season == .winter)
        try files.moveItem(at: original, to: moved)
        do {
            defer { try! files.moveItem(at: moved, to: original) }
            let picker = other.item(withTitle: "选择季节")!.submenu!
            let looks = moved.appendingPathComponent("Contents/Resources/Looks")
            let summer = looks.appendingPathComponent("summer-4.png")
            let backup = directory.appendingPathComponent("summer-4.png")
            try files.moveItem(at: summer, to: backup)
            let current = pet.lookIndex
            select("夏季造型", from: picker)
            precondition(pet.season == .winter && pet.lookIndex == current)
            precondition(UserDefaults.standard.string(forKey: "outfitSeason") == "winter")
            precondition(picker.item(withTitle: "冬季造型")?.state == .on)
            precondition(other.item(withTitle: "冬季动作") != nil && !pet.bubble.isHidden)
            try files.moveItem(at: backup, to: summer)
            for season in [Season.spring, .summer, .autumn, .winter] {
                select("\(season.title)季造型", from: picker)
                precondition(pet.season == season)
                precondition(UserDefaults.standard.string(forKey: "outfitSeason") == season.rawValue)
                precondition(menu.item(withTitle: "\(season.title)季动作") != nil)
                precondition(pet.actions?.choices.count == 5)
                if season == .spring && !NSWorkspace.shared.accessibilityDisplayShouldReduceMotion {
                    pet.playStroll()
                    pet.advanceSeasonalAction(at: ProcessInfo.processInfo.systemUptime + 5, free: false, reduced: false)
                    precondition(pet.stroll?.active == true && pet.stroll!.index > 20)
                }
            }
            precondition(MotionFrames(.winterWalk, bundle: PetAssetDirectory.bundle)?.image(at: 80) != nil)
        }
        print("PASS startup fallback, live bundle move, missing outfit rollback, retry, season menus, walk and winter frames")
        func awaitInput(_ live:Bool) async throws {
            for _ in 0..<500 {
                if (input.send != nil) == live && pet.voiceBusy == live { return }
                try await Task.sleep(for:.milliseconds(20))
            }
            preconditionFailure("Unexpected voice state")
        }
        precondition(!pet.voiceBusy && input.send == nil)
        select("听我说一句", from:menu)
        try await awaitInput(true)
        precondition(!input.send!("打开",false))
        precondition(app.statusItem.button?.title == "夏目 · 请说")
        precondition(!input.send!("打开",true))
        precondition(app.statusItem.button?.title == "夏目 · 连续聆听中")
        precondition(other.item(withTitle:"现在关麦") != nil)
        try await Task.sleep(for:.milliseconds(10500))
        precondition(!input.send!("你好",true))
        precondition(!input.send!("去左上角",true))
        precondition(pet.bubble.stringValue.contains("左上角"))
        precondition(!input.send!("随便说一句",true))
        precondition(pet.bubble.stringValue.contains("还在听"))
        precondition(!input.send!("去右下角",true))
        precondition(pet.bubble.stringValue.contains("右下角"))
        precondition(input.sessions == 1 && input.send!("结束",true))
        try await awaitInput(false)
        precondition(app.statusItem.button?.title == "夏目" && input.stops == 1)
        precondition(pet.bubble.stringValue.contains("麦克风已关闭"))
        select("打开连续语音", from:other)
        try await awaitInput(true)
        precondition(!input.send!("谢谢",true))
        select("现在关麦", from:menu)
        try await awaitInput(false)
        select("听我说一句", from:other)
        try await awaitInput(true)
        precondition(input.send!("右上角",true))
        try await awaitInput(false)
        precondition(pet.bubble.stringValue.contains("右上角"))
        select("打开连续语音", from:menu)
        try await awaitInput(true)
        select("收起夏目", from:other)
        try await awaitInput(false)
        app.showPet()
        precondition(!pet.voiceBusy && input.sessions == 4 && input.stops == 4)
        app.applicationWillTerminate(Notification(name:NSApplication.willTerminateNotification))
        print("PASS voice controls, continuous turns after 10.5 seconds, single command, teaching, spoken stop, menu stop and hide")
    }
}
