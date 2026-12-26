import SwiftUI

/// Root view of the Settings tab (brief §4.7): grouped rows — alarm
/// permission, default snooze length, then language, time format, appearance.
///
/// Every change is written to `AppSettings` (UserDefaults) the moment it is
/// made; the root view re-reads the settings on every body evaluation, so
/// language and hour cycle take effect immediately everywhere.
struct SettingsView: View {
    @Environment(AppSettings.self) private var settings
    @Environment(AlarmAuthorization.self) private var authorization
    @Environment(\.mx) private var env
    #if ENABLE_ADS
    /// The ad consent gate (M11): its `privacyOptionsRequired` decides
    /// whether the "Privacy options" row is shown.
    @Environment(MxAdClient.self) private var client
    /// M12: whether the "About ads" sheet is up.
    @State private var showAdPanel = false
    #endif

    private var text: MxText { MxText(env) }

    var body: some View {
        MxPageScaffold(titleKey: "tab.settings", adPage: nil) {
            VStack(alignment: .leading, spacing: MxSpacing.sp8) {
                group("settings.group.permission") {
                    permissionRow
                    MxSettingsDivider()
                    shareMornixRow
                    MxSettingsDivider()
                    privacyPolicyRow
                    // M11: the privacy options entry point the UMP SDK
                    // requires when it says so — and only then. Compiled
                    // only with ads on.
                    #if ENABLE_ADS
                    if client.privacyOptionsRequired {
                        MxSettingsDivider()
                        privacyOptionsRow
                    }
                    MxSettingsDivider()
                    aboutAdsRow
                    #endif
                }
                group("settings.group.alarm") {
                    snoozeRow
                }
                group("settings.group.general") {
                    languageRow
                    MxSettingsDivider()
                    hourCycleRow
                    MxSettingsDivider()
                    appearanceRow
                }
                // ICP filing number for mainland China (M8 stage A). The key is
                // an empty string until the number is issued; an empty value
                // removes the row completely instead of leaving a blank line.
                let icp = text.string("settings.icp")
                if !icp.isEmpty {
                    Text(verbatim: icp)
                        .mxScaledType("caption")
                        .foregroundStyle(Color.mxInk3)
                        .accessibilityIdentifier("mx.settings.icp")
                }
            }
        }
    }

