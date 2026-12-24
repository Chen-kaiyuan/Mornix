import AVFoundation
import Foundation
import Testing
@testable import Mornix

/// M10-B: `SoundPreviewPlayer`, the editor's sound preview. A tap on a sound
/// row chooses it and plays it once at the preview volume; the volume is
/// kept across launches.
///
/// What the tests can and cannot see. The player behind the preview is
/// injected (`PreviewPlaying`), so every branch of `play` / `stop` / the
/// end-of-file callback is driven here with a recording fake and read back
/// from it — nothing depends on audio hardware. What **is not** tested here
/// is sound coming out of a speaker: the simulator has no microphone the
/// test can trust, so "the preview is audible" stays a device acceptance
/// item, as the alarm's own ring is. The behaviour that can be observed on
/// the simulator — the row's "Playing" value appearing on a tap and going
/// when the 5 s file ends, the slider's value surviving a relaunch — is
/// asserted in `AlarmSoundUITests`.
@MainActor
@Suite("SoundPreviewPlayer")
struct SoundPreviewPlayerTests {
    /// A `UserDefaults` isolated from `.standard` and from every other test.
    private func isolatedDefaults() -> UserDefaults {
        let name = "SoundPreviewPlayerTests.\(UUID().uuidString)"
        let d = UserDefaults(suiteName: name)!
        d.removePersistentDomain(forName: name)
        return d
    }

    /// Records what the player was told and never plays. `playResult` is
    /// what `play()` answers.
    final class FakePlayer: PreviewPlaying {
        var volume: Float = -1
        var numberOfLoops = 99
        var delegate: (any AVAudioPlayerDelegate)?
        var playCalls = 0
        var stopCalls = 0
        var playResult = true
        var lastURL: URL?

        func play() -> Bool {
            playCalls += 1
            return playResult
        }

        func stop() { stopCalls += 1 }
    }

    /// What the factory was asked for, in order.
    final class Factory {
        var urls: [URL] = []
        var players: [FakePlayer] = []
        var error: Error?
        func make(_ url: URL) throws -> any PreviewPlaying {
            urls.append(url)
            if let error { throw error }
            let p = FakePlayer()
            p.lastURL = url
            players.append(p)
            return p
        }
    }

    private struct Boom: Error {}

    /// The six bundled sounds resolve to a (fake) file; `.system` does not.
    private func fakeURL(_ sound: AlarmSound) -> URL? {
        sound.bundleFileName.map { URL(fileURLWithPath: "/fake/\($0).caf") }
    }

    private func makePlayer(defaults: UserDefaults = UserDefaults(suiteName: "SoundPreviewPlayerTests.unused.\(UUID())")!,
                            factory: Factory = Factory()) -> SoundPreviewPlayer {
        SoundPreviewPlayer(defaults: defaults, fileURL: fakeURL, makePlayer: factory.make)
    }

    // MARK: - Volume

    @Test("V1: a fresh install previews at the designed default")
    func freshVolume() {
        let p = makePlayer(defaults: isolatedDefaults())
        #expect(p.volume == SoundPreviewPlayer.defaultVolume)
        #expect(p.volume == 0.8)
    }

    @Test("V2: a volume outside 0…1 is clamped, both ends")
    func volumeClamped() {
        let p = makePlayer(defaults: isolatedDefaults())
        p.volume = 1.5
        #expect(p.volume == 1)
        p.volume = -0.3
        #expect(p.volume == 0)
        p.volume = 0.35
        #expect(p.volume == 0.35)
    }

    @Test("V3: the volume survives a new instance reading the same defaults")
    func volumePersists() {
        let defaults = isolatedDefaults()
        let first = makePlayer(defaults: defaults)
        first.volume = 0.25
        let second = makePlayer(defaults: defaults)
        #expect(second.volume == 0.25)
        // Written as a plain Double under the documented key.
        #expect(defaults.object(forKey: SoundPreviewPlayer.volumeKey) as? Double == 0.25)
    }

    @Test("V4: a stored volume outside 0…1 is clamped on read, not trusted")
    func storedVolumeClampedOnRead() {
        let defaults = isolatedDefaults()
        defaults.set(7.0, forKey: SoundPreviewPlayer.volumeKey)
        #expect(makePlayer(defaults: defaults).volume == 1)
        defaults.set(-2.0, forKey: SoundPreviewPlayer.volumeKey)
        #expect(makePlayer(defaults: defaults).volume == 0)
    }

    // MARK: - Play

    @Test("P1: play() with a file makes a player at the preview volume, plays once, and reports the sound")
    func playWithFile() throws {
        let factory = Factory()
        let defaults = isolatedDefaults()
        let p = makePlayer(defaults: defaults, factory: factory)
        p.volume = 0.6
        p.play(.sunrise)
        let made = try #require(factory.players.first)
        #expect(factory.urls == [URL(fileURLWithPath: "/fake/sunrise.caf")], "asked for that sound's file")
        #expect(made.volume == Float(0.6))
        #expect(made.numberOfLoops == 0, "the preview plays the file once")
        #expect(made.playCalls == 1)
        #expect(made.stopCalls == 0, "a playing preview is not stopped")
        #expect(made.delegate != nil, "the end of the file must reach the player")
        #expect(p.playing == .sunrise)
    }

