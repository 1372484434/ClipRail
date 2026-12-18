import AppKit
import UniformTypeIdentifiers

/// File type determines how to show a card. Ownership is a separate choice
/// on the card, never inferred from an extension or the folder someone chose.
enum LinkedFiles {
    static let maxTextBytes = 1_000_000

    static func supports(_ url: URL) -> Bool {
        guard url.isFileURL, url.host == nil || url.host == "" || url.host == "localhost" else { return false }
        if isText(url) || isRecording(url) || isPDF(url) { return true }
        return UTType(filenameExtension: url.pathExtension)?.conforms(to: .image) == true
    }

    static func canLink(_ url: URL) -> Bool {
        let keys: Set<URLResourceKey> = [.isRegularFileKey, .isReadableKey, .isSymbolicLinkKey, .isAliasFileKey, .fileSizeKey]
        guard supports(url), let values = try? URL(fileURLWithPath: url.path).resourceValues(forKeys: keys),
              values.isRegularFile == true, values.isReadable == true,
              values.isSymbolicLink != true, values.isAliasFile != true else { return false }
        return !isText(url) || (values.fileSize ?? Int.max) <= maxTextBytes
    }

    static func isNotesMirror(_ url: URL) -> Bool {
        url.pathExtension == "txt" && UUID(uuidString: url.deletingPathExtension().lastPathComponent) != nil &&
            url.deletingLastPathComponent().standardizedFileURL.path ==
            LibraryFiles.support.appendingPathComponent("AppleNotes", isDirectory: true).standardizedFileURL.path
    }

    static func isPDF(_ url: URL) -> Bool { url.pathExtension.lowercased() == "pdf" }

    /// Render only the first page, at card resolution. Copy and drag still
    /// use the PDF file rather than turning a document into a screenshot.
    static func firstPage(_ url: URL, maxPixels: Int) -> NSImage? {
        guard let pdf = CGPDFDocument(url as CFURL), let page = pdf.page(at: 1), maxPixels > 0 else { return nil }
        let size = page.getBoxRect(.cropBox).size
        guard size.width.isFinite, size.height.isFinite, size.width > 0, size.height > 0 else { return nil }
        let rotated = page.rotationAngle % 180 != 0
        let scale = CGFloat(min(4096, maxPixels)) / max(size.width, size.height)
        guard scale.isFinite else { return nil }
        let w = max(1, Int(((rotated ? size.height : size.width) * scale).rounded()))
        let h = max(1, Int(((rotated ? size.width : size.height) * scale).rounded()))
        guard let ctx = CGContext(data: nil, width: w, height: h, bitsPerComponent: 8, bytesPerRow: 0,
                                  space: CGColorSpaceCreateDeviceRGB(),
                                  bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        let bounds = CGRect(x: 0, y: 0, width: w, height: h)
        ctx.setFillColor(CGColor(gray: 1, alpha: 1))
        ctx.fill(bounds)
        ctx.concatenate(page.getDrawingTransform(.cropBox, rect: bounds, rotate: 0, preserveAspectRatio: true))
        ctx.drawPDFPage(page)
        guard let image = ctx.makeImage() else { return nil }
        return NSImage(cgImage: image, size: bounds.size)
    }
}

/// Watch each linked file, not every file in its parent folder. Editors often
/// replace the inode on save. Reopen the path after the burst of notifications
/// so later edits are seen too. No polling while the line is tucked away.
@MainActor final class LinkedFileWatcher {
    private final class Observation {
        var source: DispatchSourceFileSystemObject?
        var pending: DispatchWorkItem?

        deinit {
            pending?.cancel()
            source?.cancel()
        }
    }

    private var observations: [URL: Observation] = [:]
    var onChange: ((URL) -> Void)?

    func update(_ urls: Set<URL>) {
        observations = observations.filter { urls.contains($0.key) }
        for url in urls where observations[url] == nil {
            let observation = Observation()
            observations[url] = observation
            watch(url, observation)
        }
    }

    private func watch(_ url: URL, _ observation: Observation) {
        observation.source?.cancel()
        observation.source = nil
        let fd = open(url.path, O_EVTONLY | O_CLOEXEC | O_NOFOLLOW)
        guard fd >= 0 else { return }
        let source = DispatchSource.makeFileSystemObjectSource(fileDescriptor: fd,
            eventMask: [.write, .extend, .attrib, .delete, .rename, .revoke], queue: .main)
        source.setCancelHandler { close(fd) }
        source.setEventHandler { [weak self, weak observation] in
            MainActor.assumeIsolated {
                guard let self, let observation else { return }
                self.schedule(url, observation, retry: true)
            }
        }
        observation.source = source
        source.resume()
    }

    private func schedule(_ url: URL, _ observation: Observation, retry: Bool) {
        observation.pending?.cancel()
        let work = DispatchWorkItem { [weak self, weak observation] in
            guard let self, let observation, self.observations[url] === observation else { return }
            self.watch(url, observation)
            if observation.source == nil && retry {
                self.schedule(url, observation, retry: false)
            } else {
                self.onChange?(url)
            }
        }
        observation.pending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + (retry ? 0.25 : 1.5), execute: work)
    }
}
