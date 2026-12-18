import SwiftUI

/// Root view of the Alarms tab. M0: title + placeholder only.
struct AlarmListView: View {
    var body: some View {
        MxPageScaffold(titleKey: "tab.alarms", showsAd: true) {
            Text("page.placeholder")
                .mxType("body")
                .foregroundStyle(Color.mxInk2)
                .accessibilityIdentifier("mx.pagePlaceholder")
        }
    }
}
