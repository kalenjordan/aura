import SwiftUI
import AppKit

struct EditorView: View {
    @ObservedObject var document: MarkdownDocument
    @ObservedObject var recentFiles: RecentFiles
    let mode: EditorMode
    let switchMode: () -> Void
    let chrome: WritingWindowChrome
    @AppStorage("editorFontSize") private var fontSize = 16.0

    var body: some View {
        ZStack {
            RichMarkdownEditor(
                text: $document.text,
                fontSize: fontSize,
                mode: mode,
                onCopyAll: copyMarkdown
            )

            if recentFiles.isPalettePresented {
                Color.black.opacity(0.001)
                    .ignoresSafeArea()
                    .onTapGesture { recentFiles.cancelSwitcher() }

                RecentFilesPalette(recentFiles: recentFiles)
                    .background(.regularMaterial, in: RoundedRectangle(cornerRadius: 12))
                    .overlay {
                        RoundedRectangle(cornerRadius: 12)
                            .stroke(.separator.opacity(0.5), lineWidth: 1)
                    }
                    .shadow(color: .black.opacity(0.22), radius: 24, y: 10)
            }
        }
            .frame(minWidth: 640, minHeight: 520)
            .background(Color(nsColor: mode.backgroundColor))
            .background(WritingChromeHost(chrome: chrome, mode: mode, title: displayName))
            .ignoresSafeArea(.container, edges: mode == .writing ? .top : [])
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
                        Button(mode.switchTitle, action: switchMode)
                        Divider()
                        Button("Clean Up Newlines", systemImage: "text.badge.checkmark") {
                            cleanUpNewlines()
                        }
                        Button("Copy Markdown", systemImage: "doc.on.doc") {
                            copyMarkdown()
                        }
                    } label: {
                        Label("Editor Actions", systemImage: "ellipsis.circle")
                    }
                    .help("Editor Actions")
                }
            }
            .onAppear {
                recentFiles.activeURL = document.fileURL
                recentFiles.openAction = { url in
                    document.open(url)
                    recentFiles.record(url)
                }
            }
            .onChange(of: document.fileURL) { _, newURL in
                recentFiles.activeURL = newURL
                recentFiles.record(newURL)
            }
    }

    private var displayName: String {
        document.fileURL?.lastPathComponent ?? "Untitled.md"
    }

    private func copyMarkdown() {
        let pasteboard = NSPasteboard.general
        pasteboard.clearContents()
        pasteboard.setString(document.text, forType: .string)
    }

    private func cleanUpNewlines() {
        let normalizedLineEndings = document.text
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
        let lines = normalizedLineEndings.split(
            separator: "\n",
            omittingEmptySubsequences: false
        )
        var output: [Substring] = []
        var fenceMarker: String?

        for line in lines {
            let trimmed = line.drop(while: { $0 == " " || $0 == "\t" })
            let marker = trimmed.hasPrefix("```") ? "```" : trimmed.hasPrefix("~~~") ? "~~~" : nil

            if let activeFenceMarker = fenceMarker {
                output.append(line)
                if marker == activeFenceMarker {
                    fenceMarker = nil
                }
                continue
            }

            if let marker {
                fenceMarker = marker
                output.append(line)
            } else if !trimmed.isEmpty {
                output.append(line)
            }
        }

        document.text = output.joined(separator: "\n")
    }
}
