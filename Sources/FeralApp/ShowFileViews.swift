#if canImport(SwiftUI) && os(macOS)
import AppKit
import FeralScene
import SwiftUI
import UniformTypeIdentifiers

/// File > Open Show… (⌘O), Save Show (⌘S) and Save Show As… (⇧⌘S). The engine reads and writes the
/// show file, so these pick paths on the engine's Mac: they are off when the app drives an engine on
/// another Mac.
struct ShowFileCommands: View {
    @ObservedObject var model: EngineModel

    var body: some View {
        Button("Open Show…") { ShowFilePanels.open(model) }
            .keyboardShortcut("o", modifiers: .command)
            .disabled(!ShowFilePanels.canPick(model))
        Divider()
        Button("Save Show") { model.save() }
            .keyboardShortcut("s", modifiers: .command)
            .disabled(model.state == nil)
        Button("Save Show As…") { ShowFilePanels.saveAs(model) }
            .keyboardShortcut("s", modifiers: [.command, .shift])
            .disabled(!ShowFilePanels.canPick(model))
    }
}

enum ShowFilePanels {
    /// The show file type (declared in the app's Info.plist as a package, so Finder shows it as one file).
    static var showType: UTType { UTType(filenameExtension: ShowFile.fileExtension, conformingTo: .package) ?? .package }

    static func canPick(_ model: EngineModel) -> Bool {
        model.state != nil && EngineService.isLocal(model.host)
    }

    /// The folder the current show is in, where the panels start.
    private static func currentFolder(_ model: EngineModel) -> URL? {
        guard let path = model.status?.showPath, !path.isEmpty else { return nil }
        return URL(fileURLWithPath: path).deletingLastPathComponent()
    }

    static func saveAs(_ model: EngineModel) {
        let panel = NSSavePanel()
        panel.title = "Save Show As"
        panel.prompt = "Save"
        panel.message = "The show is saved as a new show file, and Feral plays that one from now on."
        panel.allowedContentTypes = [showType]
        panel.canCreateDirectories = true
        panel.isExtensionHidden = false
        panel.nameFieldStringValue = model.state?.show.name ?? "Show"
        panel.directoryURL = currentFolder(model)
        guard panel.runModal() == .OK, var url = panel.url else { return }
        if url.pathExtension != ShowFile.fileExtension { url.appendPathExtension(ShowFile.fileExtension) }
        model.saveAs(url)
    }

    static func open(_ model: EngineModel) {
        let panel = NSOpenPanel()
        panel.title = "Open Show"
        panel.prompt = "Open"
        panel.message = "Choose a Feral show (.feralshow)."
        panel.canChooseFiles = true
        // A .feralshow is a folder; if macOS has not learnt the type yet it shows as one, so let it be chosen.
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.treatsFilePackagesAsDirectories = false
        panel.directoryURL = currentFolder(model)
        guard panel.runModal() == .OK, let url = panel.url else { return }
        guard url.pathExtension == ShowFile.fileExtension else {
            model.lastError = "\(url.lastPathComponent) is not a Feral show. A show file's name ends in .\(ShowFile.fileExtension)."
            return
        }
        guard let unsaved = model.status?.unsaved, unsaved > 0 else {
            model.openShow(url, discardChanges: false)
            return
        }
        let alert = NSAlert()
        alert.messageText = "Save the changes to “\(model.state?.show.name ?? "the show")” first?"
        alert.informativeText = "It has \(unsaved) unsaved change\(unsaved == 1 ? "" : "s"). "
            + "If you don't save, they are lost when \(url.deletingPathExtension().lastPathComponent) opens."
        alert.addButton(withTitle: "Save")
        alert.addButton(withTitle: "Don't Save")
        alert.addButton(withTitle: "Cancel")
        switch alert.runModal() {
        case .alertFirstButtonReturn:
            model.save()
            model.openShow(url, discardChanges: false)
        case .alertSecondButtonReturn:
            model.openShow(url, discardChanges: true)
        default:
            return
        }
    }
}
#endif
