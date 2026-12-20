import SwiftUI

/// One city row (DESIGN.md §4.2 "城市行", §9.2 item 3, brief §4.3): the city
/// and its "country · day" on the left; the time with the offset right under
/// it, right-aligned; and the delete button at the far right, beyond the
/// time column.
///
/// The description line is always just "country · day" — the offset lives
/// under the time, where the 12-hour time column's extra width cannot
/// squeeze it out (the prototype's `renderWorld` comment).
struct CityRowView: View {
    let row: WorldClockLogic.Row
    let onDelete: () -> Void

    @Environment(\.mx) private var env

    var body: some View {
        HStack(alignment: .center, spacing: MxSpacing.sp3) {
            VStack(alignment: .leading, spacing: 2) {
                // A name may wrap to a second line (allowed by the user on
                // 2026-12-20; until then it was one line and the one name
                // wider than the text column — 布宜诺斯艾利斯, Chinese 12h —
                // was cut with an ellipsis). The one row where it happens
                // is 5pt taller than a one-line row (84.5 against 79.5: two
                // lines of this type are taller than the time column), an
                // exception to the equal row heights of AGENT-GUIDE M3
                // (`WorldClockTests.longNameWrapsOntoASecondLine`).
                // `fixedSize(horizontal: false, vertical: true)` is what
                // makes SwiftUI wrap rather than truncate inside an HStack.
                //
                // Only a name that has somewhere to break (`nameWraps`): a
                // text breaks between any two CJK characters before it
                // shrinks, so two lines of a short ideographic name is one
                // character each — 北京 as 北 / 京 wherever the column is
                // narrower than the name (measured on the 18 Pro, zh 12h,
                // `.accessibility1`). Such a name stays one line and shrinks
                // instead (`minimumScaleFactor`), as every name did before.
                // At an enlarged text size two lines are still not enough for
                // the longer names, so the name shrinks to fit rather than
                // ending in an ellipsis: measured at `.accessibility1`,
                // "Beijing" read "Beiji…" on the SE.
                Text(verbatim: row.city.name(in: env.language))
                    .mxScaledType("body-strong")
                    .foregroundStyle(Color.mxInk)
                    .lineLimit(Self.nameWraps(row.city.name(in: env.language)) ? 2 : 1)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("mx.clock.cityName")
                // "country · day". Two lines, not one: on the 375pt phone a
                // few English rows (Dubai's "United Arab Emirates · …",
                // Auckland's "New Zealand · …") are wider than the text
                // column, and a one-line text there was cut with an
                // ellipsis. Wrapping costs no height — the time column is
                // taller than two lines of this type
                // (`WorldClockTests.wrappingDoesNotChangeTheRowHeight`).
                // `fixedSize(horizontal: false, vertical: true)` is what
                // makes SwiftUI wrap rather than truncate inside an HStack.
                // At an enlarged text size two lines are not enough for the
                // longer rows ("United Kingdom · Today" read "United Kingdom
                // · …" at `.accessibility1`), so the text shrinks to fit the
                // same two lines instead of being cut.
                //
                // The separator is bound to the country with a no-break
                // space (U+00A0), so a wrap can only happen after the "·" —
                // never before it, which put "· Today" alone on the second
                // line of Dubai's and Auckland's rows (M3 report §6.6). The
                // space after the "·" stays a breaking one: "United Arab
                // Emirates ·" / "Today" is the break the M3 report prescribes.
                Text(verbatim: CityRowView.description(row.city, day: row.dayText, in: env.language))
                    .mxScaledType("micro-ink3")
                    .foregroundStyle(Color.mxInk3)
                    .lineLimit(2)
                    .minimumScaleFactor(0.7)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("mx.clock.cityMeta")
            }
            Spacer(minLength: MxSpacing.sp3)

            VStack(alignment: .trailing, spacing: 2) {
                // Rule 1: `display-city` follows the text size up to the cap.
                MxCappedDynamicType(cap: .mxDisplayCap) {
                    MxTimeText(hour: row.time.hour24, minute: row.time.minute, token: "display-city")
                        .foregroundStyle(Color.mxInk)
                        .accessibilityIdentifier("mx.clock.cityTime")
                }
                Text(verbatim: row.offset)
                    .mxScaledType("micro-ink3")
                    .foregroundStyle(Color.mxInk3)
                    .accessibilityIdentifier("mx.clock.cityOffset")
            }
            .fixedSize()

            CityDeleteButton(cityName: row.city.name(in: env.language), onDelete: onDelete)
        }
        .padding(.vertical, MxSpacing.sp5)
        .padding(.leading, MxSpacing.sp6)
        // 44pt hit area whose visual 20pt "×" ends 4pt inside the card's
        // 16pt padding: 16 − (44 − 20) / 2 = 4.
        .padding(.trailing, 4)
        .background(Color.mxSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
    }

    /// The description line of a row, "country · day", with the separator
    /// bound to the country: `country\u{00A0}· day`. A line can break after
    /// the "·" but not before it (see the note above).
    static func description(_ city: City, day: String, in language: MxAppLanguage) -> String {
        "\(city.country(in: language))\u{00A0}· \(day)"
    }

    /// Whether a city name may take a second line: only where the break
    /// falls between words or leaves at least a two-character first line.
    /// A name with a space breaks there ("San Francisco", "Buenos Aires");
    /// a run of three or more ideographs breaks between characters
    /// (布宜诺斯艾利斯). Everything else — two ideographs (北京), one word
    /// ("Kathmandu") — stays one line and shrinks to fit
    /// (`CityRowView.nameWraps` cases in `WorldClockTests`;
    /// `shortIdeographicNameStaysOnOneLine`).
    static nonisolated func nameWraps(_ name: String) -> Bool {
        if name.contains(" ") { return true }
        let scalars = Array(name.unicodeScalars)
        return scalars.count >= 3 && scalars.allSatisfy { $0.properties.isIdeographic }
    }
}

/// The delete button of a city row: a 20×20 "×" with a 44×44 hit area
/// (DESIGN.md §8). Its accessible name is "删除 北京 / Remove Beijing".
struct CityDeleteButton: View {
    let cityName: String
    let onDelete: () -> Void

    @Environment(\.mx) private var env

    var body: some View {
        Button(action: onDelete) {
            Image(systemName: "xmark")
                .font(.system(size: 13, weight: .medium))
                .foregroundStyle(Color.mxInk3)
                .frame(width: 20, height: 20)
                .frame(width: 44, height: 44)
                .contentShape(Rectangle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityLabel(String(format: MxText(env).string("clock.remove"), cityName))
        .accessibilityIdentifier("mx.clock.remove")
    }
}
