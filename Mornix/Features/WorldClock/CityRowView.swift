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
                Text(verbatim: row.city.name(in: env.language))
                    .mxType("body-strong")
                    .foregroundStyle(Color.mxInk)
                    .lineLimit(1)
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
                Text(verbatim: "\(row.city.country(in: env.language)) · \(row.dayText)")
                    .mxType("micro-ink3")
                    .foregroundStyle(Color.mxInk3)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("mx.clock.cityMeta")
            }
            Spacer(minLength: MxSpacing.sp3)

            VStack(alignment: .trailing, spacing: 2) {
                MxTimeText(hour: row.time.hour24, minute: row.time.minute, token: "display-city")
                    .foregroundStyle(Color.mxInk)
                    .accessibilityIdentifier("mx.clock.cityTime")
                Text(verbatim: row.offset)
                    .mxType("micro-ink3")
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
