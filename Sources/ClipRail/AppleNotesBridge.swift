import AppKit

/// All strings from Notes are data, never executable script or paths.
struct AppleNotesEvents {
    typealias Descriptor = NSAppleEventDescriptor

    enum Request {
        case selection
        case refresh(id: String, modified: Date?)
        case show(id: String)

        var interactive: Bool {
            if case .refresh = self { return false }
            return true
        }
    }

    struct Preview: Equatable {
        let id: String
        let text: String
        let modified: Date?
    }

    enum Failure: Error {
        case selection, protected, denied, missing, unavailable, storage

        var message: String {
            switch self {
            case .selection:
                return notesText("Select just one note in Apple Notes, then choose Link Apple Note again.",
                                 "请在苹果备忘录中只选中一条笔记，再次点“关联苹果备忘录”。")
            case .protected:
                return notesText("ClipRail cannot preview password-protected notes. Choose an unprotected note.",
                                 "ClipRail 不读取受密码保护的笔记。请另选一条未加密的笔记。")
            case .denied:
                return notesText("Allow ClipRail to access Notes in System Settings → Privacy & Security → Automation.",
                                 "请到“系统设置 → 隐私与安全性 → 自动化”，允许 ClipRail 访问“备忘录”。")
            case .missing:
                return notesText("This note is unavailable. Check the original in Notes or unlink the card.",
                                 "暂时找不到这条笔记。请在备忘录中检查原笔记，或解除关联。")
            case .storage:
                return notesText("ClipRail couldn't save the link. Check available storage space.",
                                 "ClipRail 无法保存关联，请检查磁盘剩余空间。")
            case .unavailable:
                return notesText("Open Apple Notes, wait for it to finish loading, then try again.",
                                 "请打开苹果备忘录，等笔记加载完成后再试。")
            }
        }

        static func from(_ status: Int) -> Self {
            switch status {
            case errAEEventNotPermitted, errAEEventWouldRequireUserConsent: return .denied
            case errAENoSuchObject: return .missing
            default: return .unavailable
            }
        }
    }

    // Inject both boundaries in tests. The target is an existing process,
    // so a background refresh cannot launch Notes or prompt for permission.
    var permission: (Descriptor, Bool) -> OSStatus = { target, ask in
        guard let address = target.aeDesc else { return OSStatus(procNotFound) }
        return AEDeterminePermissionToAutomateTarget(address, AEEventClass(kAECoreSuite),
                                                     AEEventID(kAEGetData), ask)
    }
    var send: (Descriptor) throws -> Descriptor = { event in
        do {
            return try event.sendEvent(options: [.waitForReply, .neverInteract, .dontRecord,
                .init(rawValue: UInt(kAEDoNotPromptForUserConsent))], timeout: 4)
        } catch {
            throw Failure.from((error as NSError).code)
        }
    }

    /// Codes from /System/Applications/Notes.app/Contents/Resources/Notes.sdef.
    /// In particular Notes uses "seln" instead of the standard "sele".
    static func code(_ text: String) -> OSType {
        text.utf8.reduce(0) { ($0 << 8) | OSType($1) }
    }

    private func specifier(_ kind: OSType, form: OSType, key: Descriptor,
                           in container: Descriptor = .null()) throws -> Descriptor {
        let spec = Descriptor.record()
        spec.setDescriptor(.init(typeCode: kind), forKeyword: AEKeyword(keyAEDesiredClass))
        spec.setDescriptor(.init(enumCode: form), forKeyword: AEKeyword(keyAEKeyForm))
        spec.setDescriptor(key, forKeyword: AEKeyword(keyAEKeyData))
        spec.setDescriptor(container, forKeyword: AEKeyword(keyAEContainer))
        guard let object = spec.coerce(toDescriptorType: DescType(typeObjectSpecifier)) else {
            throw Failure.unavailable
        }
        return object
    }

