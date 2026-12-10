import SwiftUI
import UniformTypeIdentifiers

@main
struct AuraApp: App {
    @Environment(\.scenePhase) private var scenePhase
    @AppStorage("editorMode") private var editorMode = EditorMode.writing
    @StateObject private var chrome = WritingWindowChrome()
    @StateObject private var document = MarkdownDocument()
    @StateObject private var recentFiles = RecentFiles()

    var body: some Scene {
        Window("Aura", id: "editor") {
            EditorView(
                document: document,
                recentFiles: recentFiles,
                mode: editorMode,
                switchMode: switchEditorMode,
                chrome: chrome
            )
                .onOpenURL { open($0) }
                .onAppear {
                    guard document.fileURL == nil else { return }
                    if document.shouldRestoreUntitledDraft {
                        return
                    } else if let restored = document.restoredFileURL {
                        open(restored)
                    } else if let latest = recentFiles.urls.first {
                        open(latest)
                    }
                }
                .onChange(of: scenePhase) { _, newPhase in
                    if newPhase != .active {
                        document.flushAutosave()
                    }
                }
        }
        .defaultSize(width: 920, height: 720)
        .windowToolbarStyle(.unifiedCompact)
        .commands {
            CommandGroup(replacing: .newItem) {
                Button("New") { document.newFile() }
                    .keyboardShortcut("n", modifiers: .command)
                Button("Open…") { document.chooseAndOpen() }
                    .keyboardShortcut("o", modifiers: .command)
            }
            CommandGroup(replacing: .saveItem) {
                Button("Save") { document.save() }
                    .keyboardShortcut("s", modifiers: .command)
                Button("Save As…") { document.saveAs() }
                    .keyboardShortcut("s", modifiers: [.command, .shift])
            }
            CommandGroup(after: .saveItem) {
                Button("Close File") { document.closeFile() }
                    .keyboardShortcut("w", modifiers: .command)
                    .disabled(document.fileURL == nil)
            }
            CommandMenu("Mode") {
                Button("Switch Editor Mode", action: switchEditorMode)
                .keyboardShortcut("m", modifiers: [.command, .shift])

                Button("Toggle Writing Controls") {
                    chrome.toggleKeyboardReveal()
                }
                .keyboardShortcut("t", modifiers: [.command, .option])
                .disabled(editorMode != .writing)
            }
            TextEditingCommands()
            TextFormattingCommands()
            RecentFileCommands(recentFiles: recentFiles)
        }

        Settings {
            SettingsView()
        }
    }

    private func switchEditorMode() {
        editorMode = editorMode.alternate
    }

    private func open(_ url: URL) {
        document.open(url)
        recentFiles.record(url)
    }
}

extension UTType {
    static var markdownDocument: UTType {
        UTType(filenameExtension: "md") ?? .plainText
    }
}