    @Test("P2: .system has no file of the app's — chosen, but nothing plays and no player is made")
    func systemDoesNotPlay() {
        let factory = Factory()
        let p = makePlayer(defaults: isolatedDefaults(), factory: factory)
        p.play(.system)
        #expect(factory.players.isEmpty, "no file, no player")
        #expect(p.playing == nil)
    }

    @Test("P2b: choosing .system while a preview is playing stops it")
    func systemStopsThePlayingOne() throws {
        let factory = Factory()
        let p = makePlayer(defaults: isolatedDefaults(), factory: factory)
        p.play(.dawn)
        let first = try #require(factory.players.first)
        p.play(.system)
        #expect(first.stopCalls == 1)
        #expect(p.playing == nil)
    }

    @Test("P3: a second sound replaces the first — the first is stopped, the second plays")
    func secondReplacesFirst() throws {
        let factory = Factory()
        let p = makePlayer(defaults: isolatedDefaults(), factory: factory)
        p.play(.dawn)
        p.play(.chime)
        #expect(factory.players.count == 2)
        let dawn = try #require(factory.players.first)
        let chime = try #require(factory.players.last)
        #expect(dawn.stopCalls == 1)
        #expect(chime.playCalls == 1)
        #expect(p.playing == .chime)
    }

    @Test("P4: the same sound again restarts from the top — a new player, the old one stopped")
    func sameSoundRestarts() throws {
        let factory = Factory()
        let p = makePlayer(defaults: isolatedDefaults(), factory: factory)
        p.play(.dawn)
        p.play(.dawn)
        #expect(factory.players.count == 2, "a fresh player each tap: from the top")
        #expect(factory.players[0].stopCalls == 1)
        #expect(factory.players[1].playCalls == 1)
        #expect(p.playing == .dawn)
    }

    @Test("P5: when the player refuses to play, nothing is reported as playing")
    func playRefused() throws {
        let factory = Factory()
        let p = SoundPreviewPlayer(defaults: isolatedDefaults(), fileURL: fakeURL, makePlayer: { url in
            let f = FakePlayer()
            f.playResult = false
            factory.players.append(f)
            return f
        })
        p.play(.dawn)
        let made = try #require(factory.players.first)
        #expect(made.playCalls == 1)
        #expect(p.playing == nil, "a refused play leaves no 'Playing' on the row")
        #expect(made.stopCalls == 1, "and the player is stopped on the way out")
    }

    @Test("P6: when making the player throws, nothing is reported as playing")
    func makeThrows() {
        let factory = Factory()
        factory.error = Boom()
        let p = makePlayer(defaults: isolatedDefaults(), factory: factory)
        p.play(.dawn)
        #expect(p.playing == nil)
    }

    @Test("P7: stop() stops the player and forgets what was playing")
    func stopStops() throws {
        let factory = Factory()
        let p = makePlayer(defaults: isolatedDefaults(), factory: factory)
        p.play(.dawn)
        let made = try #require(factory.players.first)
        p.stop()
        #expect(made.stopCalls == 1)
        #expect(p.playing == nil)
        // Stopping again is harmless.
        p.stop()
        #expect(made.stopCalls == 1, "a stopped player is let go of, not stopped twice")
    }

    // MARK: - The file ends

    @Test("F1: when the file ends the preview is over")
    func fileEnds() throws {
        let factory = Factory()
        let p = makePlayer(defaults: isolatedDefaults(), factory: factory)
        p.play(.dawn)
        let made = try #require(factory.players.first)
        p.previewDidFinish(made)
        #expect(p.playing == nil)
        #expect(made.stopCalls == 1)
    }

    @Test("F2: a late callback from a player that was already replaced is ignored")
    func lateCallbackIgnored() throws {
        let factory = Factory()
        let p = makePlayer(defaults: isolatedDefaults(), factory: factory)
        p.play(.dawn)
        p.play(.chime)
        let dawn = try #require(factory.players.first)
        p.previewDidFinish(dawn)
        #expect(p.playing == .chime, "the current preview is not touched")
        #expect(factory.players[1].stopCalls == 0)
    }

    @Test("F3: a callback with nothing playing is harmless")
    func callbackWithNothingPlaying() {
        let factory = Factory()
        let p = makePlayer(defaults: isolatedDefaults(), factory: factory)
        p.play(.dawn)
        let stray = FakePlayer()
        p.previewDidFinish(stray)
        #expect(p.playing == .dawn)
    }

    // MARK: - Volume while playing

    @Test("S1: changing the volume while a preview plays changes that preview at once")
    func volumeAppliesWhilePlaying() throws {
        let factory = Factory()
        let p = makePlayer(defaults: isolatedDefaults(), factory: factory)
        p.volume = 0.9
        p.play(.dawn)
        let made = try #require(factory.players.first)
        #expect(made.volume == Float(0.9))
        p.volume = 0.2
        #expect(made.volume == Float(0.2), "heard at once, not on the next tap")
        // And clamped on the way to the player too.
        p.volume = 3
        #expect(made.volume == 1)
    }

    @Test("S2: the app's file lookup finds the six bundled files and none for .system")
    func bundledLookup() {
        for sound in AlarmSound.allCases where sound != .system {
            #expect(SoundPreviewPlayer.bundledFileURL(sound) != nil, "\(sound).caf in Bundle.main")
        }
        #expect(SoundPreviewPlayer.bundledFileURL(.system) == nil)
    }
}
