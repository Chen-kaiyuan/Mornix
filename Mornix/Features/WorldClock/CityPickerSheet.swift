import SwiftUI

/// The add-city sheet (brief §4.4): a search field over aliases, English
/// names and time zone identifiers, a result row per match, and the "no
/// matching cities" state.
///
/// A city already on the list shows "Added" and is disabled, so it cannot
/// be added twice from here; `WorldClockStore.add` refuses it as well (the
/// prototype's defensive branch), and the caller toasts "already in the
/// list" if some other path tries.
struct CityPickerSheet: View {
    @Environment(WorldClockStore.self) private var store
    @Environment(ToastCenter.self) private var toast
    @Environment(\.mx) private var env
    @Environment(\.dismiss) private var dismiss

    @State private var query = ""
    @FocusState private var searchFocused: Bool

    private var text: MxText { MxText(env) }

    /// Debug only: `-mxEditor citySearch:<text>` fills the search field on
    /// launch, for the screenshot matrix (simctl cannot type).
    private var debugQuery: String? {
        #if DEBUG
        guard let state = DebugLaunchOptions.editor, state.hasPrefix("citySearch:") else { return nil }
        return String(state.dropFirst("citySearch:".count))
        #else
        return nil
        #endif
    }

    var body: some View {
        VStack(spacing: 0) {
            Capsule()
                .fill(Color.mxLine)
                .frame(width: 36, height: 5)
                .padding(.top, MxSpacing.sp2)
            header
            searchField
            results
        }
        .background(Color.mxSurface.ignoresSafeArea())
        .onAppear {
            if let debugQuery { query = debugQuery }
            #if DEBUG
            if debugQuery == nil { searchFocused = true }
            #endif
        }
        // No identifier on the sheet: a container's identifier would replace
        // the field's and the rows'.
    }

    /// h56: "Cancel" left, the title centred (DESIGN.md §4.6).
    private var header: some View {
        ZStack {
            MxLocalizedText(key: "clock.title")
                .mxScaledType("title-sheet")
                .foregroundStyle(Color.mxInk)
                .accessibilityIdentifier("mx.clock.sheetTitle")
            HStack {
                Button {
                    dismiss()
                } label: {
                    MxLocalizedText(key: "editor.cancel")
                        .mxScaledFont(size: 17, weight: .regular)
                        .foregroundStyle(Color.mxAccentInk)
                        .frame(minWidth: 44, minHeight: 44)
                        .contentShape(Rectangle())
                }
                .buttonStyle(MxPressButtonStyle())
                .accessibilityIdentifier("mx.clock.sheetCancel")
                Spacer()
            }
        }
        .frame(height: 56)
        .padding(.horizontal, MxSpacing.sp2 + 2)
    }

    private var searchField: some View {
        VStack(alignment: .leading, spacing: 2) {
            MxLocalizedText(key: "clock.searchLabel")
                .mxScaledFont(size: 11, weight: .medium)
                .foregroundStyle(Color.mxInk2)
            TextField(text: $query) {
                MxLocalizedText(key: "clock.searchPlaceholder")
            }
            .mxScaledType("body")
            .foregroundStyle(Color.mxInk)
            .focused($searchFocused)
            .frame(minHeight: 44, alignment: .leading)
            .contentShape(Rectangle())
            .accessibilityIdentifier("mx.clock.search")
            .submitLabel(.search)
        }
        .padding(.vertical, MxSpacing.sp4)
        .padding(.horizontal, MxSpacing.sp6)
        .background(Color.mxSurface2, in: RoundedRectangle(cornerRadius: 16, style: .continuous))
        .padding(.horizontal, MxSpacing.sp6)
        .padding(.bottom, MxSpacing.sp2)
    }

    @ViewBuilder
    private var results: some View {
        let matches = WorldClockLogic.search(query, in: CityCatalogue.all)
        if matches.isEmpty {
            ScrollView {
                MxLocalizedText(key: "clock.noMatch")
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxInk2)
                    .multilineTextAlignment(.center)
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, MxSpacing.sp10)
                    .accessibilityIdentifier("mx.clock.noMatch")
            }
            .scrollBounceBehavior(.basedOnSize)
        } else {
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(matches) { city in
                        CityOptionRow(city: city, added: store.contains(city.tz)) {
                            add(city)
                        }
                    }
                }
                .padding(.horizontal, MxSpacing.sp6)
            }
            .scrollDismissesKeyboard(.immediately)
        }
    }

    private func add(_ city: City) {
        guard store.add(city) else {
            toast.show("clock.alreadyInList")
            return
        }
        searchFocused = false
        dismiss()
        toast.show("clock.added")
    }
}

/// One result row of the add-city sheet: the city's name on the left, its
/// country — or "Added", when it is on the list — on the right. An added
/// city is disabled (brief §4.4).
struct CityOptionRow: View {
    let city: City
    let added: Bool
    let onAdd: () -> Void

    @Environment(\.mx) private var env

    var body: some View {
        Button(action: onAdd) {
            HStack(alignment: .center, spacing: MxSpacing.sp4) {
                // One line each; at an enlarged text size the name shrinks
                // to fit rather than ending in an ellipsis ("Kuala Lumpur"
                // did, measured at `.accessibility1` on the SE).
                Text(verbatim: city.name(in: env.language))
                    .mxScaledType("body")
                    .foregroundStyle(Color.mxInk)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("mx.clock.optionName")
                Spacer(minLength: MxSpacing.sp4)
                Text(verbatim: added ? MxText(env).string("clock.addedAlready") : city.country(in: env.language))
                    .mxScaledType("micro-ink3")
                    .foregroundStyle(added ? Color.mxInk2 : Color.mxInk3)
                    .lineLimit(1)
                    .minimumScaleFactor(0.7)
                    .accessibilityIdentifier("mx.clock.optionMeta")
            }
            .frame(minHeight: 44)
            .contentShape(Rectangle())
        }
        .buttonStyle(MxPressButtonStyle())
        .disabled(added)
        .opacity(added ? 0.38 : 1)
        .overlay(alignment: .bottom) {
            Rectangle()
                .fill(Color.mxLine)
                .frame(height: 1)
        }
        .accessibilityIdentifier("mx.clock.option.\(city.tz)")
    }
}