    /// A titled card: caption-strong heading above a `surface` card of radius 20.
    private func group<Content: View>(_ titleKey: String, @ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading, spacing: MxSpacing.sp2) {
            MxLocalizedText(key: titleKey)
                .mxScaledType("caption-strong")
                .foregroundStyle(Color.mxInk2)
                .accessibilityAddTraits(.isHeader)
            VStack(spacing: 0) {
                content()
            }
            .background(Color.mxSurface, in: RoundedRectangle(cornerRadius: 20, style: .continuous))
        }
    }

    // MARK: - Rows

    /// Alarm permission (brief §5, M2): the state `authorizationUpdates` last
    /// reported — named on the left, explained under it — and the one action
    /// that state allows on the right: ask for it, or go to the system
    /// Settings app once it has been refused. Granted has no action.
    private var permissionRow: some View {
        let status = authorization.state
        return HStack(alignment: .center, spacing: MxSpacing.sp4) {
            VStack(alignment: .leading, spacing: 2) {
                MxLocalizedText(key: "settings.permission")
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxInk)
                    .accessibilityIdentifier("mx.settings.permissionTitle")
                Text(verbatim: text.string(status.titleKey))
                    .mxScaledType("caption")
                    .foregroundStyle(status == .denied ? Color.mxRed : Color.mxInk2)
                    .accessibilityIdentifier("mx.settings.permissionValue")
            }
            Spacer(minLength: MxSpacing.sp4)
            if status.canRequest {
                permissionButton("settings.permission.request", id: "mx.settings.permissionRequest",
                                 fill: Color.mxAccent, fg: Color.mxOnAccent) {
                    Task { await authorization.request() }
                }
            } else if status.needsSystemSettings {
                permissionButton("settings.permission.openSettings", id: "mx.settings.permissionOpenSettings",
                                 fill: Color.mxAccentSoft, fg: Color.mxAccentInk) {
                    authorization.openSystemSettings()
                }
            }
        }
        // The row's action is 44pt tall; a state without one (granted) keeps
        // that height so the row does not shrink between the three states —
        // and so the row matches the snooze row below it (same layout).
        .frame(minHeight: 44)
        .padding(.vertical, MxSpacing.sp2 + 1)
        .padding(.horizontal, MxSpacing.sp6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mx.settings.permissionRow")
    }

    /// The permission row's action: a capsule, 44pt tall (DESIGN.md §8: touch
    /// targets ≥ 44×44), one line.
    private func permissionButton(_ key: String, id: String, fill: Color, fg: Color,
                                  action: @escaping () -> Void) -> some View {
        Button(action: action) {
            MxLocalizedText(key: key)
                .mxScaledFont(size: 15, weight: .semibold)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .foregroundStyle(fg)
                .padding(.horizontal, MxSpacing.sp4)
                .frame(minHeight: 44)
                .background(fill, in: Capsule())
                .contentShape(Capsule())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityIdentifier(id)
    }

    /// "Share Mornix" / "分享简醒" (M4, brief §1 item 1, §4): a row styled like
    /// the others whose whole label is a `ShareLink` — the system share sheet
    /// with the App Store link, its subject the app's name and its message
    /// the tagline. `subject:` / `message:` take `Text`, resolved here in
    /// the app's language rather than the system's. The three strings carry
    /// a `%@` for the app's name in the app's language (M9-B).
    ///
    /// The design's Support group shows this as an accent-ink link with a
    /// chevron (`.settings-link`); the brief asks for a trailing share icon.
    private var shareMornixRow: some View {
        let name = text.string("app.name")
        return ShareLink(item: MxLinks.appStore,
                         subject: Text(verbatim: String(format: text.string("share.app.subject"), name)),
                         message: Text(verbatim: String(format: text.string("share.app.message"), name))) {
            HStack(alignment: .center, spacing: MxSpacing.sp4) {
                Text(verbatim: String(format: text.string("settings.share"), name))
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxAccentInk)
                Spacer(minLength: MxSpacing.sp4)
                Image(systemName: "square.and.arrow.up")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.mxInk2)
            }
            // The other rows' metrics: min-height 52, padding 9 × 16.
            .frame(minHeight: 34)
            .padding(.vertical, 9)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityIdentifier("mx.settings.share")
    }

    /// "Privacy Policy" (M8 stage A): App Store review requires the policy to
    /// be reachable from inside the app. Styled exactly like `shareMornixRow`
    /// above it, but it is a `Link` that opens the web page rather than a
    /// `ShareLink`; the trailing `arrow.up.right` echoes the share row's
    /// `square.and.arrow.up`.
    private var privacyPolicyRow: some View {
        Link(destination: MxLinks.privacyPolicy) {
            HStack(alignment: .center, spacing: MxSpacing.sp4) {
                MxLocalizedText(key: "settings.privacy")
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxAccentInk)
                Spacer(minLength: MxSpacing.sp4)
                Image(systemName: "arrow.up.right")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.mxInk2)
            }
            // The other rows' metrics: min-height 52, padding 9 × 16.
            .frame(minHeight: 34)
            .padding(.vertical, 9)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityIdentifier("mx.settings.privacy")
    }

    #if ENABLE_ADS
    /// "Privacy options" (M11): reopens the consent form so the user can
    /// change or withdraw a choice. Google's UMP SDK requires this entry
    /// point to be "visible and interactive" whenever
    /// `privacyOptionsRequirementStatus` is `.required`; the row is absent
    /// otherwise (outside the EEA/UK, typically). Styled like
    /// `privacyPolicyRow` above it; the trailing `hand.raised` marks it as
    /// the consent control rather than a web link.
    private var privacyOptionsRow: some View {
        Button {
            client.presentPrivacyOptions()
        } label: {
            HStack(alignment: .center, spacing: MxSpacing.sp4) {
                MxLocalizedText(key: "settings.privacyOptions")
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxAccentInk)
                Spacer(minLength: MxSpacing.sp4)
                Image(systemName: "hand.raised")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.mxInk2)
            }
            // The other rows' metrics: min-height 52, padding 9 × 16.
            .frame(minHeight: 34)
            .padding(.vertical, 9)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityIdentifier("mx.settings.privacyOptions")
    }

    /// "About ads" (M12): the same `AdInfoPanel` the ⓘ on the banner opens,
    /// for a user who wants the ad information — or to report an ad —
    /// without a banner on screen. Shown always (it is not gated on the
    /// consent status), inside the `ENABLE_ADS` block because there is
    /// nothing to explain with ads off. From here a report records but
    /// hides nothing: there is no banner on Settings.
    private var aboutAdsRow: some View {
        Button {
            showAdPanel = true
        } label: {
            HStack(alignment: .center, spacing: MxSpacing.sp4) {
                MxLocalizedText(key: "settings.aboutAds")
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxAccentInk)
                Spacer(minLength: MxSpacing.sp4)
                Image(systemName: "info.circle")
                    .font(.system(size: 15, weight: .medium))
                    .foregroundStyle(Color.mxInk2)
            }
            // The other rows' metrics: min-height 52, padding 9 × 16.
            .frame(minHeight: 34)
            .padding(.vertical, 9)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .buttonStyle(MxPressButtonStyle())
        .accessibilityIdentifier("mx.settings.aboutAds")
        .sheet(isPresented: $showAdPanel) {
            AdInfoPanel(page: nil, adNetwork: nil)
        }
    }
    #endif

    /// Language: Follow system / 简体中文 / 繁體中文 / English (M8-C1).
    private var languageRow: some View {
        MxSettingsMenuRow(
            titleKey: "settings.language",
            valueKey: settings.language.titleKey,
            id: "mx.settings.language"
        ) {
            ForEach(MxAppLanguage.allCases, id: \.self) { option in
                Button(text.string(option.titleKey)) { settings.language = option }
            }
        }
    }

    /// Time format: Follow system / 12-hour / 24-hour.
    private var hourCycleRow: some View {
        MxSettingsMenuRow(
            titleKey: "settings.hourCycle",
            valueKey: settings.hourCycle.titleKey,
            id: "mx.settings.hourCycle"
        ) {
            ForEach(HourCyclePreference.allCases, id: \.self) { option in
                Button(text.string(option.titleKey)) { settings.hourCycle = option }
            }
        }
    }

    /// Appearance: Follow system / Light / Dark.
    private var appearanceRow: some View {
        MxSettingsMenuRow(
            titleKey: "settings.appearance",
            valueKey: settings.appearance.titleKey,
            id: "mx.settings.appearance"
        ) {
            ForEach(AppearancePreference.allCases, id: \.self) { option in
                Button(text.string(option.titleKey)) { settings.appearance = option }
            }
        }
    }

    /// Default snooze length, 1–30 minutes, with a stepper. Since M9-C1 it is
    /// the starting value of a new alarm; existing alarms keep their own.
    private var snoozeRow: some View {
        HStack(alignment: .center, spacing: MxSpacing.sp4) {
            VStack(alignment: .leading, spacing: 2) {
                MxLocalizedText(key: "settings.snoozeMinutes")
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxInk)
                    .accessibilityIdentifier("mx.settings.snoozeTitle")
                Text(verbatim: String(format: text.string("settings.minutes"), settings.snoozeMinutes))
                    .mxScaledType("caption")
                    .foregroundStyle(Color.mxInk2)
                    .accessibilityIdentifier("mx.settings.snoozeValue")
            }
            Spacer(minLength: MxSpacing.sp4)
            MxStepper(
                value: Binding(
                    get: { settings.snoozeMinutes },
                    set: { settings.snoozeMinutes = $0 }
                ),
                range: AppSettings.snoozeRange,
                accessibilityLabel: text.string("settings.snoozeMinutes"),
                decrementId: "mx.settings.snooze.minus",
                incrementId: "mx.settings.snooze.plus"
            )
        }
        .padding(.vertical, MxSpacing.sp2 + 1)
        .padding(.horizontal, MxSpacing.sp6)
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mx.settings.snoozeRow")
    }
}

