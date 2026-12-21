import AppKit

enum AppUtterance: Equatable {
    case wake
    case open(String)
    case close(String)
    case locate(String)
    case move(ScreenCorner)
    case unrelated

    static func compact(_ text: String) -> String {
        text.folding(options: [.caseInsensitive, .widthInsensitive], locale: Locale(identifier: "zh_CN"))
            .filter { !$0.isWhitespace && !$0.isPunctuation }
    }

    private static let requestLead = #"(?:(?:你|您)?(?:能不能|可不可以|能否|可以|能|请)?(?:帮我|帮忙|给我|替我)?|我(?:想要|想))"#
    private static let requestEnd = #"(?:可以吗|好吗|好么|行吗|吗|吧|呀|啊)?$"#
    private static let request = try! NSRegularExpression(pattern: "^" + requestLead
        + #"(?:(?:在|从|去)((?:我的|我)?(?:电脑的?)?桌面)(?:上面|里面|上|里|中)?)?(?:(关闭|关上|关掉|退出|关|打开|启动|调出来|调出|找到|找一下|找找|找|定位到|定位|切换到)(?:一下|一个|个)?(.+?)|把(.+?)(?:给我|给)?(关闭|关上|关掉|退出|打开|启动|调出来|调出|找出来|找到)(?:一下)?)"#
        + requestEnd)
    private static let cornerRequest = try! NSRegularExpression(pattern: "^" + requestLead
        + #"(?:(?:把|让)?(?:你|自己|夏目|桌宠))?(?:(?:移|移动|挪|挪动|走|跑|跳|换|坐)(?:到|去)|去|到|待在)?(?:(?:我的?)?(?:电脑的?)?(?:桌面|屏幕)(?:上面?的?|的)?)?([左右][上下])角?(?:一下)?"#
        + requestEnd)

    static func parse(_ transcript: String, alreadyAwake: Bool) -> Self {
        var phrase = compact(transcript)
        let greeting = ["你好", "嘿", "嗨", "喂"].first(where: { phrase.hasPrefix($0) })
        if let greeting { phrase.removeFirst(greeting.count) }
        let name = String(phrase.prefix(2))
        if VoiceSummon.isName(name) || name == "项目" {
            phrase.removeFirst(name.count)
            if phrase.isEmpty { return .wake }
        } else {
            // In continuous dictation the system sometimes trims the first syllable of 夏目.
            if phrase.hasPrefix("目帮我") || phrase.hasPrefix("目请帮我") { phrase.removeFirst() }
            let directRequest = phrase.hasPrefix("帮我") || phrase.hasPrefix("请帮我")
            guard alreadyAwake || directRequest else { return .unrelated }
        }
        let string = phrase as NSString
        let range = NSRange(location: 0, length: string.length)
        if let result = cornerRequest.firstMatch(in: phrase, range: range),
           let corner = ScreenCorner(rawValue: string.substring(with: result.range(at: 1)) + "角") {
            return .move(corner)
        }
        guard let result = request.firstMatch(in: phrase, range: range) else { return .unrelated }
        let reversed = result.range(at: 4).location != NSNotFound
        let verb = string.substring(with: result.range(at: reversed ? 5 : 2))
        var target = string.substring(with: result.range(at: reversed ? 4 : 3))
        if reversed && target.hasSuffix("的") { target.removeLast() }
        guard !target.isEmpty else { return .unrelated }
        if result.range(at: 1).location != NSNotFound { target = "桌面上的" + target }
        if verb.hasPrefix("关") || verb == "退出" { return .close(target) }
        return verb.hasPrefix("找") || verb.hasPrefix("定位") ? .locate(target) : .open(target)
    }
}

