import OSLog
import SwiftUI
#if ENABLE_ADS
import GoogleMobileAds
import UserMessagingPlatform
#endif

/// The ad SDK's seam, made explicit (M11).
///
/// One object that owns the SDK's process-wide state — the consent gate and
/// the mobile ads initialisation — so that the rest of the app only ever sees
/// two things:
///
/// - `canRequestAds`          whether an ad may be requested *now*. `false`
///                            until the user's consent has been established
///                            (UMP), and it stays `false` when it never is —
///                            nothing is requested then and the banner stays
///                            hidden, which is the product rule ("no tracking
///                            identifier without a consent gate").
/// - `privacyOptionsRequired` whether the Settings page must offer the
///                            "Privacy options" entry point.
///
/// Whether a *particular* banner holds an ad, and how tall it is, is not
/// here: each of the three pages has its own banner, and they load
/// independently of one another. A single shared "loaded" flag would let the
/// page whose banner is still waiting reserve space for an ad it does not
/// have — the hole the product forbids. That state lives in `AdBannerView`.
///
/// # Why a class, and why `@MainActor`
///
/// The SDK calls back on the main thread (`NS_SWIFT_UI_ACTOR` on every
/// delegate method in `GADBannerViewDelegate.h`); the app reads the state
/// from SwiftUI, which is also main-actor. Putting both on one actor makes
/// the ordering a language rule rather than a convention. The one callback
/// whose thread is not documented (`requestConsentInfoUpdate`'s completion)
/// is hopped to the main actor explicitly.
///
/// # What is NOT here
///
/// - Any UI. `AdBannerView` is the only view that touches the SDK, and it
///   reaches it through this object.
/// - Any retry logic. The AdMob console's auto-refresh setting (on, Google-
///   optimised) is the only retry there is: a failed request is retried by
///   the SDK on its own schedule, and the view just follows its own state.
/// - Any storing of consent: the UMP SDK persists it; this class reads it.
///
/// # Sample ad units, in both configurations
///
/// Both Debug and Release request the *sample* ad units for now. The app's
/// status in AdMob is "needs review", and a real unit that has not passed
/// review serves nothing — the banner would be hidden everywhere for as long
/// as the review takes, on every device, with no way to tell that apart from
/// a bug. The switch to the real units is the one table `MxAdUnit.live`,
/// enabled by `MxAdUnit.useLive`, once AdMob approves the app.
///
/// # Ad content rating
///
/// `start()` caps every request at *parental guidance*: the app will be rated
/// 4+ on the App Store, and Apple's guideline 2.5.18 wants ads appropriate to
/// the app's age rating. The SDK's default is no cap at all (mature
/// audience), so it is set explicitly — once, here, before the SDK starts,
/// and nowhere else. `ageRestrictedTreatment` is deliberately not set: the
/// app is not child-directed, and that flag is a legal declaration. The
/// setting overrides anything configured in the AdMob UI (Google: "Content
/// rating filter settings specified through the SDK override any settings
/// configured using the AdMob UI").
#if ENABLE_ADS
@MainActor
@Observable
final class MxAdClient {
    /// Whether the SDK may request an ad right now. Follows UMP's
    /// `canRequestAds`, re-read at every point the docs name.
    private(set) var canRequestAds = false

    /// Whether the Settings page must offer the "Privacy options" entry
    /// point: UMP's `privacyOptionsRequirementStatus == .required`, read
    /// after the consent flow has run.
    private(set) var privacyOptionsRequired = false

    /// One shared client for the whole app. The SDK is a process-wide
    /// singleton (`MobileAds.shared`, `ConsentInformation.shared`); a second
    /// client would only duplicate the callbacks.
    static let shared = MxAdClient()

    /// Guards against starting the consent flow twice (the docs ask for a
    /// flag like this so that `canRequestAds` is not acted on twice).
    private var consentFlowStarted = false

    private let log = Logger(subsystem: "xyz.mornix.app", category: "ads")

    private init() {}

    // MARK: - Start-up

    /// Starts the SDK and runs the consent flow, once per process. Called
    /// from a place that is on screen at launch (`MornixApp.rootContent`,
    /// on appear) because the consent form needs a window to present from.
    ///
    /// The two halves are independent on purpose:
    ///
    /// - `MobileAds.shared.start()` initialises the SDK. It is cheap, needs
    ///   no consent (it requests nothing), and the docs want it early so the
    ///   first ad request is not delayed by initialisation.
    /// - The consent flow decides whether an ad may be *requested*. Its order
    ///   is the one the UMP docs prescribe:
    ///
    ///   1. `requestConsentInfoUpdate` on every launch — the status can
    ///      change while the app is away, and `canRequestAds` is `false`
    ///      until this has run at least once in the process.
    ///   2. `canRequestAds` is read right after — it may already be `true`
    ///      from a choice the user made in an earlier session.
    ///   3. `loadAndPresentIfRequired` presents the form when one is needed
    ///      and presents nothing otherwise. `canRequestAds` is read again
    ///      once it is done: a choice made just now counts for this session.
    ///   4. `privacyOptionsRequirementStatus` decides the Settings entry
    ///      point.
    ///
    /// A UMP error (offline, for instance) leaves `canRequestAds` at what the
    /// SDK reports for the status it already has — `false` on a first launch
    /// — and the banner stays hidden. That is the intended behaviour: no
    /// consent information, no ad request.
    func start() {
        // Before `start()`: the SDK documents that the settings in
        // `RequestConfiguration` apply to all ad requests.
        MobileAds.shared.requestConfiguration.maxAdContentRating = .parentalGuidance
        MobileAds.shared.start()
        startConsentFlow()
    }

