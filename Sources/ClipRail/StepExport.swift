import Darwin
import Foundation

/// A selection remembers the version the user saw, not just its pathname.
struct StepImage: Identifiable, Sendable {
    var id: URL { url }
    let url: URL
    private let version: stat

    init?(_ url: URL) {
        guard url.isFileURL, !url.path.utf8.contains(0),
              ["jpg", "jpeg", "png", "gif", "bmp", "tif", "tiff", "webp", "heic"]
                .contains(url.pathExtension.lowercased()) else { return nil }
        // Don't follow a substituted symlink or block on a named pipe.
        let fd = open(url.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
        guard fd >= 0 else { return nil }
        defer { close(fd) }
        var info = stat()
        guard fstat(fd, &info) == 0, info.st_mode & S_IFMT == S_IFREG else { return nil }
        self.url = url
        self.version = info
        guard hasImageHeader(fd) else { return nil }
    }

    /// Only read a short prefix. No image is decoded or re-encoded.
    private func hasImageHeader(_ fd: Int32) -> Bool {
        var bytes = [UInt8](repeating: 0, count: 64)
        let length = pread(fd, &bytes, 64, 0)
        guard length > 0 else { return false }
        let header = bytes.prefix(length)
        switch url.pathExtension.lowercased() {
        case "jpg", "jpeg": return header.starts(with: [0xff, 0xd8, 0xff])
        case "png": return header.starts(with: [137, 80, 78, 71, 13, 10, 26, 10])
        case "gif": return header.starts(with: "GIF87a".utf8) || header.starts(with: "GIF89a".utf8)
        case "bmp": return header.starts(with: "BM".utf8)
        case "tif", "tiff":
            return header.starts(with: [73, 73, 42, 0]) || header.starts(with: [77, 77, 0, 42])
        case "webp": return header.starts(with: "RIFF".utf8) && header.dropFirst(8).starts(with: "WEBP".utf8)
        case "heic":
            // HEIC can list its brand either as the major brand or among
            // the compatible brands of the ISO base media file type box.
            guard length >= 16, header.dropFirst(4).starts(with: "ftyp".utf8) else { return false }
            let size = header.prefix(4).reduce(0) { ($0 << 8) | Int($1) }
            guard size >= 16, size <= version.st_size else { return false }
            for offset in stride(from: 8, through: min(length, size) - 4, by: 4) where offset != 12 {
                let brand = String(decoding: header[offset..<(offset + 4)], as: UTF8.self)
                if ["heic", "heix", "hevc", "hevx", "heim", "heis", "hevm", "hevs"].contains(brand) { return true }
            }
            return false
        default: return false
        }
    }

    fileprivate func sameFile(as other: Self) -> Bool {
        version.st_dev == other.version.st_dev && version.st_ino == other.version.st_ino
    }

    private func matches(_ info: stat) -> Bool {
        info.st_dev == version.st_dev && info.st_ino == version.st_ino &&
        info.st_size == version.st_size &&
        info.st_mtimespec.tv_sec == version.st_mtimespec.tv_sec &&
        info.st_mtimespec.tv_nsec == version.st_mtimespec.tv_nsec &&
        info.st_ctimespec.tv_sec == version.st_ctimespec.tv_sec &&
        info.st_ctimespec.tv_nsec == version.st_ctimespec.tv_nsec
    }

    fileprivate var isCurrent: Bool {
        var info = stat()
        return lstat(url.path, &info) == 0 && matches(info)
    }

    fileprivate func copy(to output: Int32) throws {
        let input = open(url.path, O_RDONLY | O_CLOEXEC | O_NOFOLLOW | O_NONBLOCK)
        guard input >= 0 else { throw StepExport.Failure.changed }
        defer { close(input) }
        var info = stat()
        guard fstat(input, &info) == 0, matches(info), hasImageHeader(input) else { throw StepExport.Failure.changed }
        guard fcopyfile(input, output, nil, copyfile_flags_t(COPYFILE_DATA)) == 0,
              fstat(output, &info) == 0, info.st_size == version.st_size else { throw StepExport.Failure.destination }
        guard fstat(input, &info) == 0, matches(info) else { throw StepExport.Failure.changed }
    }
}

enum StepExport {
    enum Failure: LocalizedError {
        case selection, changed, destination

        var errorDescription: String? {
            let chinese = Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true
            switch self {
            case .selection:
                return chinese ? "请选择 1 到 99 张不同的图片。" : "Select 1 to 99 different images."
            case .changed:
                return chinese ? "图片已更改或不可用，请重新选择后再导出。" :
                    "An image changed or is unavailable. Select the images again before exporting."
            case .destination:
                return chinese ? "无法创建步骤文件夹，请检查存储空间和文件夹权限。" :
                    "Couldn’t create the steps folder. Check available space and folder permissions."
            }
        }
    }

    /// Call from a background queue. Open directory handles anchor all writes
    /// and cleanup to this export, even if Finder renames a parent folder.
    static func export(_ images: [StepImage], to parent: URL) throws -> [URL] {
        guard (1...99).contains(images.count) else { throw Failure.selection }
        for (index, image) in images.enumerated() {
            guard !images[..<index].contains(where: { $0.sameFile(as: image) }) else { throw Failure.selection }
        }
        guard parent.isFileURL, !parent.path.utf8.contains(0) else { throw Failure.destination }
        let flags = O_RDONLY | O_DIRECTORY | O_CLOEXEC | O_NOFOLLOW
        let folder = open(parent.path, flags)
        guard folder >= 0 else { throw Failure.destination }
        defer { close(folder) }

        let staging = ".ClipRail-" + UUID().uuidString
        guard mkdirat(folder, staging, 0o700) == 0 else { throw Failure.destination }
        let stage = openat(folder, staging, flags)
        guard stage >= 0 else {
            unlinkat(folder, staging, AT_REMOVEDIR)
            throw Failure.destination
        }
        var created: [String] = []
        var published = false
        defer {
            if !published {
                for name in created { unlinkat(stage, name, 0) }
                unlinkat(folder, staging, AT_REMOVEDIR)
            }
            close(stage)
        }

        for (index, image) in images.enumerated() {
            let name = String(format: "%02d", index + 1) + "." + image.url.pathExtension
            let output = openat(stage, name, O_WRONLY | O_CREAT | O_EXCL | O_CLOEXEC, 0o600)
            guard output >= 0 else { throw Failure.destination }
            created.append(name)
            do { try image.copy(to: output) }
            catch { close(output); throw error }
            guard close(output) == 0 else { throw Failure.destination }
        }

        let clock = DateFormatter()
        clock.locale = Locale(identifier: "en_US_POSIX")
        clock.dateFormat = "yyyyMMdd-HHmmss"
        let prefix = "ClipRail-" + clock.string(from: Date())
        // Catch earlier steps edited while later steps were copying.
        guard images.allSatisfy(\.isCurrent) else { throw Failure.changed }
        for number in 1...1000 {
            let name = number == 1 ? prefix : prefix + "-\(number)"
            // A concurrent export, file, or empty folder can already own
            // this name. The kernel checks and publishes in one operation.
            if renameatx_np(folder, staging, folder, name, UInt32(RENAME_EXCL)) == 0 {
                published = true
                let destination = parent.appendingPathComponent(name, isDirectory: true)
                return created.map { destination.appendingPathComponent($0) }
            }
            guard errno == EEXIST else { throw Failure.destination }
        }
        throw Failure.destination
    }
}
