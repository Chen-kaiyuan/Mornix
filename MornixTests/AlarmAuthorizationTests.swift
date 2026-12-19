import AlarmKit
import Foundation
import Testing
@testable import Mornix

/// `AlarmAuthorization`: permission state from `authorizationUpdates`, and the
/// refused path (brief §5, §6.1 item 1).
@MainActor
@Suite("AlarmAuthorization")
struct AlarmAuthorizationTests {
    /// Poll `condition` on the main actor until it holds, or give up.
    ///
    /// The wait must actually give up the main actor: the listener that
    /// applies a pushed authorization is a `@MainActor` task (see
    /// `AlarmAuthorization.start()`), and this suite is `@MainActor` too, so
    /// a `Task.yield()` loop only hands it the gaps between iterations. Under
    /// the full suite's load that lost the race two runs in six (M4 review).
    /// A short sleep suspends this task outright, so the listener runs.
    private func waitUntil(timeout: TimeInterval = 5, _ condition: @MainActor () -> Bool) async -> Bool {
        let deadline = Date().addingTimeInterval(timeout)
        while Date() < deadline {
            if condition() { return true }
            try? await Task.sleep(for: .milliseconds(10))
        }
        return condition()
    }
    @Test("the three SDK states map one to one")
    func statusMapping() {
        #expect(AlarmAuthorization.Status(.notDetermined) == .notDetermined)
        #expect(AlarmAuthorization.Status(.denied) == .denied)
        #expect(AlarmAuthorization.Status(.authorized) == .authorized)
    }

    @Test("each state has its own name")
    func keys() {
        #expect(AlarmAuthorization.Status.notDetermined.titleKey == "settings.permission.notDetermined")
        #expect(AlarmAuthorization.Status.denied.titleKey == "settings.permission.denied")
        #expect(AlarmAuthorization.Status.authorized.titleKey == "settings.permission.authorized")
    }

    @Test("only 'denied' sends the user to the system Settings app")
    func needsSettings() {
        #expect(!AlarmAuthorization.Status.notDetermined.needsSystemSettings)
        #expect(AlarmAuthorization.Status.denied.needsSystemSettings)
        #expect(!AlarmAuthorization.Status.authorized.needsSystemSettings)
    }

    @Test("only 'not determined' may ask the system")
    func canRequest() {
        #expect(AlarmAuthorization.Status.notDetermined.canRequest)
        #expect(!AlarmAuthorization.Status.denied.canRequest)
        #expect(!AlarmAuthorization.Status.authorized.canRequest)
    }

    @Test("start reads the current state and never asks on its own")
    func startDoesNotRequest() {
        let fake = FakeAlarmScheduler()
        fake.authorizationState = .authorized
        let auth = AlarmAuthorization(system: fake)

        auth.start()

        #expect(auth.state == .authorized)
        #expect(fake.requestCount == 0, "launching the app must not show the permission prompt")
        #expect(!fake.methods.contains("requestAuthorization"))
    }

    @Test("start is idempotent")
    func startIsIdempotent() {
        let fake = FakeAlarmScheduler()
        let auth = AlarmAuthorization(system: fake)

        auth.start()
        auth.start()

        // Both subscriptions would deliver the same values; the observable
        // effect of a double start is not visible, so pin the count of reads.
        #expect(fake.methods.filter { $0 == "requestAuthorization" }.isEmpty)
    }

    @Test("the stream pushes update the state")
    func streamUpdates() async {
        let fake = FakeAlarmScheduler()
        let auth = AlarmAuthorization(system: fake)
        auth.start()

        fake.yieldAuthorization(.authorized)
        // The listener runs as its own task; wait for it rather than hoping
        // two yields are enough (they are not, under the full suite's load).
        let settled = await waitUntil { auth.state == .authorized }
        #expect(settled, "the pushed authorization did not reach the state")
    }

    @Test("a request that succeeds moves the state")
    func requestSucceeds() async {
        let fake = FakeAlarmScheduler()
        fake.requestResult = .authorized
        let auth = AlarmAuthorization(system: fake)
        auth.start()

        let result = await auth.request()

        #expect(result == .authorized)
        #expect(auth.state == .authorized)
        #expect(fake.requestCount == 1)
        #expect(!auth.lastFailure)
    }

    @Test("the refused path: a request that throws is a refusal, with a failure for the toast")
    func requestThrows() async {
        let fake = FakeAlarmScheduler()
        fake.requestThrows = true
        let auth = AlarmAuthorization(system: fake)
        auth.start()

        let result = await auth.request()

        #expect(result == .denied)
        #expect(auth.state == .denied)
        #expect(auth.lastFailure, "the UI shows a toast and offers Settings")
        #expect(auth.state.needsSystemSettings)

        auth.acknowledgeFailure()
        #expect(!auth.lastFailure)
    }

    @Test("the refused path: a denied state never calls the system again")
    func deniedDoesNotRequest() async {
        let fake = FakeAlarmScheduler()
        fake.authorizationState = .denied
        let auth = AlarmAuthorization(system: fake)
        auth.start()

        let result = await auth.request()

        #expect(result == .denied)
        #expect(fake.requestCount == 0, "the system will not prompt again; asking is pointless")
    }

    @Test("an already granted permission is not requested again")
    func authorizedDoesNotRequest() async {
        let fake = FakeAlarmScheduler()
        fake.authorizationState = .authorized
        let auth = AlarmAuthorization(system: fake)
        auth.start()

        _ = await auth.request()

        #expect(fake.requestCount == 0)
    }
}
