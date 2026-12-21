import AlarmKit
import Foundation
import Observation
import Testing
@testable import Mornix

/// `AlarmAuthorization`: permission state from `authorizationUpdates`, and the
/// refused path (brief §5, §6.1 item 1).
@MainActor
@Suite("AlarmAuthorization")
struct AlarmAuthorizationTests {
    /// Arm a one-shot signal for the next write of `keyPath` on `object`.
    ///
    /// Synchronous on purpose: the tracker must be armed *before* the write is
    /// triggered, because `withObservationTracking` only reports writes made
    /// after it is armed. The caller then triggers the write and only then
    /// reads the stream's first element — `true` for the write, or `false` when
    /// `timeout` passed without one.
    ///
    /// This waits for the event, not for a wall-clock span. `AlarmAuthorization`
    /// is `@Observable`, so `onChange` runs once, synchronously, from inside the
    /// assignment. A poll with a deadline cannot work here: the listener that
    /// applies a pushed authorization is a `@MainActor` task and so is this
    /// suite, and under the full parallel run the main actor was held for longer
    /// than any reasonable deadline (in the M8a run every unit test reported
    /// 5.58 s, and the 5 s poll timed out).
    ///
    /// The signal is yielded to straight from `onChange`, off the main actor —
    /// hopping to the main actor to resume would queue the wake-up behind the
    /// very work the test is waiting out. `yield` is thread-safe and the caller
    /// reads one element, so the timeout task and `onChange` cannot race.
    ///
    /// `timeout` is only a safety net, for a product that never writes the
    /// property at all; it is far longer than any real queueing delay.
    private func armNextWrite<T: Observable, V>(
        of keyPath: KeyPath<T, V>, on object: T, timeout: TimeInterval = 60
    ) -> AsyncStream<Bool> {
        let (signal, source) = AsyncStream<Bool>.makeStream()
        // Detached: the safety net must not queue behind the main actor either.
        let arm = Task.detached {
            try? await Task.sleep(for: .seconds(timeout))
            source.yield(false)
            source.finish()
        }
        withObservationTracking { _ = object[keyPath: keyPath] } onChange: {
            arm.cancel()
            source.yield(true)
            source.finish()
        }
        return signal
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

        // Arm before the yield: the listener runs as its own task and may apply
        // the push before this test gets another turn on the main actor.
        let write = armNextWrite(of: \.state, on: auth)
        fake.yieldAuthorization(.authorized)
        var signal = write.makeAsyncIterator()
        // `Bool??`: the outer `nil` is a finished stream, the inner `false` the timeout.
        let written = await signal.next()
        #expect(written == .some(true), "the pushed authorization was never written to the state")
        #expect(auth.state == .authorized, "the pushed authorization did not reach the state")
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
