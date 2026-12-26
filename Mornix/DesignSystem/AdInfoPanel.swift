import SwiftUI
#if ENABLE_ADS

/// The ad-information panel (M12): "About this ad", "Manage ad preferences"
/// and "Report this ad", in a sheet inside the app.
///
/// # Why the app has its own
///
/// Apple's guideline 2.5.18 wants an app with ads to let the user "see all
/// information used to target them for that ad (without requiring the user to
/// leave the app)" and "include the ability for users to report any
/// inappropriate or age-inappropriate ads". The banner SDK offers nothing for
/// a banner — no report, mute or AdChoices API — and the sample banners
/// measured on 2026-12-26 carried no badge of their own. So the entry point
/// is the app's: the ⓘ on the banner, and a row in Settings.
///
/// # Three sections, and what confirming does
///
/// ① About this ad — the text is the project owner's, and every sentence of
///   it is checked against the code: the app reads no advertising
///   identifier, no location, no activity, and does not track.
/// ② Manage ad preferences — the UMP privacy-options form where Google
///   requires one; otherwise the line that the advertising identifier is
///   managed in iOS Settings, and a link to My Ad Center.
/// ③ Report this ad — four reasons, one choice, then "Hide this ad".
///
/// Confirming, in this order: the report is appended to `AdReportStore`'s
/// log; the banner on *that page* is hidden for the rest of the process
/// (from Settings there is no page, so nothing is hidden); and section ③ is
/// replaced in place by the confirmation — the note, a "Report to Google"
/// link, and "Done". No toast: `ToastCenter` carries a single localised key,
/// and a link stapled into a toast is not what it is for.
///
/// # Scroll, not truncate
///
/// `ViewThatFits(in: .vertical)`, the `MxConfirmDialog` idea. The first
/// child is the content at its own height, centred in the sheet — on a tall
/// screen there is space above and below it. It is shown whenever it fits;
/// only a panel too tall for the screen takes the second child, where the
/// content scrolls from the top and nothing is cut off.
///
/// Scrolling is not enough for the two action buttons, though. They sit side
/// by side in the reasons list, and `MxDialogButton` is single-line by design
/// (DESIGN.md §4.6) — so at an accessibility text size each has half the
/// panel's width and "Hide this ad" truncated to "Hide thi…" (seen in the
/// screenshots on both simulators, 2026-12-26). The words are fixed, so the
/// layout gives: from `.accessibility1` on, the buttons stack. The frame
/// assertion in `testPanelAtLargestDynamicType` is what guards it — the
/// accessibility label is always the whole string and proved nothing.
struct AdInfoPanel: View {
    /// Which page's banner the panel is about; `nil` from Settings, where a
    /// confirmation records but hides nothing.
    let page: MxAdUnit.Page?
    /// `responseInfo.loadedAdNetworkResponseInfo.adNetworkClassName` of the
    /// loaded banner, when the SDK named one.
    let adNetwork: String?

    @Environment(AdReportStore.self) private var reports
    @Environment(MxAdClient.self) private var client
    @Environment(\.mx.language) private var language
    @Environment(\.dismiss) private var dismiss
    /// Whether the two action buttons stack: at an accessibility text size
    /// they do, see `reasonList`.
    @Environment(\.dynamicTypeSize) private var dynamicTypeSize

    /// Where the panel is: the three sections, the reason list, or the
    /// confirmation that replaces section ③.
    private enum Phase {
        case sections, choosing, reported
    }

    @State private var phase = Phase.sections
    @State private var reason: AdReportReason = .inappropriate

    /// A localised string of the app's table, in the app's language.
    private func string(_ key: String) -> String {
        language.string(key, in: .main)
    }