    func perform(_ request: Request, pid: pid_t, cancelled: () -> Bool) throws -> Preview? {
        let target = Descriptor(processIdentifier: pid)
        guard !cancelled() else { throw CancellationError() }
        let status = permission(target, request.interactive)
        guard status == noErr else { throw Failure.from(Int(status)) }

        func event(_ suite: OSType, _ command: OSType, _ object: Descriptor) throws -> Descriptor? {
            guard !cancelled() else { throw CancellationError() }
            let event = Descriptor(eventClass: suite, eventID: command, targetDescriptor: target,
                                   returnID: AEReturnID(kAutoGenerateReturnID), transactionID: AETransactionID(kAnyTransactionID))
            event.setParam(object, forKeyword: AEKeyword(keyDirectObject))
            let reply = try send(event)
            if let error = reply.paramDescriptor(forKeyword: AEKeyword(keyErrorNumber)), error.int32Value != 0 {
                throw Failure.from(Int(error.int32Value))
            }
            return reply.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))
        }

        func read(_ name: String, of object: Descriptor = .null()) throws -> Descriptor {
            let property = try specifier(OSType(cProperty), form: OSType(formPropertyID),
                                         key: .init(typeCode: Self.code(name)), in: object)
            guard let result = try event(OSType(kAECoreSuite), OSType(kAEGetData), property) else {
                throw Failure.unavailable
            }
            return result
        }

        let id: String
        switch request {
        case .selection:
            let list = try read("seln")
            guard list.descriptorType == typeAEList, list.numberOfItems == 1,
                  let selected = list.atIndex(1), selected.descriptorType == typeObjectSpecifier,
                  let selectedID = try read("ID  ", of: selected).stringValue, !selectedID.isEmpty else {
                throw Failure.selection
            }
            id = selectedID
        case .refresh(let existing, _), .show(let existing):
            id = existing
        }

        // Bind by ID even for the first read. The user can change selection
        // while the permission prompt or any one of the events is in flight.
        let note = try specifier(Self.code("note"), form: OSType(formUniqueID), key: .init(string: id))
        if case .show = request {
            _ = try event(Self.code("note"), Self.code("show"), note)
            return nil
        }
        let lock = try read("pwpr", of: note)
        guard lock.descriptorType == typeBoolean || lock.descriptorType == typeFalse,
              !lock.booleanValue else { throw Failure.protected }
        let modified = try read("asmo", of: note).dateValue
        if case .refresh(_, let previous) = request, let modified, previous == modified { return nil }
        guard let text = try read("text", of: note).stringValue else { throw Failure.unavailable }
        return Preview(id: id, text: text, modified: modified)
    }
}

private func notesText(_ english: String, _ chinese: String) -> String {
    Bundle.main.preferredLocalizations.first?.hasPrefix("zh") == true ? chinese : english
}

/// The line persists file paths. Each path here holds only a fixed label,
/// never the title or body. Only the selected note's ID survives a restart.
@MainActor
final class AppleNotesBridge {
    typealias Failure = AppleNotesEvents.Failure
    typealias Preview = AppleNotesEvents.Preview

    var onLinked: (() -> Void)?
    private let line: Line
    private let defaults: UserDefaults
    private let events: AppleNotesEvents
    private let runningNotes: () -> pid_t?
    private let directory = LibraryFiles.support.appendingPathComponent("AppleNotes", isDirectory: true)
    private let key = "linkedAppleNoteIDs"
    private var links: [URL: String] = [:]
    private var previews: [URL: Preview] = [:]
    private var issues: [URL: Failure] = [:]
    private let queue = OperationQueue()
    private var pending: [URL: BlockOperation] = [:]
    private var timer: Timer?
    private var active = false

    init(line: Line, defaults: UserDefaults = .standard, events: AppleNotesEvents = .init(),
         runningNotes: @escaping () -> pid_t? = {
             NSRunningApplication.runningApplications(withBundleIdentifier: "com.apple.Notes").first?.processIdentifier
         }) {
        self.line = line
        self.defaults = defaults
        self.events = events
        self.runningNotes = runningNotes
        queue.maxConcurrentOperationCount = 1
        queue.qualityOfService = .utility
    }

