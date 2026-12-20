import UIKit

/// M6: which orientations a window may use (brief §2.4, DESIGN.md §8).
///
/// Portrait everywhere, except while the ringing page is up: an alarm
/// ringing with the phone on its side must still show Stop within reach.
/// The Info.plist lists portrait and both landscapes (`gen-project.py`);
/// this gate narrows the list at run time, so a rotation on any other page
/// is refused by the system and the page never re-lays out.
///
/// It does not keep a second copy of the ringing state: `runtime` is the
/// `AlarmRuntimeState` of the `AlarmKitStack` the tree is showing — the live
/// one, or the Debug one when launch arguments ask for it — handed over by
/// `MornixApp` when it picks the stack.
///
/// `supportedInterfaceOrientationsFor` is called on every rotation, on the
/// main thread. The answer is `AlarmRuntimeState.isAlerting` — a scan of the
/// live alarms, at most a handful — with no I/O and no scheduling.
@MainActor
final class OrientationGate {
    /// The runtime state to consult; `nil` until the app has picked a stack,
    /// which reads as "not ringing" — portrait.
    var runtime: AlarmRuntimeState?

    var mask: UIInterfaceOrientationMask {
        runtime?.isAlerting == true ? .allButUpsideDown : .portrait
    }
}

/// The app delegate: one method, answered by `OrientationGate`.
@MainActor
final class MxAppDelegate: NSObject, UIApplicationDelegate {
    let orientationGate = OrientationGate()

    func application(_ application: UIApplication,
                     supportedInterfaceOrientationsFor window: UIWindow?) -> UIInterfaceOrientationMask {
        orientationGate.mask
    }
}
