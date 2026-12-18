import SwiftUI

/// Root view of the Stopwatch tab. M0: title + placeholder only.
struct StopwatchView: View {
    var body: some View {
        MxPageScaffold(titleKey: "tab.stopwatch", showsAd: true) {
            Text("page.placeholder")
                .mxType("body")
                .foregroundStyle(Color.mxInk2)
                .accessibilityIdentifier("mx.pagePlaceholder")
        }
    }
}
