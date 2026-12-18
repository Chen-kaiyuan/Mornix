import SwiftUI

/// Root view of the Settings tab. M0: title + placeholder only.
struct SettingsView: View {
    var body: some View {
        MxPageScaffold(titleKey: "tab.settings", showsAd: false) {
            Text("page.placeholder")
                .mxType("body")
                .foregroundStyle(Color.mxInk2)
                .accessibilityIdentifier("mx.pagePlaceholder")
        }
    }
}
