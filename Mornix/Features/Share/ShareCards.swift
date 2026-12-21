import SwiftUI

/// The brand line both share cards open with (DESIGN.md §4.5 "品牌字"):
/// `MORNIX` in `MxAccentInk`, 11pt semibold, tracking 2, top-left — in the
/// app's language since M9-B.
struct ShareCardBrand: View {
    @Environment(\.mx.language) private var language

    var body: some View {
        // The design's brand word is `MORNIX` (DESIGN.md §4.5). In English
        // it stays upper-case; the Chinese names have no case, so they are
        // shown as they are (M9-B).
        let name = language.string("app.name", in: .main)
        Text(verbatim: language == .en ? name.uppercased() : name)
            .font(.system(size: 11, weight: .semibold))
            .kerning(2)
            .foregroundStyle(Color.mxAccentInk)
            .accessibilityHidden(true)
    }
}

/// The world-clock card (brief §2): one row per city in the order the page
/// shows them — name over `country · day` on the left, time over offset on
/// the right. No delete button, nothing interactive.
///
/// A plain view that reads only `\.mx` and `\.colorScheme` from the
/// environment: it is rendered off-screen by `ShareCardKind.rendered` and shown
/// on screen by `SharePreviewSheet`, from the same view, so the preview is
/// the image.
struct ShareWorldClockCard: View {
    let rows: [WorldClockLogic.Row]

    @Environment(\.mx) private var env

    var body: some View {
        ShareCardFrame {
            ShareCardBrand()
            VStack(spacing: 0) {
                // A hairline *between* rows: `sp5` of air above it, so the
                // line sits in the gap and never touches the last row.
                ForEach(Array(rows.enumerated()), id: \.element.id) { index, row in
                    if index > 0 {
                        Rectangle().fill(Color.mxLine).frame(height: 0.5)
                            .padding(.vertical, MxSpacing.sp5)
                    }
                    ShareWorldClockRow(row: row, language: env.language)
                }
            }
            .padding(.top, MxSpacing.sp5)
        }
    }
}

/// One city of the world-clock card: the page row's two columns without
/// its delete button.
private struct ShareWorldClockRow: View {
    let row: WorldClockLogic.Row
    let language: MxAppLanguage

    var body: some View {
        HStack(alignment: .center, spacing: MxSpacing.sp4) {
            VStack(alignment: .leading, spacing: 2) {
                Text(verbatim: row.city.name(in: language))
                    .mxType("body-strong")
                    .foregroundStyle(Color.mxInk)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
                Text(verbatim: "\(row.city.country(in: language)) · \(row.dayText)")
                    .mxType("micro-ink3")
                    .foregroundStyle(Color.mxInk3)
                    .lineLimit(2)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: MxSpacing.sp4)
            VStack(alignment: .trailing, spacing: 2) {
                Text(verbatim: row.time.rendered)
                    .mxType("display-city")
                    .foregroundStyle(Color.mxInk)
                Text(verbatim: row.offset)
                    .mxType("micro-ink3")
                    .foregroundStyle(Color.mxInk3)
            }
            .fixedSize()
        }
        .accessibilityHidden(true)
    }
}

/// The stopwatch card (brief §2): the total in `display-clock` with its
/// hundredths in `MxAccentInk`, then `#` / `Lap` / `Total` columns. The
/// card grows with the list up to `ShareCardLaps.cap` rows.
struct ShareStopwatchCard: View {
    let total: Duration
    let laps: [Stopwatch.Lap]

    @Environment(\.mx) private var env

    private var text: MxText { MxText(env) }

    var body: some View {
        let parts = StopwatchFormat.parts(total)
        ShareCardFrame {
            ShareCardBrand()
            HStack(alignment: .firstTextBaseline, spacing: 0) {
                Text(verbatim: parts.main)
                    .mxType(parts.hasHours ? "display-clock-sm" : "display-clock")
                    .foregroundStyle(Color.mxInk)
                Text(verbatim: ".\(parts.hundredths)")
                    .mxType(parts.hasHours ? "display-clock-sm" : "display-clock")
                    .foregroundStyle(total > .zero ? Color.mxAccentInk : Color.mxInk)
            }
            .padding(.top, MxSpacing.sp5)
            .frame(maxWidth: .infinity, alignment: .leading)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel(Text(verbatim: parts.rendered))

            lapTable
                .padding(.top, MxSpacing.sp6)
        }
    }

