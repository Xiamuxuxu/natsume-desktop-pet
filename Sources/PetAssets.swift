import Foundation

/// A path cached by Bundle.main goes stale when Finder moves a running app.
/// Keep the file reference as a CFURL. Bridging it to URL resolves it too early.
struct PetAssetDirectory {
    private let original: URL
    private let reference: CFURL?

    init(_ directory: URL) {
        original = directory
        reference = CFURLCreateFileReferenceURL(nil, directory as CFURL, nil)?.takeRetainedValue()
    }

    var url: URL {
        guard let reference,
              let path = CFURLCreateFilePathURL(nil, reference, nil)?.takeRetainedValue() else { return original }
        return path as URL
    }

    private static let app = PetAssetDirectory(Bundle.main.bundleURL)

    static var bundle: Bundle {
        let current = app.url
        if current == app.original { return .main }
        guard let moved = Bundle(url: current), moved.bundleIdentifier == Bundle.main.bundleIdentifier else {
            return .main
        }
        return moved
    }
}