    private func startConsentFlow() {
        guard !consentFlowStarted else { return }
        consentFlowStarted = true
        let info = ConsentInformation.shared
        info.requestConsentInfoUpdate(with: RequestParameters()) { [weak self] error in
            // The thread of this completion is not documented, and
            // `ConsentInformation` is not `Sendable` — so nothing of the SDK
            // is carried across: the information is read again on the main
            // actor, where every property below lives.
            Task { @MainActor [self] in
                guard let self else { return }
                let info = ConsentInformation.shared
                if let error {
                    self.log.error("consent info update failed: \(error.localizedDescription, privacy: .public)")
                    self.canRequestAds = info.canRequestAds
                    return
                }
                do {
                    // `from: nil` lets the SDK find the key window's view
                    // controller, which is what a SwiftUI app wants.
                    try await ConsentForm.loadAndPresentIfRequired(from: nil)
                } catch {
                    self.log.error("consent form failed: \(error.localizedDescription, privacy: .public)")
                }
                self.canRequestAds = info.canRequestAds
                self.privacyOptionsRequired = info.privacyOptionsRequirementStatus == .required
            }
        }
    }

    // MARK: - Privacy options

    /// Presents the privacy options form from the Settings page's entry
    /// point. Re-reads `canRequestAds` afterwards: the user may have
    /// withdrawn consent, and the banners must stop requesting from then on.
    func presentPrivacyOptions() {
        Task { @MainActor in
            do {
                try await ConsentForm.presentPrivacyOptionsForm(from: nil)
            } catch {
                log.error("privacy options form failed: \(error.localizedDescription, privacy: .public)")
            }
            canRequestAds = ConsentInformation.shared.canRequestAds
        }
    }

    #if DEBUG
    /// Test hook: opens (or closes) the consent gate as if the UMP flow had
    /// settled that way, without the SDK. `nil` in the app; the tests call
    /// it to reach the branches `AdBannerView` has once the gate is open —
    /// which the shared client never is under a test host, because the
    /// consent update needs Google's servers.
    ///
    /// Debug only, like `debugAdBannerHeight(_:)`: a Release build has no
    /// way to open the gate but the real flow.
    func debugSetCanRequestAds(_ value: Bool) {
        canRequestAds = value
    }
    #endif
}
#endif

/// The ad units, in one table.
///
/// Compiled in every configuration — it is strings, no SDK type — because
/// `MxPageScaffold.adPage` names `Page` to decide whether a page carries a
/// banner at all, and the scaffold exists with `MX_ADS=0` too.
///
/// The three live units are the banner units created in AdMob on 2026-12-24
/// under the app "简醒 (Mornix)" (`ca-app-pub-6884049168198612~2506326830`),
/// one per page — decision "方案 A". The sample unit is Google's own adaptive
/// banner unit.
enum MxAdUnit {
    /// `false` while the app awaits AdMob's review (see `MxAdClient`).
    static let useLive = false

    /// The pages that carry a banner. One case per page, so that a new page
    /// cannot pick up an ad by accident: it has to be added here, next to
    /// its unit, and nowhere else. The raw value is what a report record
    /// stores (M12, `AdReportRecord.page`).
    enum Page: String, CaseIterable {
        case alarms, worldClock, stopwatch
    }

    /// The live units, keyed by page.
    static let live: [Page: String] = [
        .alarms: "ca-app-pub-6884049168198612/4931832121",
        .worldClock: "ca-app-pub-6884049168198612/7291749659",
        .stopwatch: "ca-app-pub-6884049168198612/2366726039",
    ]

    /// Google's sample adaptive banner unit — the same for every page, as
    /// Google publishes one; the page is still the key so that the switch to
    /// live units touches no call site.
    static let sample: [Page: String] = [
        .alarms: "ca-app-pub-3940256099942544/2435281174",
        .worldClock: "ca-app-pub-3940256099942544/2435281174",
        .stopwatch: "ca-app-pub-3940256099942544/2435281174",
    ]

    /// The App ID, as `GADApplicationIdentifier` in Info.plist.
    static let appID = "ca-app-pub-6884049168198612~2506326830"

    /// The unit to request on `page`.
    static func id(for page: Page) -> String {
        (useLive ? live : sample)[page]!
    }
}
