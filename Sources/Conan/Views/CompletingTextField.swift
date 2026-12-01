import AppKit
import SwiftUI
import ConanCore

/// A rounded text field that shows `completion` as grey ghost text after the
/// typed input while focused; Tab accepts it. Without a visible completion (or
/// with modifiers held, or the caret not at the end) Tab keeps its normal
/// focus-moving behaviour. Return still submits exactly what was typed.
struct CompletingTextField: View {
    let placeholder: String
    @Binding var text: String
    let completion: Completion?
    let onSubmit: () -> Void

    @FocusState private var isFocused: Bool
    @State private var tabAcceptor = TabAcceptor()

    /// Horizontal text inset of a `.roundedBorder` field.
    private static let textInset: CGFloat = 4

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.roundedBorder)
            .focused($isFocused)
            .onSubmit(onSubmit)
            .overlay(alignment: .leading) { ghost }
            .onAppear {
                tabAcceptor.install(text: $text)
                tabAcceptor.update(completion: completion, isFocused: isFocused)
            }
            .onDisappear { tabAcceptor.remove() }
            .onChange(of: completion) { tabAcceptor.update(completion: $0, isFocused: isFocused) }
            .onChange(of: isFocused) { tabAcceptor.update(completion: completion, isFocused: $0) }
    }

    @ViewBuilder private var ghost: some View {
        if isFocused, let completion {
            // Only draw (and let Tab accept) while the whole suggestion fits;
            // a scrolled field would misplace it.
            ViewThatFits(in: .horizontal) {
                (Text(text).foregroundColor(.clear) + Text(completion.remainder).foregroundColor(.secondary))
                    .lineLimit(1)
                    .fixedSize()
                    .padding(.horizontal, Self.textInset)
                    .frame(maxWidth: .infinity, alignment: .leading)
                Color.clear
                    .onAppear { tabAcceptor.isGhostHidden = true }
                    .onDisappear { tabAcceptor.isGhostHidden = false }
            }
            .allowsHitTesting(false)
        }
    }
}

/// Swallows a plain Tab keyDown aimed at its focused field while a ghost
/// completion is showing. Holds the latest state so the event monitor never
/// sees a stale copy of the view.
private final class TabAcceptor {
    private static let tabKeyCode: UInt16 = 48   // kVK_Tab
    private static let modifiers: NSEvent.ModifierFlags = [.shift, .control, .option, .command]

    var isGhostHidden = false
    private var monitor: Any?
    private var text: Binding<String>?
    private var completion: Completion?
    private var isFocused = false
    /// The window the field was focused in; Tabs in other windows pass through.
    private weak var window: NSWindow?

    deinit { remove() }

    func update(completion: Completion?, isFocused: Bool) {
        self.completion = completion
        if isFocused && !self.isFocused { window = NSApp.keyWindow }
        self.isFocused = isFocused
    }

    func install(text: Binding<String>) {
        self.text = text
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.shouldAccept(event), let completion = self.completion else { return event }
            self.text?.wrappedValue = completion.completed
            return nil
        }
    }

    func remove() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func shouldAccept(_ event: NSEvent) -> Bool {
        isFocused && completion != nil && !isGhostHidden
            && event.keyCode == Self.tabKeyCode
            && event.modifierFlags.intersection(Self.modifiers).isEmpty
            && event.window != nil && event.window === window
            && Self.isCaretAtEnd(in: event.window)
    }

    /// Completion assumes the caret sits after the text; elsewhere Tab passes through.
    private static func isCaretAtEnd(in window: NSWindow?) -> Bool {
        guard let editor = window?.firstResponder as? NSTextView else { return false }
        let range = editor.selectedRange()
        return range.length == 0 && range.location == (editor.string as NSString).length
    }
}
