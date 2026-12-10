import SwiftUI
import AppKit

struct EditorView: View {
    @ObservedObject var document: MarkdownDocument
    @ObservedObject var recentFiles: RecentFiles
    @AppStorage("editorFontSize") private var fontSize = 16.0

    var body: some View {
        ZStack {
            VStack(spacing: 0) {
                RichMarkdownEditor(
                    text: $document.text,
                    fontSize: fontSize,
                    onCopyAll: copyMarkdown
                )
                .frame(maxHeight: .infinity)

                Text(wordCountLabel)
                    .font(.caption.monospacedDigit())
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .trailing)
                    .padding(.horizontal, 18)
                    .padding(.vertical, 8)
            }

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
            .background(Color(nsColor: .windowBackgroundColor))
            .navigationTitle(displayName)
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Menu {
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

    private var wordCountLabel: String {
        let count = document.text.split { $0.isWhitespace || $0.isNewline }.count
        return "\(count) \(count == 1 ? "word" : "words")"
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