    func start() {
        guard !active else { return }
        active = true
        line.onOpenLinkedFile = { [weak self] url in self?.open(url) ?? false }
        line.onUnlinkFile = { [weak self] url in self?.unlink(url) }
        Note.linkedPreview = { [weak self] url in self?.card(url) }
        Note.linkedText = { [weak self] url in self?.previews[url]?.text }

        let stored = defaults.dictionary(forKey: key) as? [String: String] ?? [:]
        for item in line.items where !item.falling {
            let url = item.url
            guard url.deletingLastPathComponent().standardizedFileURL.path == directory.standardizedFileURL.path,
                  url.pathExtension == "txt", UUID(uuidString: url.deletingPathExtension().lastPathComponent) != nil,
                  let id = stored[url.lastPathComponent], !id.isEmpty else { continue }
            links[url] = id
            redraw(url)
        }
        if links.count != stored.count { persist() }
        refresh()
        startTimerIfNeeded()
    }

    func stop() {
        active = false
        timer?.invalidate()
        timer = nil
        pending.values.forEach { $0.cancel() }
        pending.removeAll()
        line.onOpenLinkedFile = nil
        line.onUnlinkFile = nil
        Note.linkedPreview = nil
        Note.linkedText = nil
        links.keys.forEach { Note.forget($0) }
        previews.removeAll()
        issues.removeAll()
        links.removeAll()
    }

    /// Called only by the explicit menu item. No library or folder listing.
    func linkSelectedNote() {
        guard active, pending[directory] == nil else { return }
        guard let pid = runningNotes() else {
            alert(.selection)
            return
        }
        request(.selection, pid: pid, key: directory)
    }

    private func open(_ url: URL) -> Bool {
        guard let id = links[url] else { return false }
        if let pid = runningNotes() {
            request(.show(id: id), pid: pid, key: url)
        } else {
            // Only a user opening this card is allowed to relaunch Notes.
            Task { [weak self] in
                do {
                    let app = try await Self.launchNotes()
                    guard let self, self.active, self.links[url] == id else { return }
                    self.request(.show(id: id), pid: app.processIdentifier, key: url)
                } catch {
                    if self?.links[url] == id { self?.alert(.unavailable) }
                }
            }
        }
        return true
    }

    private static func launchNotes() async throws -> NSRunningApplication {
        let url = URL(fileURLWithPath: "/System/Applications/Notes.app")
        return try await NSWorkspace.shared.openApplication(at: url, configuration: .init())
    }

