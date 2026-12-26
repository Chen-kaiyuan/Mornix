import CoreTransferable
import SwiftUI
import UIKit

/// Outgoing links (brief §3.1). One place, so an address is changed in one
/// line and the tests that read it are next to nothing else.
enum MxLinks {
    /// The App Store page, by the record's Apple ID (App Store Connect →
    /// App Information). The page only resolves once the app is released.
    static let appStore = URL(string: "https://apps.apple.com/app/id6852063388")!
    /// The privacy policy, served by GitHub Pages from the `mornix-privacy`
    /// repository. App Store review requires it to be reachable in-app
    /// (Settings → Privacy Policy) and on the store page.
    static let privacyPolicy = URL(string: "https://chen-kaiyuan.github.io/mornix-privacy/")!
    /// My Ad Center — where Google's own advertising-privacy page sends iOS
    /// users for ad preferences (it needs a Google Account). The panel's
    /// "Report to Google" link and the ad-preferences row go here. It is the
    /// one Google URL the app names: no other was found documented, and the
    /// SDK binary's report address redirects to a sign-in with no docs.
    static let adPreferences = URL(string: "https://myadcenter.google.com/")!
}

/// What kind of card is being shared. Carries the data the card and its text
/// are built from, already resolved for the instant the user tapped.
enum ShareCardKind: Identifiable, Equatable {
    /// The world clock at one instant, in the page's own row order.
    case worldClock(rows: [WorldClockLogic.Row])
    /// A stopwatch result.
    case stopwatch(total: Duration, laps: [Stopwatch.Lap])

    /// One card per presentation (`.sheet(item:)`).
    var id: String {
        switch self {
        case .worldClock: "worldClock"
        case .stopwatch: "stopwatch"
        }
    }

    /// Localisation key of the card's title, on the preview sheet and in the
    /// share sheet's header.
    var titleKey: String {
        switch self {
        case .worldClock: "share.clock.title"
        case .stopwatch: "share.stopwatch.title"
        }
    }

    /// The plain-text twin (brief §2.1).
    func text(language: MxAppLanguage) -> String {
        switch self {
        case let .worldClock(rows): ShareCardText.worldClock(rows: rows, language: language)
        case let .stopwatch(total, laps): ShareCardText.stopwatch(total: total, laps: laps, language: language)
        }
    }

    /// The card as a view, for the preview and the renderer alike.
    @ViewBuilder
    var view: some View {
        switch self {
        case let .worldClock(rows): ShareWorldClockCard(rows: rows)
        case let .stopwatch(total, laps): ShareStopwatchCard(total: total, laps: laps)
        }
    }

    /// The card's appearance: the app's own setting, not the system's
    /// (brief §2). `MornixApp.colorScheme(from:)` is the one mapping — `nil`
    /// means "follow the system", which for a view drawn off-screen is the
    /// scheme of the screen it is presented from.
    @MainActor
    func appearance(settings: AppSettings, fallback: ColorScheme) -> ColorScheme {
        MornixApp.colorScheme(from: settings.appearance) ?? fallback
    }

    /// Draw the card off-screen (brief §3.3): 390pt wide, `scale` 2, as tall
    /// as its content, in `appearance`.
    ///
    /// `ImageRenderer` content inherits nothing from the surrounding tree, so
    /// the app's language, hour cycle and — for the asset colours to resolve
    /// to the intended appearance — the colour scheme are all set on the
    /// rendered view explicitly.
    ///
    /// `screenTypeSize` is the text size the card is drawn *from* — the one
    /// the preview sheet is on screen at. The card is an image and is
    /// typeset at the design's base size whatever that is (M6): the pin below
    /// sits inside, so the caller's size never reaches the card. It is a
    /// parameter so a test can hand in `.accessibility5` and watch the output
    /// stay the same.
    @MainActor
    func rendered(language: MxAppLanguage, hourCycle: HourCycle,
                  appearance: ColorScheme, scale: CGFloat = 2,
                  screenTypeSize: DynamicTypeSize = .large) -> ShareCardImage? {
        let renderer = ImageRenderer(content: view
            .environment(\.mx, MxEnvironmentValues(language: language, hourCycle: hourCycle))
            .environment(\.locale, language.locale)
            .environment(\.colorScheme, appearance)
            // The size being drawn from, as the screen would hand it down.
            .environment(\.dynamicTypeSize, screenTypeSize)
            // The card is an image: it is typeset at the design's base size
            // whatever the user's text size (M6). Without this the renderer
            // inherits the *screen's* text size — and, once the app's fonts
            // scale, the card would scale with it.
            .environment(\.dynamicTypeSize, .large))
        renderer.scale = scale
        renderer.proposedSize = ProposedViewSize(width: ShareCardLayout.width, height: nil)
        guard let image = renderer.uiImage, let png = image.pngData() else { return nil }
        return ShareCardImage(kind: self, image: image, png: png)
    }
}

/// A rendered card: the bitmap the preview sheet shows and the exact PNG
/// bytes that leave the app — one bitmap for both, so what the user sees is
/// what gets shared (brief §2).
///
/// `Transferable` through `DataRepresentation` as `public.png` (brief §3.2):
/// the bytes are handed over with the PNG type and the system writes the
/// file. The proxy exports the preview image the share sheet puts in its
/// header.
struct ShareCardImage: Transferable {
    let kind: ShareCardKind
    /// The bitmap, `scale` 2: 390pt wide whatever the phone's own scale.
    let image: UIImage
    /// `image` as PNG bytes — what is shared.
    let png: Data

    /// The preview the share sheet shows in its header.
    var preview: Image { Image(uiImage: image) }

    /// The sheet's title in `language`.
    func title(in language: MxAppLanguage) -> String {
        language.string(kind.titleKey, in: .main)
    }

    static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { card in card.png }
        ProxyRepresentation(exporting: \.preview)
    }
}
