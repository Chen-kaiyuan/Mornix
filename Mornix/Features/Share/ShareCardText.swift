import Foundation

/// The plain-text twin of a share card (brief §2.1): stable, no markdown,
/// built only from the strings the page already shows.
///
/// Pure functions of their arguments — no clock, no environment — so every
/// line is unit-tested against fixed instants (the same seam as
/// `WorldClockLogic`).
enum ShareCardText {
    /// The world clock's rows as text, in the order the page shows them:
    ///
    ///     Mornix · World Clock
    ///     Beijing  10:00 (+8h) Today
    ///     London  02:00 (UTC) Today
    ///
    /// One line per city, two spaces between the fields, the offset in
    /// brackets. The page's own strings are reused verbatim — the time
    /// (`TimeFormat`), the offset (`WorldClockLogic.offsetLabel`) and the day
    /// word — so the text can never disagree with what is on screen.
    static func worldClock(rows: [WorldClockLogic.Row], language: MxAppLanguage) -> String {
        var lines = [header("share.kind.clock", language: language)]
        for row in rows {
            lines.append("\(row.city.name(in: language))  \(row.time.rendered) (\(row.offset)) \(row.dayText)")
        }
        return lines.joined(separator: "\n")
    }

    /// The stopwatch's result as text:
    ///
    ///     Mornix · Stopwatch
    ///     Total 1:05:23.45
    ///     1  Lap 0:30.00  Total 0:30.00
    ///
    /// Every lap is listed, oldest first — including past the card's 30-row
    /// cap. Text has no height to overflow, and a result someone pastes into
    /// a message should be complete; the cap exists for the image only (see
    /// `ShareCardLaps`).
    static func stopwatch(total: Duration, laps: [Stopwatch.Lap], language: MxAppLanguage) -> String {
        let totalWord = language.string("sw.total", in: .main)
        let lapWord = language.string("sw.lap", in: .main)
        var lines = [header("share.kind.stopwatch", language: language),
                     "\(totalWord) \(StopwatchFormat.string(total))"]
        for (index, lap) in laps.enumerated() {
            lines.append("\(index + 1)  \(lapWord) \(StopwatchFormat.string(lap.split))  \(totalWord) \(StopwatchFormat.string(lap.total))")
        }
        return lines.joined(separator: "\n")
    }

    /// The brand line every card opens with: the app's name in the app's
    /// language, a middle dot, the kind — `Mornix · World Clock` /
    /// `简醒 · 世界时钟` / `簡醒 · 世界時鐘`.
    private static func header(_ kindKey: String, language: MxAppLanguage) -> String {
        "\(language.string("app.name", in: .main)) · \(language.string(kindKey, in: .main))"
    }
}

/// Which laps a card image shows (brief §2): the PNG is capped at 30 rows —
/// the first 29 and, when there are more, a final `… +N more` row. Split out
/// from the view so the rule is a tested function, not layout.
enum ShareCardLaps {
    /// The acceptance number: the most rows a stopwatch card carries.
    static let cap = 30

    /// One row of a stopwatch card.
    enum Row: Equatable {
        /// Lap `number` (1-based, oldest first), its split and its total.
        case lap(number: Int, split: Duration, total: Duration)
        /// `… +N more`: `count` laps are left off the card.
        case more(count: Int)
    }

    /// The rows of a card for `laps`: at most `cap`, ending in a `more` row
    /// when the list is longer.
    static func rows(for laps: [Stopwatch.Lap]) -> [Row] {
        guard laps.count > cap else {
            return laps.enumerated().map { .lap(number: $0.offset + 1, split: $0.element.split, total: $0.element.total) }
        }
        let shown = laps.prefix(cap - 1)
        let rows = shown.enumerated().map {
            Row.lap(number: $0.offset + 1, split: $0.element.split, total: $0.element.total)
        }
        return rows + [.more(count: laps.count - (cap - 1))]
    }

    /// `… +N more` in `language`.
    static func moreText(count: Int, language: MxAppLanguage) -> String {
        String(format: language.string("share.moreLaps", in: .main), count)
    }
}