    @ViewBuilder
    private var lapTable: some View {
        let rows = ShareCardLaps.rows(for: laps)
        if !rows.isEmpty {
            VStack(spacing: 0) {
                ShareStopwatchHeaderRow(
                    number: "#", lap: text.string("sw.lap"), total: text.string("sw.total"), language: env.language)
                ForEach(Array(rows.enumerated()), id: \.offset) { _, row in
                    ShareStopwatchLapRow(row: row, language: env.language)
                }
            }
        }
    }
}

/// The stopwatch card's column headings, `#` / `Lap` / `Total`.
private struct ShareStopwatchHeaderRow: View {
    let number: String
    let lap: String
    let total: String
    let language: MxAppLanguage

    var body: some View {
        shareLapCells(number, lap, total, colour: Color.mxInk3, token: "micro")
    }
}

/// One lap row of the stopwatch card, or the closing `… +N more`.
private struct ShareStopwatchLapRow: View {
    let row: ShareCardLaps.Row
    let language: MxAppLanguage

    var body: some View {
        switch row {
        case let .lap(number, split, total):
            shareLapCells("\(number)", StopwatchFormat.string(split), StopwatchFormat.string(total),
                          colour: Color.mxInk, token: "label")
        case let .more(count):
            HStack {
                Spacer(minLength: 0)
                Text(verbatim: ShareCardLaps.moreText(count: count, language: language))
                    .mxType("label")
                    .foregroundStyle(Color.mxInk3)
            }
            .padding(.vertical, MxSpacing.sp4)
        }
    }
}

/// Three cells — number, lap, total — on the card's 1px `MxLine` rule.
@MainActor
private func shareLapCells(_ number: String, _ lap: String, _ total: String,
                           colour: Color, token: String) -> some View {
    HStack(spacing: 0) {
        Text(verbatim: number)
            .mxType(token)
            .monospacedDigit()
            .foregroundStyle(colour)
            .frame(width: 44, alignment: .leading)
        Text(verbatim: lap)
            .mxType(token)
            .monospacedDigit()
            .foregroundStyle(colour)
            .frame(maxWidth: .infinity, alignment: .trailing)
        Text(verbatim: total)
            .mxType(token)
            .monospacedDigit()
            .foregroundStyle(colour)
            .frame(maxWidth: .infinity, alignment: .trailing)
    }
    .padding(.vertical, MxSpacing.sp4)
    .padding(.horizontal, MxSpacing.sp1)
    .lineLimit(1)
    .overlay(alignment: .bottom) {
        Rectangle().fill(Color.mxLine).frame(height: 1)
    }
    .accessibilityHidden(true)
}

/// What both cards are drawn on (brief §2): `MxBackground`, 24pt of padding
/// all round, exactly 390pt wide *including* the padding (content max width
/// 342), as tall as the content. No rounded corners and no transparency in
/// the image itself — the on-screen preview adds the 20pt clip.
///
/// The padding goes inside the fixed frame: the other way round the card
/// came out 438pt (390 + 48) — measured.
struct ShareCardFrame<Content: View>: View {
    @ViewBuilder let content: () -> Content

    var body: some View {
        VStack(alignment: .leading, spacing: 0) {
            content()
        }
        .padding(ShareCardLayout.padding)
        .frame(width: ShareCardLayout.width, alignment: .topLeading)
        .background(Color.mxBackground)
    }
}

/// The card's geometry (brief §2), in one non-generic place.
enum ShareCardLayout {
    /// The card's point width. Fixed in the content, because an
    /// `ImageRenderer` with its default proposal gives a view its ideal
    /// width — measured 172.5pt for a card without it.
    static let width: CGFloat = 390
    /// Padding all round; content max width 342.
    static let padding: CGFloat = 24
}
