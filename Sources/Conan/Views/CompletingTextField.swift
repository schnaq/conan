import AppKit
import SwiftUI
import ConanCore

/// A rounded text field that shows `completion` as grey ghost text after the
/// typed input while focused; Tab accepts it. Without a completion (or with
/// modifiers held) Tab keeps its normal focus-moving behaviour. Return still
/// submits exactly what was typed.
struct CompletingTextField: View {
    let placeholder: String
    @Binding var text: String
    let completion: Completion?
    let onSubmit: () -> Void

    @FocusState private var isFocused: Bool
    @State private var tab = TabAcceptor()

    /// Horizontal text inset of a `.roundedBorder` field.
    private static let textInset: CGFloat = 4

    var body: some View {
        TextField(placeholder, text: $text)
            .textFieldStyle(.roundedBorder)
            .focused($isFocused)
            .onSubmit(onSubmit)
            .overlay(alignment: .leading) { ghost }
            .onAppear {
                tab.install(text: $text)
                tab.update(completion: completion, isFocused: isFocused)
            }
            .onDisappear { tab.remove() }
            .onChange(of: completion) { tab.update(completion: $0, isFocused: isFocused) }
            .onChange(of: isFocused) { tab.update(completion: completion, isFocused: $0) }
    }

    @ViewBuilder private var ghost: some View {
        if isFocused, let completion {
            (Text(text).foregroundColor(.clear) + Text(completion.remainder).foregroundColor(.secondary))
                .lineLimit(1)
                .fixedSize()
                .padding(.leading, Self.textInset)
                .frame(maxWidth: .infinity, alignment: .leading)
                .clipped()
                .allowsHitTesting(false)
        }
    }
}

/// Swallows a plain Tab keyDown while its field is focused and has a
/// completion. Holds the latest state so the event monitor never sees a stale
/// copy of the view.
private final class TabAcceptor {
    private static let tabKeyCode: UInt16 = 48   // kVK_Tab
    private static let modifiers: NSEvent.ModifierFlags = [.shift, .control, .option, .command]

    private var monitor: Any?
    private var text: Binding<String>?
    private var completion: Completion?
    private var isFocused = false

    func update(completion: Completion?, isFocused: Bool) {
        self.completion = completion
        self.isFocused = isFocused
    }

    func install(text: Binding<String>) {
        self.text = text
        guard monitor == nil else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self] event in
            guard let self, self.accepts(event), let completion = self.completion else { return event }
            self.text?.wrappedValue = completion.completed
            return nil
        }
    }

    func remove() {
        if let monitor { NSEvent.removeMonitor(monitor) }
        monitor = nil
    }

    private func accepts(_ event: NSEvent) -> Bool {
        isFocused && completion != nil
            && event.keyCode == Self.tabKeyCode
            && event.modifierFlags.intersection(Self.modifiers).isEmpty
    }
}
