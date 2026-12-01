import SwiftUI

/// Publishes the current time once a second so live timers update everywhere
/// (menu-bar label + popover) without each view owning its own timer.
@MainActor
final class Ticker: ObservableObject {
    @Published var now: Date = Date()
    private var timer: Timer?

    init() {
        timer = Timer.scheduledTimer(withTimeInterval: 1, repeats: true) { [weak self] _ in
            Task { @MainActor in self?.now = Date() }
        }
    }
}

struct SectionHeader: View {
    let title: String
    init(_ title: String) { self.title = title }
    var body: some View {
        Text(title)
            .font(.caption)
            .foregroundStyle(.secondary)
    }
}

/// A full-width clickable row that highlights on hover, like a menu item.
struct HoverRow<Content: View>: View {
    static var horizontalPadding: CGFloat { 6 }
    /// Height of a two-line row, so one-line rows keep the same rhythm.
    static var minContentHeight: CGFloat { 29 }

    let action: () -> Void
    @ViewBuilder let content: Content
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 6) { content }
                .frame(minHeight: Self.minContentHeight)
                .padding(.vertical, 4)
                .padding(.horizontal, Self.horizontalPadding)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    Color.primary.opacity(isHovered ? 0.07 : 0),
                    in: RoundedRectangle(cornerRadius: 6)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
    }
}

enum AppInfo {
    /// App version from the bundle's Info.plist, e.g. "v0.1.0 (2)".
    /// Falls back to "dev" when running the bare binary (no bundle plist).
    static var version: String {
        let short = Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String
        let build = Bundle.main.object(forInfoDictionaryKey: "CFBundleVersion") as? String
        switch (short, build) {
        case let (short?, build?): return "v\(short) (\(build))"
        case let (short?, nil): return "v\(short)"
        default: return "dev"
        }
    }
}
