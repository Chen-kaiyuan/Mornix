import SwiftUI

/// Reduce Motion (M6, DESIGN.md §8): the rule lives in this file.
///
/// The app owns exactly five animations — the confirm dialog's entrance and
/// its press state, the toggle's thumb, the toast's entrance and its timing.
/// With **Reduce Motion** on none of them may move or scale: a transition
/// keeps only its opacity, and a duration is halved. The system transitions
/// (`.sheet`, `.fullScreenCover`, the wheel `Picker`) belong to UIKit and
/// already honour the setting; they are not routed through here.
///
/// Each helper reads the setting through `MxReduceMotion` (below) and applies
/// the chosen value itself, so no call site repeats the rule:
///
///   - `mxTransition(_:reduced:)` — the transition of a view that is inserted
///     and removed (`.scale`/`.move` → `.opacity`);
///   - `mxAnimation(_:reduced:value:)` — the `Animation` a change is driven
///     with;
///   - `MxPressButtonStyle` — the press feedback (a `ButtonStyle` has no
///     environment of its own; its label view reads the setting).
private struct MxReduceMotionOverrideKey: EnvironmentKey {
    static let defaultValue: Bool? = nil
}

extension EnvironmentValues {
    /// Test seam over `accessibilityReduceMotion`; `nil` everywhere in the
    /// app, so the system setting is what is read. `\.accessibilityReduceMotion`
    /// itself is read-only in the environment and cannot be set by a test.
    var mxReduceMotionOverride: Bool? {
        get { self[MxReduceMotionOverrideKey.self] }
        set { self[MxReduceMotionOverrideKey.self] = newValue }
    }
}

/// Whether Reduce Motion is in effect: the system setting, or the test
/// override when one is set. The one reader; the modifiers below use it.
@propertyWrapper
struct MxReduceMotion: DynamicProperty {
    @Environment(\.mxReduceMotionOverride) private var override
    @Environment(\.accessibilityReduceMotion) private var system

    var wrappedValue: Bool { override ?? system }
}

extension View {
    /// `base` normally; `reduced` with Reduce Motion on.
    func mxTransition(_ base: AnyTransition, reduced: AnyTransition) -> some View {
        modifier(MxTransitionModifier(base: base, reduced: reduced))
    }

    /// The animation `change` is driven with: `base` normally, `reduced` with
    /// Reduce Motion on.
    func mxAnimation<V: Equatable>(_ base: Animation, reduced: Animation, value change: V) -> some View {
        modifier(MxAnimationModifier(base: base, reduced: reduced, value: change))
    }
}

/// `mxTransition(_:reduced:)`.
private struct MxTransitionModifier: ViewModifier {
    let base: AnyTransition
    let reduced: AnyTransition
    @MxReduceMotion private var reduceMotion

    func body(content: Content) -> some View {
        content.transition(reduceMotion ? reduced : base)
    }
}

/// `mxAnimation(_:reduced:value:)`.
private struct MxAnimationModifier<V: Equatable>: ViewModifier {
    let base: Animation
    let reduced: Animation
    let value: V
    @MxReduceMotion private var reduceMotion

    func body(content: Content) -> some View {
        content.animation(reduceMotion ? reduced : base, value: value)
    }
}

/// The label of a press-styled button, with the environment it needs: with
/// Reduce Motion on the press feedback is the opacity change alone and the
/// label keeps its size.
private struct MxPressLabel<Label: View>: View {
    let isPressed: Bool
    @ViewBuilder let label: () -> Label
    @MxReduceMotion private var reduceMotion

    var body: some View {
        label()
            .opacity(isPressed ? 0.72 : 1)
            .scaleEffect(isPressed && !reduceMotion ? 0.97 : 1)
            .animation(.easeOut(duration: 0.12), value: isPressed)
    }
}

/// Press state of the design's filled buttons: `opacity .72` + `scale(.97)`
/// (DESIGN.md §4.1), 120 ms. Disabled controls keep their size. With Reduce
/// Motion on, the scale is dropped and only the opacity changes.
struct MxPressButtonStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View {
        MxPressLabel(isPressed: configuration.isPressed) { configuration.label }
    }
}
