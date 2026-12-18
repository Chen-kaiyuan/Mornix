import SwiftUI

/// The three-column time wheel of the alarm editor (brief §4.3, DESIGN.md
/// §4.3 "时间滚轮"): hours, minutes, and — in 12-hour mode — AM/PM.
///
/// Built from three side-by-side `Picker(.wheel)`s, never `DatePicker`: the
/// system picker's AM/PM column loops, the design's does not (DESIGN.md §8).
/// 12h: hours 1…12 plus an AM/PM column. 24h: hours 0…23, no period column.
struct MxTimeWheel: View {
    @Binding var hour: Int
    @Binding var minute: Int
    let cycle: HourCycle

    @Environment(\.mx.language) private var language

    /// Row height of the wheel (DESIGN.md §4.3).
    static let rowHeight: CGFloat = 40
    /// Five rows are visible.
    static let visibleRows = 5

    var body: some View {
        let hours = Self.hourOptions(cycle)
        let minutes = Array(0..<60)
        let periods = TimeFormat.periodOptions(locale: language.locale)
        HStack(spacing: MxSpacing.sp1) {
            Picker(wheelLabel("wheel.hour"), selection: hourSelection) {
                ForEach(hours, id: \.self) { h in
                    Text(verbatim: Self.hourLabel(h, cycle: cycle)).font(.mxWheel)
                }
            }
            .pickerStyle(.wheel)
            .frame(width: 72, height: Self.rowHeight * CGFloat(Self.visibleRows))
            .accessibilityIdentifier("mx.editor.wheel.hour")
            .clipped()

            Picker(wheelLabel("wheel.minute"), selection: $minute) {
                ForEach(minutes, id: \.self) { m in
                    Text(verbatim: String(format: "%02d", m)).font(.mxWheel)
                }
            }
            .pickerStyle(.wheel)
            .frame(width: 72, height: Self.rowHeight * CGFloat(Self.visibleRows))
            .accessibilityIdentifier("mx.editor.wheel.minute")
            .clipped()

            if cycle == .h12 {
                Picker(wheelLabel("wheel.period"), selection: period) {
                    // AM/PM does not loop (DESIGN.md §8): the two rows are a
                    // plain, non-wrapping list.
                    ForEach(periods, id: \.self) { name in
                        Text(verbatim: name).font(.system(size: 22, weight: .medium))
                    }
                }
                .pickerStyle(.wheel)
                .frame(width: 64, height: Self.rowHeight * CGFloat(Self.visibleRows))
                .accessibilityIdentifier("mx.editor.wheel.period")
                .clipped()
            }
        }
        .frame(maxWidth: .infinity)
    }

    private func wheelLabel(_ key: String) -> String {
        language.string(key, in: .main)
    }

    /// 12h: 1…12. 24h: 0…23.
    private static func hourOptions(_ cycle: HourCycle) -> [Int] {
        cycle == .h12 ? Array(1...12) : Array(0..<24)
    }

    /// 12h shows `1`…`12`; 24h shows `00`…`23`.
    private static func hourLabel(_ hour: Int, cycle: HourCycle) -> String {
        cycle == .h12 ? String(hour) : String(format: "%02d", hour)
    }

    /// The hour column. In 12-hour mode it shows 1…12, so the stored 0–23
    /// hour is mapped both ways: midnight and noon both read "12", and
    /// picking a number keeps the half of the day the AM/PM column shows.
    private var hourSelection: Binding<Int> {
        Binding(
            get: { cycle == .h12 ? (hour % 12 == 0 ? 12 : hour % 12) : hour },
            set: { value in
                if cycle == .h12 {
                    let half = hour < 12 ? 0 : 12
                    hour = half + value % 12
                } else {
                    hour = value
                }
            }
        )
    }

    /// The AM/PM column bound to the hour's half of the day. In 24h mode the
    /// period column is gone, so the binding is never written.
    private var period: Binding<String> {
        let names = TimeFormat.periodOptions(locale: language.locale)
        return Binding(
            get: { hour < 12 ? names[0] : names[1] },
            set: { value in hour = (value == names[0] ? 0 : 12) + hour % 12 }
        )
    }
}