/// The hairline between two rows of a settings card (brief §4.7: `MxLine`).
struct MxSettingsDivider: View {
    var body: some View {
        Rectangle()
            .fill(Color.mxLine)
            .frame(height: 0.5)
            .padding(.leading, MxSpacing.sp6)
            .accessibilityHidden(true)
    }
}

/// One "title … value ›" row that opens a `Menu` of options. The whole row is
/// the menu's label, so the touch target is the full row (≥ 44pt tall).
struct MxSettingsMenuRow<Content: View>: View {
    let titleKey: String
    /// Localisation key of the currently selected option's name.
    let valueKey: String
    let id: String
    @ViewBuilder let options: () -> Content

    @Environment(\.mx.language) private var language

    var body: some View {
        Menu {
            options()
        } label: {
            HStack(alignment: .center, spacing: MxSpacing.sp4) {
                MxLocalizedText(key: titleKey)
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxInk)
                    .fixedSize(horizontal: false, vertical: true)
                Spacer(minLength: MxSpacing.sp4)
                // One line; at an enlarged text size the value shrinks to fit
                // rather than ending in an ellipsis (the audit's "Text
                // clipped" on "English" / "12-hour").
                Text(verbatim: language.string(valueKey, in: .main))
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxInk2)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                Image(systemName: "chevron.right")
                    .font(.system(size: 14, weight: .medium))
                    .foregroundStyle(Color.mxInk3)
            }
            // The prototype's row: min-height 52, padding 9 × 16, gap 10.
            .frame(minHeight: 34)
            .padding(.vertical, 9)
            .padding(.horizontal, 16)
            .contentShape(Rectangle())
        }
        .accessibilityIdentifier(id)
    }
}

