import AVFoundation
import Foundation
import Observation

/// What `SoundPreviewPlayer` needs from an audio player. `AVAudioPlayer` is
/// the app's; a test makes an object that records and never plays.
protocol PreviewPlaying: AnyObject {
    var volume: Float { get set }
    var numberOfLoops: Int { get set }
    var delegate: (any AVAudioPlayerDelegate)? { get set }
    func play() -> Bool
    func stop()
}

extension AVAudioPlayer: PreviewPlaying {}

/// Plays one of the app's six alarm sounds in the editor, so the user can
/// hear a sound before choosing it (M10-B; user ruling 2026-12-24: "就地改造
/// — no new page, no permission").
///
/// This is the app playing a file — it has nothing to do with the alarm's
/// real ring. When the alarm rings it is iOS's AlarmKit that plays the sound,
/// at the ringer / alarm volume, and none of this code runs
/// (`AlarmIntents.swift` only runs when the user taps a button). So the
/// preview's volume slider sets **how loud the preview is**, never how loud
/// the alarm is; the slider's caption says so.
///
/// No audio-session configuration, which is itself the choice: the
/// session's default category is `.ambient`, under which the preview mixes
/// with other apps' audio and goes silent with the Silent switch — a
/// preview must not interrupt the music or podcast the user is listening
/// to. `AVAudioPlayer.play()` activates the session itself, and on iOS 26
/// that logs one `[AVAudioSession Hang Risk]` diagnostic per first play
/// that no code of ours can avoid (measured 12-24; the async replacement
/// is iOS 27+). Every explicit session call adds another, so there are
/// none. See the note at the end of the class. The alarm's real ring is
/// the system's and ignores both the category and the switch, as an alarm
/// should.
///
/// The player is a class the view owns through `@State` (created with the
/// editor, dies with it). The file lookup (`fileURL`) and the player factory
/// (`makePlayer`) are injected, so a test can hand in a URL that does not
/// exist — or no URL at all — and a player that does not play.
@MainActor
@Observable
final class SoundPreviewPlayer {
    /// The volume a fresh install previews at: toward the loud end, where an
    /// alarm sound is meant to be heard.
    static let defaultVolume: Double = 0.8

    /// `UserDefaults` key of the preview volume. Survives the editor and the
    /// app: a user who set it once should not have to find it again.
    static let volumeKey = "settings.previewVolume"

    /// How loud the preview plays, 0…1. Clamped on write; persisted on every
    /// change; applied to a preview that is playing right now, so dragging
    /// the slider is heard at once and not only on the next tap.
    /// `didSet` on an `@Observable` class recurses (see
    /// `AppSettings.snoozeMinutes`), so the clamp and the write live in a
    /// computed setter over a tracked backing store.
    var volume: Double {
        get { storedVolume }
        set {
            storedVolume = Self.clamp(newValue)
            defaults.set(storedVolume, forKey: Self.volumeKey)
            player?.volume = Float(storedVolume)
        }
    }

    /// The sound now playing, or `nil` when nothing is. The list shows a
    /// speaker on the row whose sound is playing. The **chosen** sound is
    /// the editor's own `sound` state and is not this: "Default" is chosen
    /// and never plays, and every preview is over after its 4–5 s file.
    private(set) var playing: AlarmSound?

    private let defaults: UserDefaults
    private let fileURL: (AlarmSound) -> URL?
    private let makePlayer: (URL) throws -> any PreviewPlaying
    /// The `NSObject` that is the player's delegate (`AVAudioPlayerDelegate`
    /// is an `NSObjectProtocol`, which this class — `@Observable`, no
    /// superclass — cannot adopt). It only forwards.
    private let delegate = PreviewDelegate()

    @ObservationTracked private var storedVolume: Double
    private var player: (any PreviewPlaying)?

