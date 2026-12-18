import SwiftUI

/// Root view of the World Clock tab. M0: title + placeholder only.
struct WorldClockView: View {
    var body: some View {
        MxPageScaffold(titleKey: "tab.clock", showsAd: true) {
            Text("page.placeholder")
                .mxType("body")
                .foregroundStyle(Color.mxInk2)
                .accessibilityIdentifier("mx.pagePlaceholder")
        }
    }
}