struct InstalledApps {
    // Match the application bundle even when the Finder name differs from its spoken name.
    static let nicknames: [(id: String, title: String, names: [String])] = [
        ("com.tencent.xinWeChat", "微信", ["微信", "WeChat", "威信", "微讯"]),
        ("com.bytedance.macos.feishu", "飞书", ["飞书", "Lark", "Feishu", "飞叔"]),
        ("com.openai.codex", "Codex", ["扣戴斯", "扣戴丝", "扣带斯", "扣代斯", "扣袋斯", "口袋斯", "寇戴斯", "Codex", "Code X"]),
        ("com.google.Chrome", "Google Chrome", ["谷歌浏览器", "Chrome", "克罗姆", "Google Chrome"]),
        ("com.docker.docker", "Docker", ["道克", "Docker", "多克"]),
        ("com.google.GeminiMacOS", "Gemini", ["杰米奈", "Gemini", "杰米尼", "杰米妮"])
    ]
    static var hints: [String] {
        let saved = UserDefaults.standard.dictionary(forKey: bindingKey) ?? [:]
        let common = ["夏目", "项目", "打开", "结束", "打开连续语音", "结束对话", "关闭麦克风", "打开微信", "打开飞书", "打开扣戴斯", "扣戴斯", "Codex", "打开桌面上的", "找到桌面上的"]
        var seen = Set<String>()
        var phrases = [String]()
        func append(_ candidates: [String], limit: Int) {
            for name in candidates {
                guard phrases.count < limit else { return }
                let key = AppUtterance.compact(name)
                if !key.isEmpty && name.count <= 50 && seen.insert(key).inserted { phrases.append(name) }
            }
        }
        let corners = ScreenCorner.allCases.flatMap { [$0.rawValue, "去" + $0.rawValue] }
        append(common + corners + saved.keys.sorted() + DesktopItems.savedNames, limit: 100)
        for app in nicknames where NSWorkspace.shared.urlForApplication(withBundleIdentifier: app.id) != nil {
            append([app.title] + app.names.prefix(2), limit: 100)
        }
        append(DesktopItems.spokenNames(), limit: min(100, phrases.count + 40))
        for url in applicationURLs() where phrases.count < 100 {
            guard let bundle = Bundle(url: url) else { continue }
            append(names(for: url, bundle: bundle), limit: 100)
        }
        return phrases
    }
    enum Match { case found(URL, String), missing, ambiguous }

    // Only suggest a unique English name one spelling edit away. The user confirms it.
    static func spellingSuggestion(for name: String) -> (url: URL, title: String)? {
        let key = AppUtterance.compact(name)
        guard (4...40).contains(key.count), key.allSatisfy({ $0.isASCII && $0.isLetter }) else { return nil }
        let heard = Array(key)
        func oneEdit(from name: String) -> Bool {
            let candidate = Array(AppUtterance.compact(name))
            guard candidate.allSatisfy({ $0.isASCII && $0.isLetter }) else { return false }
            if candidate.count == heard.count {
                let differences = heard.indices.filter { heard[$0] != candidate[$0] }
                if differences.count == 1 { return true }
                guard differences.count == 2, differences[1] == differences[0] + 1 else { return false }
                return heard[differences[0]] == candidate[differences[1]] && heard[differences[1]] == candidate[differences[0]]
            }
            guard abs(candidate.count - heard.count) == 1 else { return false }
            let (short, long) = heard.count < candidate.count ? (heard, candidate) : (candidate, heard)
            let i = short.indices.first { short[$0] != long[$0] } ?? short.count
            return short[i...].elementsEqual(long[(i + 1)...])
        }
        var found: [String: (URL, String)] = [:]
        for url in applicationURLs() {
            guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { continue }
            let aliases = nicknames.first { $0.id == id }?.names ?? []
            if (names(for: url, bundle: bundle) + aliases).contains(where: oneEdit) {
                found[id] = (NSWorkspace.shared.urlForApplication(withBundleIdentifier: id) ?? url,
                             url.deletingPathExtension().lastPathComponent)
                if found.count > 1 { return nil }
            }
        }
        return found.values.first
    }

    private static let bindingKey = "spokenAppBindings"

    static func bind(_ name: String, to url: URL) -> Bool {
        let key = AppUtterance.compact(name)
        guard !key.isEmpty, let bundle = Bundle(url: url), let id = bundle.bundleIdentifier,
              bundle.object(forInfoDictionaryKey: "CFBundlePackageType") as? String == "APPL" else { return false }
        var bindings = UserDefaults.standard.dictionary(forKey: bindingKey) as? [String: [String: String]] ?? [:]
        bindings[key] = ["id": id, "path": url.path]
        UserDefaults.standard.set(bindings, forKey: bindingKey)
        return true
    }

