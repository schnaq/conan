import SwiftUI
import ConanCore

/// Lists the global shortcuts with a recorder field each, laid out like
/// System Settings → Keyboard → Keyboard Shortcuts.
struct ShortcutsSettingsView: View {
    @EnvironmentObject private var recording: ShortcutRecording

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            // A GroupBox, not a grouped Form: a Form scrolls and so has no
            // natural height to size the window by.
            GroupBox {
                VStack(spacing: 0) {
                    ForEach(Array(ShortcutAction.allCases.enumerated()), id: \.element) { index, action in
                        if index > 0 { Divider() }
                        row(action)
                    }
                }
            }
            Text("Click a shortcut, then press the new keys. Esc cancels, Delete turns the shortcut off. Shortcuts work from any app.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            HStack {
                Spacer()
                Button("Restore Defaults") { recording.restoreDefaults() }
            }
        }
        .padding(20)
        .frame(width: 440)
    }

    private func row(_ action: ShortcutAction) -> some View {
        HStack(alignment: .firstTextBaseline) {
            VStack(alignment: .leading, spacing: 2) {
                Text(action.title)
                if let problem = recording.problems[action] {
                    Text(problem)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .fixedSize(horizontal: false, vertical: true)
                }
            }
            Spacer()
            ShortcutRecorder(action: action)
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 8)
    }
}

/// A shortcut field: shows the shortcut, records a new one on click, and has
/// a clear button, like the recorders in System Settings and other Mac apps.
struct ShortcutRecorder: View {
    let action: ShortcutAction
    @EnvironmentObject private var center: ShortcutCenter
    @EnvironmentObject private var recording: ShortcutRecording

    private static let size = CGSize(width: 150, height: 24)

    private var isRecording: Bool { recording.active == action }
    private var label: String? { center.label(for: action) }

    var body: some View {
        HStack(spacing: 4) {
            Text(text)
                .foregroundStyle(isRecording || label == nil ? .secondary : .primary)
                .frame(maxWidth: .infinity)
            if label != nil && !isRecording {
                Button { recording.clear(action) } label: {
                    Image(systemName: "xmark.circle.fill")
                }
                .buttonStyle(.plain)
                .foregroundStyle(.tertiary)
                .help("Turn this shortcut off")
            }
        }
        .padding(.horizontal, 8)
        .frame(width: Self.size.width, height: Self.size.height)
        .background(RoundedRectangle(cornerRadius: 6).fill(Color(nsColor: .textBackgroundColor)))
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(isRecording ? Color.accentColor : Color(nsColor: .separatorColor),
                              lineWidth: isRecording ? 2 : 1)
        )
        .contentShape(Rectangle())
        .onTapGesture { recording.start(action) }
        .help(isRecording ? "Press the new shortcut · Esc cancels · Delete turns it off" : "Click to record a new shortcut")
        .accessibilityElement(children: .combine)
        .accessibilityLabel("\(action.title) shortcut")
        .accessibilityValue(label ?? "Off")
        .accessibilityAddTraits(.isButton)
    }

    private var text: String {
        guard isRecording else { return label ?? "Record Shortcut" }
        return recording.held.isEmpty ? "Type Shortcut" : recording.held.symbols
    }
}