    var body: some View {
        ViewThatFits(in: .vertical) {
            content
            ScrollView {
                content
                    .frame(maxWidth: .infinity)
            }
            .scrollBounceBehavior(.basedOnSize)
        }
        .padding(.horizontal, MxSpacing.sp6)
        .padding(.top, MxSpacing.sp4)
        .padding(.bottom, MxPageLayout.sheetBottomPadding(systemInset: 0))
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(Color.mxSurface.ignoresSafeArea())
        .presentationDetents([.large])
        .presentationDragIndicator(.hidden)
        // `.contain` before the identifier (AGENT-GUIDE §2.1): the panel
        // keeps its own name and every row keeps theirs.
        .accessibilityElement(children: .contain)
        .accessibilityIdentifier("mx.adPanel")
    }

    /// The whole panel, with or without the scroll view around it.
    private var content: some View {
        VStack(alignment: .leading, spacing: 0) {
            Capsule()
                .fill(Color.mxLine)
                .frame(width: 36, height: 5)
                .padding(.top, MxSpacing.sp2)
                .padding(.bottom, MxSpacing.sp4)
                .frame(maxWidth: .infinity)
            MxLocalizedText(key: "ad.panel.title")
                .mxScaledType("title-sheet")
                .foregroundStyle(Color.mxInk)
                .padding(.bottom, MxSpacing.sp4)
                .accessibilityAddTraits(.isHeader)
                .accessibilityIdentifier("mx.adPanel.title")
            about
            manage
            report
        }
    }