    private func startTimerIfNeeded() {
        guard !links.isEmpty, timer == nil else { return }
        timer = Timer.scheduledTimer(withTimeInterval: 8, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.refresh() }
        }
        timer?.tolerance = 1
    }

    func refresh() {
        guard active, !links.isEmpty else { return }
        let pid = runningNotes()
        for (url, id) in links where pending[url] == nil {
            guard let pid else {
                clearPreview(url, reason: .unavailable)
                continue
            }
            request(.refresh(id: id, modified: previews[url]?.modified), pid: pid, key: url)
        }
    }

    /// The key is either one live placeholder or the directory for a new link.
    /// Cancellation guards both queued events and late replies after unlink.
    private func request(_ request: AppleNotesEvents.Request, pid: pid_t, key url: URL) {
        pending[url]?.cancel()
        let operation = BlockOperation()
        operation.queuePriority = request.interactive ? .high : .normal
        pending[url] = operation
        operation.addExecutionBlock { [weak self, weak operation, events] in
            guard let operation else { return }
            let result = Result { try events.perform(request, pid: pid) { operation.isCancelled } }
            DispatchQueue.main.async {
                guard let self, self.active, !operation.isCancelled, self.pending[url] === operation else { return }
                self.pending[url] = nil
                do {
                    let preview = try result.get()
                    switch request {
                    case .selection:
                        if let preview { try self.attach(preview) }
                    case .refresh(let id, _):
                        if self.links[url] == id, let preview { self.update(url, preview: preview) }
                    case .show:
                        NSRunningApplication(processIdentifier: pid)?.activate()
                        self.refresh()
                    }
                } catch {
                    let failure = error as? Failure ?? .unavailable
                    if self.links[url] != nil { self.clearPreview(url, reason: failure) }
                    if request.interactive { self.alert(failure) }
                }
            }
        }
        queue.addOperation(operation)
    }

    private func attach(_ preview: Preview) throws {
        if let existing = links.first(where: { $0.value == preview.id })?.key {
            pending.removeValue(forKey: existing)?.cancel()
            update(existing, preview: preview)
        } else {
            let file = directory.appendingPathComponent(UUID().uuidString + ".txt")
            let fm = FileManager.default
            do {
                try fm.createDirectory(at: directory, withIntermediateDirectories: true,
                                       attributes: [.posixPermissions: 0o700])
                try Data("Apple Notes".utf8).write(to: file, options: .withoutOverwriting)
            } catch { throw Failure.storage }
            links[file] = preview.id
            previews[file] = preview
            guard line.linkOriginal(file) else {
                unlink(file)
                throw Failure.storage
            }
            persist()
            startTimerIfNeeded()
        }
        onLinked?()
    }

    private func persist() {
        defaults.set(Dictionary(uniqueKeysWithValues: links.map { ($0.key.lastPathComponent, $0.value) }),
                     forKey: key)
    }

    private func unlink(_ url: URL) {
        guard links.removeValue(forKey: url) != nil else { return }
        pending.removeValue(forKey: url)?.cancel()
        pending.removeValue(forKey: directory)?.cancel()
        if links.isEmpty {
            timer?.invalidate()
            timer = nil
        }
        previews[url] = nil
        issues[url] = nil
        Note.forget(url)
        persist()
        try? FileManager.default.removeItem(at: url)
    }

    private func update(_ url: URL, preview: Preview) {
        guard previews[url] != preview else { return }
        previews[url] = preview
        issues[url] = nil
        redraw(url)
    }

    private func clearPreview(_ url: URL, reason: Failure) {
        guard previews[url] != nil || issues[url] != reason else { return }
        previews[url] = nil
        issues[url] = reason
        redraw(url)
    }

    private func redraw(_ url: URL) {
        Note.forget(url)
        line.reloadThumbnail(for: url)
    }

    private func card(_ url: URL) -> Note? {
        guard links[url] != nil else { return nil }
        let fallback = notesText("Apple Notes", "苹果备忘录")
        guard let preview = previews[url] else {
            let status = issues[url]?.message ?? notesText("Updating…", "正在更新…")
            return Note(title: fallback, body: status, code: false, date: Date())
        }
        let parts = preview.text.prefix(4000).split(maxSplits: 1, whereSeparator: \.isNewline)
        return Note(title: parts.first.map(String.init) ?? fallback,
                    body: parts.count == 2 ? String(parts[1]) : "", code: false,
                    date: preview.modified ?? Date())
    }

    private func alert(_ failure: Failure) {
        let alert = NSAlert()
        alert.messageText = notesText("Link Apple Note", "关联苹果备忘录")
        alert.informativeText = failure.message
        let offerOpen = failure == .selection || failure == .unavailable
        if offerOpen { alert.addButton(withTitle: notesText("Open Notes", "打开备忘录")) }
        alert.addButton(withTitle: offerOpen ? notesText("Cancel", "取消") : notesText("OK", "好"))
        NSApp.activate()
        if alert.runModal() == .alertFirstButtonReturn, offerOpen {
            Task { _ = try? await Self.launchNotes() }
        }
    }
}
