import AppKit
import SwiftUI

enum EditorMode: String {
    case writing
    case markdown

    static let writingFontSize: CGFloat = 22
    static let writingTitleFontSize: CGFloat = 35
    static let writingTitleSpacing: CGFloat = 16
    static let writingLineHeightMultiple: CGFloat = 1.6

    var alternate: Self {
        self == .writing ? .markdown : .writing
    }

    var switchTitle: String {
        self == .writing ? "Switch to Markdown" : "Switch to Writing"
    }

    var backgroundColor: NSColor {
        self == .writing ? Self.writingBackground : .windowBackgroundColor
    }

    var textColor: NSColor {
        self == .writing ? Self.writingText : .labelColor
    }

    private static let writingBackground = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.102, green: 0.098, blue: 0.090, alpha: 1)
            : NSColor(srgbRed: 245 / 255, green: 243 / 255, blue: 239 / 255, alpha: 1)
    }

    private static let writingText = NSColor(name: nil) { appearance in
        appearance.bestMatch(from: [.darkAqua, .aqua]) == .darkAqua
            ? NSColor(srgbRed: 0.91, green: 0.88, blue: 0.84, alpha: 1)
            : NSColor(srgbRed: 80 / 255, green: 80 / 255, blue: 80 / 255, alpha: 1)
    }
}

@MainActor
final class WritingWindowChrome: ObservableObject {
    weak var window: NSWindow?
    private var mode = EditorMode.markdown
    private var title = ""
    private var topHovered = false
    private var keyboardRevealed = false

    func update(window: NSWindow, mode: EditorMode, title: String) {
        if self.window !== window || self.mode != mode {
            self.window = window
            self.mode = mode
            keyboardRevealed = false
            topHovered = false
        }
        self.title = title
        apply()
    }

    func pointerMoved(to location: NSPoint?) {
        guard mode == .writing, let window else { return }
        let topRegion = NSRect(x: 0, y: window.frame.height - 48, width: window.frame.width, height: 48)
        let hovered = location.map(topRegion.contains) ?? false
        guard hovered != topHovered else { return }
        topHovered = hovered
        apply()
    }

    func toggleKeyboardReveal() {
        guard mode == .writing else { return }
        keyboardRevealed.toggle()
        apply()
    }

    private func apply() {
        guard let window else { return }
        let writing = mode == .writing
        let show = !writing || topHovered || keyboardRevealed
        window.titlebarAppearsTransparent = writing
        window.titlebarSeparatorStyle = writing ? .none : .automatic
        if window.title != title { window.title = title }
        window.titleVisibility = show ? .visible : .hidden
        if let toolbar = window.toolbar, toolbar.isVisible != show {
            toolbar.isVisible = show
        }
        for button in [NSWindow.ButtonType.closeButton, .miniaturizeButton, .zoomButton] {
            window.standardWindowButton(button)?.isHidden = !show
        }
    }
}

struct WritingChromeHost: NSViewRepresentable {
    let chrome: WritingWindowChrome
    let mode: EditorMode
    let title: String

    func makeNSView(context: Context) -> TrackingView {
        TrackingView()
    }

    func updateNSView(_ view: TrackingView, context: Context) {
        view.chrome = chrome
        view.mode = mode
        view.title = title
        view.updateChrome()
    }

    final class TrackingView: NSView {
        weak var chrome: WritingWindowChrome?
        var mode = EditorMode.markdown
        var title = ""
        private var pointerArea: NSTrackingArea?

        override func viewDidMoveToWindow() {
            super.viewDidMoveToWindow()
            updateChrome()
        }

        func updateChrome() {
            if let window {
                chrome?.update(window: window, mode: mode, title: title)
            }
        }

        override func updateTrackingAreas() {
            super.updateTrackingAreas()
            if let pointerArea {
                removeTrackingArea(pointerArea)
            }
            let area = NSTrackingArea(
                rect: .zero,
                options: [.activeInActiveApp, .inVisibleRect, .mouseEnteredAndExited, .mouseMoved],
                owner: self
            )
            addTrackingArea(area)
            pointerArea = area
        }

        override func mouseEntered(with event: NSEvent) {
            chrome?.pointerMoved(to: event.locationInWindow)
        }

        override func mouseMoved(with event: NSEvent) {
            chrome?.pointerMoved(to: event.locationInWindow)
        }

        override func mouseExited(with event: NSEvent) {
            // The pointer can leave the content area for the native toolbar.
            chrome?.pointerMoved(to: event.locationInWindow)
        }
    }
}
