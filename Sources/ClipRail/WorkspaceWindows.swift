import AppKit
import SwiftUI
import UniformTypeIdentifiers

/// Regular key windows, separate from the non-activating rail.
@MainActor
final class WorkspaceWindows: NSObject, NSWindowDelegate {
    private let line: Line
    private let added: () -> Void
    private var editor: NSWindow?
    private var steps: NSWindow?

    init(line: Line, added: @escaping () -> Void) {
        self.line = line
        self.added = added
    }

    private func show(_ window: NSWindow) {
        NSApp.activate(ignoringOtherApps: true)
        if window.isMiniaturized { window.deminiaturize(nil) }
        window.makeKeyAndOrderFront(nil)
    }

    private func window<V: View>(_ title: String, _ size: NSSize, content: V) -> NSWindow {
        let window = NSWindow(contentRect: NSRect(origin: .zero, size: size),
                              styleMask: [.titled, .closable, .miniaturizable, .resizable],
                              backing: .buffered, defer: false)
        window.title = title
        window.delegate = self
        window.isReleasedWhenClosed = false
        window.contentView = NSHostingView(rootView: content)
        window.setContentSize(size)
        window.center()
        return window
    }

    func windowWillClose(_ notification: Notification) {
        if let closing = notification.object as? NSWindow {
            if closing === editor { editor = nil }
            if closing === steps { steps = nil }
        }
    }

    func compose() {
        if let editor { show(editor); return }
        let view = QuickNoteView(save: { [weak self] text in
            guard let self, self.line.createNote(text) else { return false }
            self.editor?.close()
            self.added()
            return true
        }, cancel: { [weak self] in self?.editor?.close() })
        let panel = window(L("New note"), NSSize(width: 445, height: 300), content: view)
        editor = panel
        show(panel)
    }

    func shareSteps() {
        if let steps { show(steps); return }
        let images = line.items.filter { !$0.falling && !$0.isNotesMirror && !$0.isRecording && !isText($0.url) && !LinkedFiles.isPDF($0.url) }
        let view = StepsView(initial: images.map(\.url))
        let panel = window(L("Share in steps"), NSSize(width: 796, height: 510), content: view)
        steps = panel
        show(panel)
    }
}

private struct QuickNoteView: View {
    let save: (String) -> Bool
    let cancel: () -> Void
    @State private var text = ""
    @State private var failed = false
    @FocusState private var focus: Bool

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            Label(L("New note"), systemImage: "note.text").font(.headline)
            TextEditor(text: $text)
                .font(.body).scrollContentBackground(.hidden).padding(10)
                .background(.background, in: RoundedRectangle(cornerRadius: 10))
                .overlay(RoundedRectangle(cornerRadius: 10).stroke(.quaternary))
                .focused($focus)
                .accessibilityLabel(L("New note"))
                .onChange(of: text) { _, _ in failed = false }
            if failed { Text(L("Check disk space and keep the note under 1 MB.")).foregroundStyle(.red) }
            HStack {
                Text("⌘ ↩").font(.callout).foregroundStyle(.secondary)
                Spacer()
                Button(L("Cancel"), action: cancel).keyboardShortcut(.cancelAction)
                Button(L("Add to rail")) { failed = !save(text) }
                    .keyboardShortcut(.return, modifiers: .command)
                    .buttonStyle(.borderedProminent)
                    .disabled(text.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }.padding(20).frame(minWidth: 360, minHeight: 228)
            .onAppear { focus = true }
    }
}

private struct StepTile: Identifiable {
    var id: URL { image.url }
    let image: StepImage
    let thumbnail: NSImage
}

@MainActor private struct StepsView: View {
    let initial: [URL]
    @State private var tiles: [StepTile] = []
    @State private var order: [URL] = []
    @State private var exported: [URL] = []
    @State private var message = ""
    @State private var busy = false
    @State private var started = false

