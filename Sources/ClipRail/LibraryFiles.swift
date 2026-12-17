import Foundation

/// File operations that need the user's Library or Trash. The native test
/// harness supplies a temporary implementation instead.
enum LibraryFiles {
    static let support = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
        .appendingPathComponent("ClipRail", isDirectory: true)

    static func trash(_ url: URL) throws -> URL? {
        var result: NSURL?
        try FileManager.default.trashItem(at: url, resultingItemURL: &result)
        return result as URL?
    }
}