    /// ① About this ad.
    private var about: some View {
        Text(verbatim: string("ad.panel.about"))
            .mxScaledType("body")
            .foregroundStyle(Color.mxInk2)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.bottom, MxSpacing.sp6)
            .accessibilityIdentifier("mx.adPanel.about")
    }

    /// ② Manage ad preferences — one row.
    private var manage: some View {
        VStack(alignment: .leading, spacing: MxSpacing.sp2) {
            sectionTitle("ad.panel.manage")
            if client.privacyOptionsRequired {
                Button {
                    client.presentPrivacyOptions()
                } label: {
                    HStack(alignment: .center, spacing: MxSpacing.sp4) {
                        MxLocalizedText(key: "ad.panel.preferences")
                            .mxScaledType("body")
                            .foregroundStyle(Color.mxAccentInk)
                        Spacer(minLength: MxSpacing.sp4)
                        Image(systemName: "hand.raised")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Color.mxInk2)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(MxPressButtonStyle())
                .accessibilityIdentifier("mx.adPanel.manage")
            } else {
                Text(verbatim: string("ad.panel.manage.note"))
                    .mxScaledType("caption")
                    .foregroundStyle(Color.mxInk3)
                    .fixedSize(horizontal: false, vertical: true)
                    .accessibilityIdentifier("mx.adPanel.manage.note")
                Link(destination: MxLinks.adPreferences) {
                    HStack(alignment: .center, spacing: MxSpacing.sp4) {
                        MxLocalizedText(key: "ad.panel.preferences")
                            .mxScaledType("body")
                            .foregroundStyle(Color.mxAccentInk)
                        Spacer(minLength: MxSpacing.sp4)
                        Image(systemName: "arrow.up.right")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Color.mxInk2)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(MxPressButtonStyle())
                .accessibilityIdentifier("mx.adPanel.manage")
            }
        }
        .padding(.bottom, MxSpacing.sp6)
    }

    /// ③ Report this ad — the entry row, the reasons, or the confirmation.
    private var report: some View {
        VStack(alignment: .leading, spacing: MxSpacing.sp2) {
            sectionTitle("ad.panel.report")
            switch phase {
            case .sections:
                Button {
                    phase = .choosing
                } label: {
                    HStack(alignment: .center, spacing: MxSpacing.sp4) {
                        MxLocalizedText(key: "ad.panel.report")
                            .mxScaledType("body")
                            .foregroundStyle(Color.mxAccentInk)
                        Spacer(minLength: MxSpacing.sp4)
                        Image(systemName: "exclamationmark.bubble")
                            .font(.system(size: 15, weight: .medium))
                            .foregroundStyle(Color.mxInk2)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(MxPressButtonStyle())
                .accessibilityIdentifier("mx.adPanel.report")
            case .choosing:
                reasonList
            case .reported:
                confirmation
            }
        }
    }

    /// The four reasons as a single-choice list; one is always selected.
    private var reasonList: some View {
        VStack(alignment: .leading, spacing: 0) {
            ForEach(AdReportReason.allCases) { option in
                Button {
                    reason = option
                } label: {
                    HStack(alignment: .center, spacing: MxSpacing.sp3) {
                        Image(systemName: reason == option ? "checkmark.circle.fill" : "circle")
                            .font(.system(size: 20, weight: .regular))
                            .foregroundStyle(reason == option ? Color.mxAccentInk : Color.mxInk3)
                        MxLocalizedText(key: option.titleKey)
                            .mxScaledType("body")
                            .foregroundStyle(Color.mxInk)
                        Spacer(minLength: 0)
                    }
                    .frame(minHeight: 44)
                    .contentShape(Rectangle())
                }
                .buttonStyle(MxPressButtonStyle())
                .accessibilityIdentifier("mx.adPanel.reason.\(AdReportReason.allCases.firstIndex(of: option)! + 1)")
                .accessibilityAddTraits(reason == option ? [.isSelected] : [])
            }
            // Side by side, as the confirm dialog has them — except at an
            // accessibility text size. `MxDialogButton` is single-line by
            // design (DESIGN.md §4.6), and half of this panel is not wide
            // enough for "Hide this ad" at `.accessibility5`: it read back
            // "Hide thi…" on both simulators. The words are the project
            // owner's and do not change, so the layout does (brief §2.2.4):
            // the two buttons stack, each as wide as the panel.
            Group {
                if dynamicTypeSize.isAccessibilitySize {
                    actionButtons
                } else {
                    HStack(spacing: MxSpacing.sp4) {
                        actionButtons
                    }
                }
            }
            .padding(.top, MxSpacing.sp2)
        }
    }

    /// Cancel, then the destructive confirm — stacked or side by side.
    @ViewBuilder
    private var actionButtons: some View {
        MxDialogButton(title: string("ad.panel.cancel"), style: .secondary) {
            phase = .sections
        }
        .accessibilityIdentifier("mx.adPanel.cancel")

        MxDialogButton(title: string("ad.panel.confirm"), style: .destructive) {
            confirm()
        }
        .accessibilityIdentifier("mx.adPanel.confirm")
    }

    /// What replaces section ③ after "Hide this ad": the note, the link to
    /// My Ad Center, and the way out.
    private var confirmation: some View {
        VStack(alignment: .leading, spacing: MxSpacing.sp2) {
            Text(verbatim: string("ad.reported.note"))
                .mxScaledType("caption")
                .foregroundStyle(Color.mxInk2)
                .fixedSize(horizontal: false, vertical: true)
                .accessibilityIdentifier("mx.adPanel.reportedNote")
            Link(destination: MxLinks.adPreferences) {
                HStack(alignment: .center, spacing: MxSpacing.sp4) {
                    MxLocalizedText(key: "ad.reported.link")
                        .mxScaledType("body")
                        .foregroundStyle(Color.mxAccentInk)
                    Spacer(minLength: MxSpacing.sp4)
                    Image(systemName: "arrow.up.right")
                        .font(.system(size: 15, weight: .medium))
                        .foregroundStyle(Color.mxInk2)
                }
                .frame(minHeight: 44)
                .contentShape(Rectangle())
            }
            .buttonStyle(MxPressButtonStyle())
            .accessibilityIdentifier("mx.adPanel.reportedLink")
            MxDialogButton(title: string("ad.panel.done"), style: .primary) {
                dismiss()
            }
            .accessibilityIdentifier("mx.adPanel.done")
        }
    }

    private func confirm() {
        reports.record(page: page, reason: reason, adNetwork: adNetwork)
        if let page { reports.hide(page) }
        phase = .reported
    }

    /// One section's heading.
    private func sectionTitle(_ key: String) -> some View {
        MxLocalizedText(key: key)
            .mxScaledType("caption-strong")
            .foregroundStyle(Color.mxInk2)
            .accessibilityAddTraits(.isHeader)
    }
}
#endif
