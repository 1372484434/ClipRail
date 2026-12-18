// swiftc -parse-as-library Sources/ClipRail/StepExport.swift Tests/Steps/main.swift -o /tmp/StepExportChecks
import Foundation

@main struct StepExportChecks {
    static func main() async throws {
        let fm = FileManager.default
        let root = fm.temporaryDirectory.appendingPathComponent(UUID().uuidString, isDirectory: true)
        let other = root.appendingPathComponent("同名", isDirectory: true)
        let output = root.appendingPathComponent("Export here", isDirectory: true)
        try fm.createDirectory(at: root, withIntermediateDirectories: false)
        defer { try? fm.removeItem(at: root) }
        try fm.createDirectory(at: other, withIntermediateDirectories: false)
        try fm.createDirectory(at: output, withIntermediateDirectories: false)

        // Synthetic signatures plus different payload bytes. No user images.
        let png = [UInt8]([137, 80, 78, 71, 13, 10, 26, 10])
        let jpg: [UInt8] = [0xff, 0xd8, 0xff]
        let fixtures: [(String, [UInt8])] = [
            ("z.png", png), ("a.JPG", jpg), ("同名/z.png", png), ("b.jpeg", jpg),
            ("a.gif", Array("GIF89a".utf8)), ("b.bmp", [66, 77]),
            ("a.tif", [73, 73, 42, 0]), ("b.TIFF", [77, 77, 0, 42]),
            ("a.webp", Array("RIFF0000WEBP".utf8)),
            ("a.heic", [0, 0, 0, 20] + Array("ftypmif10000heic".utf8))
        ]
        var steps: [StepImage] = []
        var expected: [Data] = []
        for (index, fixture) in fixtures.enumerated() {
            let file = root.appendingPathComponent(fixture.0)
            let data = Data(fixture.1 + [UInt8(index)])
            try data.write(to: file)
            guard let image = StepImage(file) else { fatalError("Rejected \(fixture.0)") }
            precondition(image.id == file)
            steps.append(image)
            expected.append(data)
        }
        let first = steps[0]

        func reject(_ images: [StepImage], _ reason: StepExport.Failure) throws {
            do {
                _ = try StepExport.export(images, to: output)
                fatalError("Expected export failure")
            } catch let failure as StepExport.Failure { precondition(failure == reason) }
            let files = try fm.contentsOfDirectory(atPath: output.path)
            precondition(files.isEmpty, "Leaked a partial export")
        }
        try reject([], .selection)
        try reject([first, first], .selection)
        try reject(Array(repeating: first, count: 100), .selection)
        let bad = root.appendingPathComponent("fake.png")
        try Data(jpg).write(to: bad)
        precondition(StepImage(bad) == nil)
        let unsupported = root.appendingPathComponent("fake.pdf")
        try Data(png).write(to: unsupported)
        precondition(StepImage(unsupported) == nil)
        try fm.removeItem(at: bad)
        try fm.createSymbolicLink(at: bad, withDestinationURL: first.url)
        precondition(StepImage(bad) == nil)
        try fm.removeItem(at: bad)

        // Change a later source after the preview. No earlier copy should escape.
        try Data(png + [1]).write(to: bad)
        let stale = StepImage(bad)!
        let before = try fm.attributesOfItem(atPath: bad.path)[.modificationDate] as! Date
        try Data(png + [2]).write(to: bad, options: .atomic)
        try fm.setAttributes([.modificationDate: before], ofItemAtPath: bad.path)
        try reject([first, stale], .changed)
        let updated = StepImage(bad)!
        try Data(png + [3, 4]).write(to: bad)
        try reject([first, updated], .changed)
        let deleted = StepImage(bad)!
        try fm.removeItem(at: bad)
        try reject([first, deleted], .changed)
        try fm.createSymbolicLink(at: bad, withDestinationURL: first.url)
        try reject([first, deleted], .changed)

        let files = try StepExport.export(steps, to: output)
        let folder = files[0].deletingLastPathComponent()
        precondition(folder.deletingLastPathComponent() == output && folder.lastPathComponent.hasPrefix("ClipRail-"))
        precondition(files.map(\.lastPathComponent) ==
            ["01.png", "02.JPG", "03.png", "04.jpeg", "05.gif", "06.bmp", "07.tif", "08.TIFF", "09.webp", "10.heic"])
        for (index, file) in files.enumerated() {
            let copy = try Data(contentsOf: file)
            let source = try Data(contentsOf: steps[index].url)
            precondition(source == expected[index] && copy == source)
        }

        try Data("keep".utf8).write(to: files[0])
        let concurrent = try await withThrowingTaskGroup(of: URL.self) { group in
            for _ in 0..<8 {
                group.addTask { try StepExport.export([first], to: output)[0] }
            }
            var paths = Set<URL>()
            for try await path in group { paths.insert(path) }
            return paths
        }
        precondition(concurrent.count == 8)
        for file in concurrent {
            let bytes = try Data(contentsOf: file)
            precondition(bytes == expected[0])
        }
        let kept = try String(contentsOf: files[0], encoding: .utf8)
        let folders = try fm.contentsOfDirectory(atPath: output.path)
        precondition(kept == "keep" && folders.count == 9 && folders.allSatisfy { $0.hasPrefix("ClipRail-") })
        print("Step export passed: formats, ordering, unchanged bytes, stale selections, cleanup and concurrent publication.")
    }
}
