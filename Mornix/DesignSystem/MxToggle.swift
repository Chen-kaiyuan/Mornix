import SwiftUI

/// The design's switch (DESIGN.md §4.3, §8; prototype `.toggle`).
///
/// Drawn in SwiftUI rather than the system `Toggle`: the system control's
/// hit area is its 51×31 track, and SwiftUI offers no way to enlarge it, so
/// it cannot meet the 51×44 touch target DESIGN.md §8 requires. A tap
/// anywhere in the 51×44 frame flips this one.
///
/// Geometry, from the prototype: track 51×31 with radius 16, centred in a
/// 44pt-tall frame; knob 27pt, 2pt from the trailing edge when off and 2pt
/// from the leading edge when on; 220 ms, `cubic-bezier(.32, .72, 0, 1)`.
struct MxToggle: View {
    @Binding var isOn: Bool
    /// Read by assistive technology. Callers pass the row's label.
    var accessibilityLabel: String = ""

    @Environment(\.colorScheme) private var colorScheme

    static let width: CGFloat = 51
    static let height: CGFloat = 44
    static let trackHeight: CGFloat = 31
    static let knobSize: CGFloat = 27

    var body: some View {
        Button(action: { isOn.toggle() }) {
            track
                .frame(width: Self.width, height: Self.height)
                .contentShape(Rectangle())
        }
        .buttonStyle(.plain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(isOn ? "1" : "0")
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }

    private var track: some View {
        Capsule()
            .fill(isOn ? Color.mxAccent : Color.mxSurface2)
            .frame(width: Self.width, height: Self.trackHeight)
            .overlay(alignment: isOn ? .trailing : .leading) {
                Circle()
                    .fill(Color.white)
                    .frame(width: Self.knobSize, height: Self.knobSize)
                    .padding(2)
                    .shadow(color: .black.opacity(0.15), radius: 8, y: 3)
                    .shadow(color: .black.opacity(0.16), radius: 1, y: 1)
            }
            .animation(.timingCurve(0.32, 0.72, 0, 1, duration: 0.22), value: isOn)
    }
}
