import Testing
import SwiftUI
@testable import Mornix

/// Reduce Motion (M6, brief §2.3): the setting changes how the app's five
/// animations *run*, never where they *end*. A UI test cannot read an
/// animation curve, so each test here renders the view with the setting on
/// and off and asserts the end states are pixel-identical.
///
/// `ImageRenderer` draws the final, settled layout — no in-between frame —
/// which is exactly the end state. `\.accessibilityReduceMotion` is read-only
/// in the environment, so the setting is set through the app's test seam
/// `\.mxReduceMotionOverride` (see `MxMotion.swift`), which is what the app's
/// modifiers read.
@Suite("Reduce Motion · end states")
struct ReduceMotionTests {

    /// A 1x rendering of `view`: its RGBA bytes and its size in pixels.
    @MainActor
    private func bitmap<V: View>(_ view: V, reduceMotion: Bool) -> (bytes: [UInt8], width: Int, height: Int) {
        let renderer = ImageRenderer(content: view.environment(\.mxReduceMotionOverride, reduceMotion))
        renderer.scale = 1
        guard let cg = renderer.uiImage?.cgImage else {
            Issue.record("the view did not render")
            return ([], 0, 0)
        }
        let w = cg.width, h = cg.height
        var buf = [UInt8](repeating: 0, count: w * h * 4)
        let ctx = CGContext(data: &buf, width: w, height: h, bitsPerComponent: 8, bytesPerRow: w * 4,
                            space: CGColorSpaceCreateDeviceRGB(),
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)
        ctx?.draw(cg, in: CGRect(x: 0, y: 0, width: w, height: h))
        return (buf, w, h)
    }

    /// Renders `view` with the setting off and on and asserts the two
    /// bitmaps are the same size and hold the same bytes.
    @MainActor
    private func assertSameEndState<V: View>(_ view: V, _ what: String) {
        let normal = bitmap(view, reduceMotion: false)
        let reduced = bitmap(view, reduceMotion: true)
        #expect(normal.width > 0 && normal.height > 0, "\(what): rendered nothing")
        #expect((normal.width, normal.height) == (reduced.width, reduced.height),
                "\(what): \(normal.width)×\(normal.height) normally, \(reduced.width)×\(reduced.height) with Reduce Motion")
        #expect(normal.bytes == reduced.bytes, "\(what): the end state differs with Reduce Motion on")
    }

    /// The toggle as the app draws it, on a page-coloured background.
    private func toggle(_ on: Bool) -> some View {
        MxToggle(isOn: .constant(on), accessibilityLabel: "Alarm")
            .padding(8)
            .background(Color.mxBackground)
    }

    @Test("the toggle ends identically, off and on")
    @MainActor
    func toggleEndState() {
        for on in [false, true] {
            assertSameEndState(toggle(on), "MxToggle isOn=\(on)")
        }
    }

    @Test("the confirm dialog ends visible and identically")
    @MainActor
    func confirmDialogEndState() {
        let dialog = MxConfirmDialog(titleKey: "confirm.delete.title",
                                     message: "Delete this alarm? This cannot be undone.",
                                     cancelKey: "confirm.cancel", confirmKey: "confirm.delete",
                                     style: .destructive, onConfirm: {}, onCancel: {})
            .frame(width: 375, height: 300)
            .background(Color.mxBackground)
            .environment(\.mx, MxEnvironmentValues(language: .en, hourCycle: .h12))
        assertSameEndState(dialog, "MxConfirmDialog")
    }

    @Test("the toast pill ends shown and identically")
    @MainActor
    func toastEndState() {
        let toast = MxToastView(text: "Alarm deleted")
            .padding(8)
            .background(Color.mxBackground)
            .environment(\.mx, MxEnvironmentValues(language: .en, hourCycle: .h12))
        assertSameEndState(toast, "MxToastView")
    }

    @Test("a press-styled button keeps its size and look at rest")
    @MainActor
    func pressButtonRestState() {
        let button = MxDialogButton(title: "Save", style: .primary, action: {})
            .frame(width: 160)
            .padding(8)
            .background(Color.mxBackground)
        assertSameEndState(button, "MxDialogButton")
    }

    /// The one place the *tree* differs: with Reduce Motion on a knob sits at
    /// each rest position and only the current one is drawn (normally one
    /// knob slides between them). The knob is white on the coloured track, so
    /// the centroid of the white pixels — its rest position — must be the
    /// same in both modes, off and on.
    @Test("the toggle's knob rests at the same place in both modes")
    @MainActor
    func knobRestPosition() {
        for on in [false, true] {
            let normal = bitmap(toggle(on), reduceMotion: false)
            let reduced = bitmap(toggle(on), reduceMotion: true)
            let a = Self.whiteCentroid(normal), b = Self.whiteCentroid(reduced)
            #expect(a != nil && b != nil, "isOn=\(on): no white knob found")
            if let a, let b {
                #expect(abs(a.0 - b.0) < 1 && abs(a.1 - b.1) < 1,
                        "isOn=\(on): the knob rests at \(a) normally and \(b) with Reduce Motion")
            }
        }
    }

    /// Centroid of the (nearly) pure white pixels of a bitmap.
    private static func whiteCentroid(_ image: (bytes: [UInt8], width: Int, height: Int)) -> (Double, Double)? {
        var sx = 0.0, sy = 0.0, n = 0
        for y in 0..<image.height {
            for x in 0..<image.width {
                let i = (y * image.width + x) * 4
                if image.bytes[i] > 250 && image.bytes[i + 1] > 250 && image.bytes[i + 2] > 250 {
                    sx += Double(x); sy += Double(y); n += 1
                }
            }
        }
        guard n > 0 else { return nil }
        return (sx / Double(n), sy / Double(n))
    }
}