/// A 1–30 stepper built from two 44×44 buttons (brief §4.7 "用步进器"; DESIGN.md
/// §8: touch targets ≥ 44×44). The system `Stepper` is not used because its
/// buttons are smaller than 44pt and expose no identifiers to UI tests.
struct MxStepper: View {
    @Binding var value: Int
    let range: ClosedRange<Int>
    let accessibilityLabel: String
    let decrementId: String
    let incrementId: String

    var body: some View {
        HStack(spacing: MxSpacing.sp2) {
            stepButton(systemName: "minus", id: decrementId, enabled: value > range.lowerBound) {
                if value > range.lowerBound { value -= 1 }
            }
            Text(verbatim: String(value))
                .mxScaledFont(size: 17, weight: .medium, monospacedDigit: true)
                .foregroundStyle(Color.mxInk)
                .frame(minWidth: 28)
                .accessibilityIdentifier("mx.settings.snooze.count")
            stepButton(systemName: "plus", id: incrementId, enabled: value < range.upperBound) {
                if value < range.upperBound { value += 1 }
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel(accessibilityLabel)
        .accessibilityValue(String(value))
    }

    private func stepButton(systemName: String, id: String, enabled: Bool, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 17, weight: .medium))
                .foregroundStyle(enabled ? Color.mxAccentInk : Color.mxInk3)
                .frame(width: 44, height: 44)
                .background(Color.mxSurface2, in: Circle())
        }
        .buttonStyle(MxPressButtonStyle())
        .disabled(!enabled)
        .accessibilityIdentifier(id)
    }
}