    var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack {
                VStack(alignment: .leading, spacing: 5) {
                    Text(L("Share in steps")).font(.title2.bold())
                    Text(L("Select images in order. Click again to remove a step.")).foregroundStyle(.secondary)
                }
                Spacer()
                Button { pick() } label: { Label(L("Add images…"), systemImage: "plus") }
            }
            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 150), spacing: 12)], spacing: 12) {
                    ForEach(tiles) { tile in tileView(tile) }
                }.padding(12)
            }
            .background(.background, in: RoundedRectangle(cornerRadius: 12))
            .overlay {
                if tiles.isEmpty && !busy {
                    ContentUnavailableView(L("Add local images to begin."), systemImage: "photo.stack")
                }
            }
            if !message.isEmpty { Text(message).font(.callout).foregroundStyle(.secondary) }
            HStack {
                if busy { ProgressView().controlSize(.small) }
                Button(L("Clear selection")) { order.removeAll(); clearResult() }.disabled(order.isEmpty)
                Spacer()
                if !exported.isEmpty {
                    Button(L("Show in Finder")) { NSWorkspace.shared.activateFileViewerSelecting(exported) }
                    Button(L("Copy files")) {
                        let pasteboard = NSPasteboard.general
                        pasteboard.clearContents()
                        message = pasteboard.writeObjects(exported as [NSURL]) ? L("Copied") : L("Could not copy files.")
                    }
                }
                Button(L("Export…") + "  \(order.count)", action: export)
                    .buttonStyle(.borderedProminent).disabled(order.isEmpty)
            }
        }
        .disabled(busy).padding(20).frame(minWidth: 610, minHeight: 365)
        .onAppear {
            if !started { started = true; add(initial) }
        }
    }

    private func tileView(_ tile: StepTile) -> some View {
        let step = order.firstIndex(of: tile.id)
        return Button {
            clearResult()
            if let step { order.remove(at: step) }
            else if order.count < 99 { order.append(tile.id) }
            else { message = L("Choose up to 99 images.") }
        } label: {
            VStack(spacing: 6) {
                Image(nsImage: tile.thumbnail).resizable().aspectRatio(contentMode: .fit)
                    .frame(maxWidth: .infinity).frame(height: 105)
                Text(tile.id.lastPathComponent).font(.caption).lineLimit(1).truncationMode(.middle)
            }.padding(8).background(.quaternary.opacity(0.4), in: RoundedRectangle(cornerRadius: 9))
                .overlay(RoundedRectangle(cornerRadius: 9).stroke(step == nil ? Color.clear : Color.accentColor, lineWidth: 2))
                .overlay(alignment: .topLeading) {
                    if let step {
                        Text(String(format: "%02d", step + 1)).monospacedDigit().bold().foregroundStyle(.white)
                            .padding(6).background(Color.accentColor, in: RoundedRectangle(cornerRadius: 6))
                    }
                }.contentShape(Rectangle())
        }.buttonStyle(.plain).accessibilityAddTraits(step == nil ? [] : .isSelected)
    }

    private func clearResult() {
        exported = []
        message = L("Numbered copies keep image metadata. Originals stay in place.")
    }

    private func pick() {
        let picker = NSOpenPanel()
        picker.allowsMultipleSelection = true
        picker.allowedContentTypes = [.image]
        if picker.runModal() == .OK { add(picker.urls) }
    }

    private func add(_ urls: [URL]) {
        clearResult()
        busy = true
        Task {
            for url in urls {
                let tile = await Task.detached(priority: .userInitiated) { () -> StepTile? in
                    guard let image = StepImage(url),
                          let thumb = makeThumbnail(url, maxPixels: 360) else { return nil }
                    return StepTile(image: image, thumbnail: thumb)
                }.value
                guard let tile else { message = L("Some images could not be read."); continue }
                if let index = tiles.firstIndex(where: { $0.id == tile.id }) {
                    order.removeAll { $0 == tile.id }
                    tiles[index] = tile
                } else { tiles.append(tile) }
            }
            busy = false
        }
    }

    private func export() {
        let picker = NSOpenPanel()
        picker.canChooseDirectories = true
        picker.canChooseFiles = false
        picker.canCreateDirectories = true
        picker.prompt = L("Export here")
        guard picker.runModal() == .OK, let parent = picker.url else { return }
        let selected = order.compactMap { id in tiles.first { $0.id == id }?.image }
        guard selected.count == order.count else { return }
        busy = true
        exported = []
        Task {
            defer { busy = false }
            do {
                let files = try await Task.detached(priority: .userInitiated) {
                    try StepExport.export(selected, to: parent)
                }.value
                exported = files
                message = L("Saved numbered copies.") + " " + (files.first?.deletingLastPathComponent().lastPathComponent ?? "")
            } catch let failure as StepExport.Failure {
                message = failure.localizedDescription
            } catch {
                message = L("Export failed. Re-add changed images and check folder permissions.")
            }
        }
    }
}