    static func match(_ spokenName: String) -> Match {
        let key = AppUtterance.compact(spokenName)
        let workspace = NSWorkspace.shared
        let bindings = UserDefaults.standard.dictionary(forKey: bindingKey) as? [String: [String: String]]
        if let binding = bindings?[key], let id = binding["id"], let path = binding["path"] {
            let saved = URL(fileURLWithPath: path)
            let url = Bundle(url: saved)?.bundleIdentifier == id ? saved : workspace.urlForApplication(withBundleIdentifier: id)
            guard let url else { return .missing }
            return .found(url, FileManager.default.displayName(atPath: url.path))
        }
        let pronunciation = spokenName.applyingTransform(.mandarinToLatin, reverse: false)?
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: nil)
        for app in nicknames where app.names.contains(where: { AppUtterance.compact($0) == key }) ||
            (app.id == "com.openai.codex" && pronunciation == "kou dai si") {
            guard let url = workspace.urlForApplication(withBundleIdentifier: app.id) else { return .missing }
            return .found(url, app.title)
        }
        var found: [String: (URL, String)] = [:]
        for url in applicationURLs() {
            guard let bundle = Bundle(url: url), let id = bundle.bundleIdentifier else { continue }
            if names(for: url, bundle: bundle).contains(where: { AppUtterance.compact($0) == key }) {
                found[id] = (workspace.urlForApplication(withBundleIdentifier: id) ?? url, FileManager.default.displayName(atPath: url.path))
            }
        }
        if found.count > 1 { return .ambiguous }
        guard let (url, name) = found.values.first else { return .missing }
        return .found(url, name)
    }

    private static func applicationURLs() -> [URL] {
        let fm = FileManager.default
        let roots = [URL(fileURLWithPath: "/Applications"), URL(fileURLWithPath: "/System/Applications"),
                     URL(fileURLWithPath: "/System/Library/CoreServices/Applications"),
                     fm.homeDirectoryForCurrentUser.appendingPathComponent("Applications")]
        var candidates = Set<URL>()
        for root in roots {
            guard let items = fm.enumerator(at: root, includingPropertiesForKeys: nil,
                                            options: [.skipsHiddenFiles, .skipsPackageDescendants]) else { continue }
            for case let url as URL in items where url.pathExtension.lowercased() == "app" {
                items.skipDescendants()
                candidates.insert(url.standardizedFileURL)
            }
        }
        // Spotlight also finds user-facing apps on the desktop and other indexed disks.
        let search = Process(), pipe = Pipe()
        search.executableURL = URL(fileURLWithPath: "/usr/bin/mdfind")
        search.arguments = ["-0", "kMDItemContentType == 'com.apple.application-bundle'"]
        search.standardOutput = pipe
        search.standardError = FileHandle.nullDevice
        if (try? search.run()) != nil {
            let results = pipe.fileHandleForReading.readDataToEndOfFile()
            search.waitUntilExit()
            for path in results.split(separator: 0) {
                if let path = String(data: path, encoding: .utf8), !path.contains(".app/Contents/") {
                    candidates.insert(URL(fileURLWithPath: path).standardizedFileURL)
                }
            }
        }
        let running = NSWorkspace.shared.runningApplications.filter { $0.activationPolicy == .regular }
        for app in running {
            if let url = app.bundleURL { candidates.insert(url.standardizedFileURL) }
        }
        // A small recognition vocabulary should favor the apps the user actually opens.
        let activeURLs = Set(running.compactMap { $0.bundleURL?.standardizedFileURL })
        return candidates.sorted { a, b in
            func priority(_ url: URL) -> Int {
                if activeURLs.contains(url) { return 0 }
                if url.path.hasPrefix("/Applications/") || url.path.hasPrefix(fm.homeDirectoryForCurrentUser.path + "/Applications/") { return 1 }
                return 2
            }
            return (priority(a), a.path) < (priority(b), b.path)
        }
    }

    private static func names(for url: URL, bundle: Bundle) -> [String] {
        let display = FileManager.default.displayName(atPath: url.path)
        let chinese = [Locale.Language(identifier: "zh-Hans-CN")]
        let localized = ["CFBundleSpokenName", "CFBundleDisplayName", "CFBundleName"].compactMap { field -> String? in
            let name = bundle.localizedString(forKey: field, value: field, table: "InfoPlist", localizations: chinese)
            return name == field ? nil : name
        }
        let names = [(display as NSString).deletingPathExtension, url.deletingPathExtension().lastPathComponent, display,
                     bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String,
                     bundle.object(forInfoDictionaryKey: "CFBundleName") as? String]
        return localized + names.compactMap { $0 }
    }
}
