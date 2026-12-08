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

/// The small leading icon of a recent-project row (popover and quick-add bar).
struct RowIcon: View {
    let systemName: String

    var body: some View {
        Image(systemName: systemName)
            .font(.caption)
            .foregroundStyle(.secondary)
            .frame(width: 14)
    }
}

/// Shared geometry of the popover's list rows (clickable or not).
enum RowMetrics {
    static let horizontalPadding: CGFloat = 6
    static let verticalPadding: CGFloat = 4
    /// Height of a two-line row, so one-line rows keep the same rhythm.
    static let minContentHeight: CGFloat = 29
}

extension View {
    /// Row height and insets shared by `HoverRow` and static rows.
    func rowChrome() -> some View {
        frame(minHeight: RowMetrics.minContentHeight)
            .padding(.vertical, RowMetrics.verticalPadding)
            .padding(.horizontal, RowMetrics.horizontalPadding)
    }
}

/// A full-width clickable row that highlights on hover, like a menu item.
struct HoverRow<Content: View>: View {

    let action: () -> Void
    @ViewBuilder let content: Content
    @State private var isHovered = false

    var body: some View {
        Button {
            isHovered = false   // the row may vanish or the popover close under the pointer
            action()
        } label: {
            HStack(spacing: 6) { content }
                .rowChrome()
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    Color.primary.opacity(isHovered ? 0.07 : 0),
                    in: RoundedRectangle(cornerRadius: 6)
                )
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .onHover { isHovered = $0 }
        .onDisappear { isHovered = false }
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
