// Run with swiftc -parse-as-library Sources/ClipRail/AppleNotesBridge.swift Tests/AppleNotes/main.swift -o /tmp/ClipRailNotesTests
// Stand-in line and cache. Neither Notes nor the user's library is touched.
import AppKit

enum LibraryFiles {
    static let support = FileManager.default.temporaryDirectory.appendingPathComponent(UUID().uuidString)
}
struct Note {
    var title: String
    var body: String
    var code: Bool
    var date: Date
    @MainActor static var linkedPreview: ((URL) -> Note?)?
    @MainActor static var linkedText: ((URL) -> String?)?
    @MainActor static func forget(_ url: URL) {}
}
@MainActor final class Line {
    struct Item { let url: URL; var falling = false }
    var items: [Item] = []
    var onOpenLinkedFile: ((URL) -> Bool)?
    var onUnlinkFile: ((URL) -> Void)?
    func linkOriginal(_ url: URL) -> Bool { items.append(Item(url: url)); return true }
    func reloadThumbnail(for url: URL) {}
}

final class MemoryDefaults: UserDefaults {
    var stored: [String: String] = [:]
    override func set(_ value: Any?, forKey defaultName: String) { stored = value as! [String: String] }
    override func dictionary(forKey defaultName: String) -> [String: Any]? { stored }
}

final class FakeNotes {
    typealias D = NSAppleEventDescriptor
    let id = "x-coredata://test/ICNote/p8"
    var body = "计划\nfirst draft"
    var modified = Date(timeIntervalSince1970: 1_600_000_000)
    var allowed = true
    var count = 1
    var locked = false
    var calls: [String] = []
    var prompts: [Bool] = []
    var events: AppleNotesEvents {
        AppleNotesEvents(permission: { [self] _, ask in
            prompts.append(ask)
            return allowed ? noErr : OSStatus(errAEEventNotPermitted)
        }, send: { [self] event in
            let code = AppleNotesEvents.code
            let subject = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))!
            let reply = D(eventClass: code("aevt"), eventID: code("ansr"), targetDescriptor: nil,
                          returnID: AEReturnID(kAutoGenerateReturnID), transactionID: 0)
            let getKey = AEKeyword(keyAEKeyData)
            if event.eventID == code("show") {
                precondition(event.eventClass == code("note"))
                precondition(subject.forKeyword(getKey)?.stringValue == id)
                calls.append("show")
                return reply
            }
            precondition(event.eventClass == code("core") && event.eventID == code("getd"))
            let property = subject.forKeyword(getKey)!.typeCodeValue
            let result: D
            switch property {
            case code("seln"):
                calls.append("seln")
                result = .list()
                let item = D.record().coerce(toDescriptorType: DescType(typeObjectSpecifier))!
                for _ in 0..<count { result.insert(item, at: 0) }
            case code("ID  "):
                calls.append("ID")
                result = .init(string: id)
            default:
                let note = subject.forKeyword(AEKeyword(keyAEContainer))!
                precondition(note.forKeyword(getKey)?.stringValue == id)
                precondition(note.forKeyword(AEKeyword(keyAEKeyForm))?.enumCodeValue == OSType(formUniqueID))
                switch property {
                case code("pwpr"): calls.append("locked"); result = .init(boolean: locked)
                case code("asmo"): calls.append("date"); result = .init(date: modified)
                case code("text"): calls.append("text"); result = .init(string: body)
                default: fatalError("Unexpected Apple event")
                }
            }
            reply.setParam(result, forKeyword: AEKeyword(keyDirectObject))
            return reply
        })
    }
}

@main
struct Tests {
    static func main() async throws {
        let fake = FakeNotes()
        let events = fake.events
        func expect(_ failure: AppleNotesEvents.Failure) {
            do {
                _ = try events.perform(.selection, pid: 0) { false }
                fatalError("Expected failure")
            } catch { precondition(error as? AppleNotesEvents.Failure == failure) }
        }
        fake.allowed = false
        expect(.denied)
        precondition(fake.calls.isEmpty)
        fake.allowed = true
        for count in [0, 2] {
            fake.count = count
            expect(.selection)
            precondition(fake.calls == ["seln"])
            fake.calls = []
        }
        fake.count = 1
        fake.locked = true
        expect(.protected)
        precondition(fake.calls == ["seln", "ID", "locked"])
        fake.calls = []
        fake.locked = false
        let preview = try events.perform(.selection, pid: 0) { false }
        precondition(preview?.text == fake.body && preview?.id == fake.id)
        fake.calls = []
        let unchanged = try events.perform(.refresh(id: fake.id, modified: preview?.modified), pid: 0) { false }
        precondition(unchanged == nil && fake.calls == ["locked", "date"] && fake.prompts.last == false)
        fake.calls = []
        _ = try events.perform(.show(id: fake.id), pid: 0) { false }
        precondition(fake.calls == ["show"])
        fake.calls = []
        do {
            _ = try events.perform(.refresh(id: fake.id, modified: nil), pid: 0) { !fake.calls.isEmpty }
            fatalError("Expected cancellation")
        } catch is CancellationError {}
        precondition(fake.calls == ["locked"])
        try await lifecycle()
        print("Apple Notes simulated events and link lifecycle passed.")
    }

    @MainActor static func until(_ ready: () -> Bool) async throws {
        for _ in 0..<200 {
            if ready() { return }
            try await Task.sleep(for: .milliseconds(10))
        }
        fatalError("Timed out waiting for simulated reply")
    }

    @MainActor static func lifecycle() async throws {
        defer { try? FileManager.default.removeItem(at: LibraryFiles.support) }
        let line = Line()
        let fake = FakeNotes()
        let defaults = MemoryDefaults()
        let bridge = AppleNotesBridge(line: line, defaults: defaults, events: fake.events, runningNotes: { 0 })
        bridge.start()
        precondition(fake.calls.isEmpty)
        var linked = 0
        bridge.onLinked = { linked += 1 }
        bridge.linkSelectedNote()
        try await until { linked == 1 }
        let url = line.items[0].url
        let disk = try String(contentsOf: url, encoding: .utf8)
        precondition(disk == "Apple Notes" && defaults.stored == [url.lastPathComponent: fake.id])
        precondition(Note.linkedPreview?(url)?.title == "计划")
        bridge.linkSelectedNote()
        try await until { linked == 2 }
        precondition(line.items.count == 1)
        fake.modified.addTimeInterval(5)
        fake.body = "计划\nsecond draft"
        bridge.refresh()
        try await until { Note.linkedPreview?(url)?.body == "second draft" }
        bridge.stop()
        precondition(Note.linkedText == nil && line.onUnlinkFile == nil)
        fake.calls = []
        bridge.start()
        try await until { Note.linkedText?(url) == fake.body }
        precondition(!fake.calls.contains("seln") && fake.prompts.last == false)
        fake.locked = true
        bridge.refresh()
        try await until { Note.linkedText?(url) == nil }
        fake.locked = false
        bridge.refresh()
        try await until { Note.linkedText?(url) != nil }
        fake.allowed = false
        bridge.refresh()
        try await until { Note.linkedText?(url) == nil }
        fake.allowed = true
        bridge.refresh()
        line.onUnlinkFile?(url)
        try await Task.sleep(for: .milliseconds(50))
        precondition(Note.linkedPreview?(url) == nil && !FileManager.default.fileExists(atPath: url.path))
        precondition(defaults.stored.isEmpty && line.onOpenLinkedFile?(url) == false)
        bridge.stop()
    }
}