    /// - Parameters:
    ///   - defaults: where the volume is kept; `.standard` in the app.
    ///   - fileURL: the bundled file of a sound, or `nil` for `.system`. The
    ///     editor takes the default, `bundledFileURL`.
    ///   - makePlayer: makes the player for a file URL. `AVAudioPlayer.init`
    ///     in the app; a test passes one that records and does not play.
    init(defaults: UserDefaults = .standard,
         fileURL: @escaping (AlarmSound) -> URL? = SoundPreviewPlayer.bundledFileURL,
         makePlayer: @escaping (URL) throws -> any PreviewPlaying = { try AVAudioPlayer(contentsOf: $0) }) {
        self.defaults = defaults
        self.fileURL = fileURL
        self.makePlayer = makePlayer
        let stored = defaults.object(forKey: Self.volumeKey) as? Double
        // `nil` = never written. A stored value outside 0…1 (an older build,
        // or by hand) is clamped, not trusted.
        storedVolume = Self.clamp(stored ?? Self.defaultVolume)
        delegate.owner = self
    }

    /// The app's file lookup: `AlarmSound.bundleFileName` in the main bundle.
    /// `nonisolated`: it reads no state, and it is a default argument —
    /// which must be callable off the main actor.
    nonisolated static func bundledFileURL(_ sound: AlarmSound) -> URL? {
        sound.bundleFileName.flatMap { Bundle.main.url(forResource: $0, withExtension: "caf") }
    }

    /// Keep a volume inside 0…1.
    static func clamp(_ value: Double) -> Double {
        min(max(value, 0), 1)
    }

    // MARK: - Play / stop

    /// Previews `sound` from the top, at the current volume. "Default" has no
    /// file of the app's own — it is whatever iOS plays — so nothing plays
    /// for it, and a preview that was on stops (the user chose something
    /// else). A sound that is asked for again while it is playing restarts
    /// from the top, which is what a user tapping the same row a second
    /// time means.
    func play(_ sound: AlarmSound) {
        guard let url = fileURL(sound) else {
            stopPlayer()
            return
        }
        stopPlayer()
        do {
            let p = try makePlayer(url)
            p.volume = Float(storedVolume)
            p.delegate = delegate
            // `0` = play once. The preview ends when the file does; the
            // alarm's real ring loops, but that is the system's doing.
            p.numberOfLoops = 0
            player = p
            playing = sound
            if !p.play() {
                // The player refused (no audio hardware, a busy session):
                // nothing is playing, and the row must not keep its speaker.
                stopPlayer()
            }
        } catch {
            stopPlayer()
        }
    }

    /// Stops the preview, if one is playing. The sound that was playing is
    /// forgotten: a speaker on a row means "playing now".
    func stop() {
        stopPlayer()
    }

    /// The file ended: the preview is over, and the row's speaker goes.
    /// `PreviewDelegate` calls this on the main actor; so does a test, to
    /// stand in for the file ending. Only the current player counts — a
    /// late callback from a player that was already replaced is ignored.
    func previewDidFinish(_ finished: any PreviewPlaying) {
        guard player === finished else { return }
        stopPlayer()
    }

    private func stopPlayer() {
        player?.stop()
        player = nil
        playing = nil
    }

    // No audio-session setup, on purpose. The session's default category is
    // already `.ambient` — mixes with other apps' audio, silent with the
    // Silent switch — and `AVAudioPlayer.play()` activates the session
    // itself. Measured on the 12-24 simulator, one UI test that taps a
    // sound row: `play()` alone logs `[AVAudioSession Hang Risk]` once —
    // the activation inside `play()` is a blocking call, and the async
    // `activateWithOptions` that replaces it is iOS 27+ (the app's floor
    // is 26), so that one cannot be helped. What can be helped is not
    // adding to it: an explicit `setActive(true)` here logged it on every
    // call on top, and an explicit `setCategory` adds another. Fewest
    // calls is the fix.
}

/// `AVAudioPlayer`'s delegate for `SoundPreviewPlayer`. `AVAudioPlayer` calls
/// `audioPlayerDidFinishPlaying` on its own thread; the hop to the main
/// actor is what the `@Observable` state requires.
private final class PreviewDelegate: NSObject, AVAudioPlayerDelegate {
    weak var owner: SoundPreviewPlayer?

    func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        Task { @MainActor [weak owner] in
            owner?.previewDidFinish(player)
        }
    }
}
