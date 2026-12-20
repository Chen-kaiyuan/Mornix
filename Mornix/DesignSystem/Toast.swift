import SwiftUI
import Observation

/// The single host of transient messages (brief §4.5, DESIGN.md §4.6 "Toast").
///
/// One instance is created at the root and put in the environment; a view
/// shows a message with `toast.show(key)`. A new message replaces the one on
/// screen, and every message dismisses itself after 2.5 s.
@MainActor
@Observable
final class ToastCenter {
    /// A message on screen. `key` is a localisation key, so a toast already
    /// visible re-renders if the language changes.
    struct Message: Equatable, Identifiable, Sendable {
        let id = UUID()
        let key: String
    }

    private(set) var current: Message?
    private var task: Task<Void, Never>?

    /// How long a toast stays on screen (brief §4.5: 2.5 s).
    static let duration: Duration = .milliseconds(2500)

    /// Show `key`, replacing any toast already visible.
    func show(_ key: String) {
        task?.cancel()
        current = Message(key: key)
        task = Task { @MainActor [weak self] in
            try? await Task.sleep(for: Self.duration)
            guard !Task.isCancelled else { return }
            self?.current = nil
        }
    }

    /// Dismiss immediately (e.g. when a sheet is about to open).
    func dismiss() {
        task?.cancel()
        current = nil
    }

    /// The gap between a toast and the bottom stack (tab bar, ad banner).
    static let bottomOffset: CGFloat = MxSpacing.sp2
}

/// Shows the current toast above whatever `content` pins to the bottom of the
/// screen (the tab bar, then the ad banner), so it never covers a switch.
///
/// A `safeAreaInset` on the root content is what places it above that stack:
/// the inset is laid out outside the area the content has already reserved.
struct MxToastHost<Content: View>: View {
    @Environment(ToastCenter.self) private var toast
    @Environment(\.mx.language) private var language
    @ViewBuilder var content: () -> Content

    var body: some View {
        content()
            .safeAreaInset(edge: .bottom, spacing: 0) {
                if let message = toast.current {
                    MxToastView(text: language.string(message.key, in: .main))
                        .padding(.bottom, ToastCenter.bottomOffset)
                        .mxTransition(.move(edge: .bottom).combined(with: .opacity), reduced: .opacity)
                        .accessibilityIdentifier("mx.toast")
                }
            }
            .mxAnimation(.easeOut(duration: 0.2), reduced: .easeOut(duration: 0.1), value: toast.current)
    }
}

/// One toast pill: `MxInk` fill, `MxBackground` text 13/500, fully rounded.
struct MxToastView: View {
    let text: String

    var body: some View {
        Text(text)
            .mxScaledFont(size: 13, weight: .medium, monospacedDigit: true)
            .foregroundStyle(Color.mxBackground)
            .padding(.vertical, MxSpacing.sp3)
            .padding(.horizontal, MxSpacing.sp6 + 2)
            .background(Color.mxInk, in: Capsule())
            .shadow(color: .black.opacity(0.18), radius: 10, y: 6)
            .lineLimit(2)
            .multilineTextAlignment(.center)
            .frame(maxWidth: 320)
            .accessibilityElement(children: .combine)
            .accessibilityAddTraits(.isStaticText)
    }
}
