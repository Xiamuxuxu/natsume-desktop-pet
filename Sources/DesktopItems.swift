import AppKit
import UniformTypeIdentifiers

struct DesktopItems {
    static let directory = FileManager.default.urls(for: .desktopDirectory, in: .userDomainMask)[0]
    private static let bindingKey = "spokenDesktopBindings"
    private static var bindings: [String: Data] {
        UserDefaults.standard.dictionary(forKey: bindingKey) as? [String: Data] ?? [:]
    }
    static var savedNames: [String] { Array(bindings.keys.sorted().prefix(80)) }

    static func spokenNames(on desktop: URL = directory) -> [String] {
        let keys: Set<URLResourceKey> = [.contentModificationDateKey, .isDirectoryKey]
        let entries = (try? FileManager.default.contentsOfDirectory(at: desktop,
            includingPropertiesForKeys: Array(keys), options: [.skipsHiddenFiles])) ?? []
        let names = entries.map { url -> (name: String, modified: Date) in
            let properties = try? url.resourceValues(forKeys: keys)
            let name = properties?.isDirectory == true ? url.lastPathComponent : url.deletingPathExtension().lastPathComponent
            return (name, properties?.contentModificationDate ?? .distantPast)
        }
        return names.sorted { a, b in
            a.modified == b.modified ? a.name < b.name : a.modified > b.modified
        }.map(\.name)
    }

    enum Match {
        case application(URL, String)
        case desktop([URL])
        case missing, duplicateApplications, unreadable(String)
    }

    private static func sameDirectory(_ lhs: URL, _ rhs: URL) -> Bool {
        lhs.resolvingSymlinksInPath().standardizedFileURL.path == rhs.resolvingSymlinksInPath().standardizedFileURL.path
    }

    static func bind(_ name: String, to url: URL, on desktop: URL = directory) -> Bool {
        let key = splitName(name).target
        guard !key.isEmpty, sameDirectory(url.deletingLastPathComponent(), desktop),
              let data = try? url.bookmarkData(options: .minimalBookmark, includingResourceValuesForKeys: nil, relativeTo: nil) else { return false }
        var saved = bindings
        saved[key] = data
        UserDefaults.standard.set(saved, forKey: bindingKey)
        return true
    }

    static func splitName(_ name: String) -> (target: String, desktopOnly: Bool) {
        let key = AppUtterance.compact(name)
        let desktops = ["我的电脑的桌面", "我的电脑桌面", "我电脑的桌面", "我电脑桌面", "我的桌面", "我桌面", "电脑的桌面", "电脑桌面", "桌面"]
        guard let scope = desktops.first(where: { key.hasPrefix($0) }) else { return (key, false) }
        let rest = key.dropFirst(scope.count)
        if rest.isEmpty { return ("", true) }
        let markers = ["上面的", "上边的", "上的", "里面的", "里的", "里面", "上面", "上", "的"]
        guard let marker = markers.first(where: { rest.hasPrefix($0) }) else { return (key, false) }
        return (String(rest.dropFirst(marker.count)), true)
    }

    static func boundItem(named key: String, on desktop: URL = directory) -> URL? {
        guard let data = bindings[key] else { return nil }
        var stale = false
        guard let url = try? URL(resolvingBookmarkData: data, options: [.withoutUI, .withoutMounting],
                                 relativeTo: nil, bookmarkDataIsStale: &stale),
              sameDirectory(url.deletingLastPathComponent(), desktop) else { return nil }
        return url
    }

    static func match(_ name: String, on desktop: URL = directory) -> Match {
        let (target, desktopOnly) = splitName(name)
        if target.isEmpty { return desktopOnly ? .desktop([desktop]) : .missing }

        if !desktopOnly {
            switch InstalledApps.match(target) {
            case .found(let url, let display): return .application(url, display)
            case .ambiguous: return .duplicateApplications
            case .missing: break
            }
        }
        do {
            let entries = try FileManager.default.contentsOfDirectory(at: desktop,
                includingPropertiesForKeys: [.contentTypeKey, .isDirectoryKey, .isAliasFileKey], options: [.skipsHiddenFiles])
            if let url = boundItem(named: target, on: desktop),
               let entry = entries.first(where: { $0.standardizedFileURL.path == url.standardizedFileURL.path }) {
                return .desktop([entry])
            }
            func named(_ spoken: String, among urls: [URL]) -> [URL] {
                let exact = urls.filter { AppUtterance.compact($0.lastPathComponent) == spoken }
                if !exact.isEmpty { return exact }
                return urls.filter { url in
                    let isDirectory = (try? url.resourceValues(forKeys: [.isDirectoryKey]).isDirectory) == true
                    let stem = url.deletingPathExtension().lastPathComponent
                    return AppUtterance.compact(FileManager.default.displayName(atPath: url.path)) == spoken ||
                        (!isDirectory && AppUtterance.compact(stem) == spoken)
                }
            }
            let exact = named(target, among: entries)
            if !exact.isEmpty { return .desktop(exact) }
            let kinds: [(String, UTType)] = [("文件夹", .folder), ("文件", .data), ("照片", .image),
                                             ("图片", .image), ("视频", .movie), ("音频", .audio),
                                             ("表格", .spreadsheet), ("文稿", .text), ("快捷方式", .aliasFile)]
            for (word, type) in kinds where target.hasSuffix(word) && target.count > word.count {
                let stem = String(target.dropLast(word.count))
                let files = entries.filter { url in
                    let properties = try? url.resourceValues(forKeys: [.contentTypeKey, .isAliasFileKey, .isSymbolicLinkKey])
                    if type == .aliasFile {
                        return properties?.isAliasFile == true || properties?.isSymbolicLink == true ||
                               ["webloc", "url"].contains(url.pathExtension.lowercased())
                    }
                    return properties?.contentType?.conforms(to: type) == true
                }
                let matches = named(stem, among: files)
                if !matches.isEmpty { return .desktop(matches) }
            }
            return .missing
        } catch {
            return .unreadable(error.localizedDescription)
        }
    }
}
