import AVFoundation
import Flutter
import UIKit

/// The iPhone half of recording and playing voice messages, on 'sakina/voice'.
/// lib/src/voice/voice_channel.dart says what is asked and what is told.
///
/// A recording is AAC in .m4a, one channel, 16 kHz, 16 kbit/s. Both halves of
/// the app's phone code keep to that.
final class VoiceRecorder: NSObject, AVAudioRecorderDelegate, AVAudioPlayerDelegate {
  private static let sampleRate = 16_000
  private static let bitRate = 16_000

  /// Twenty times a second.
  private static let every = 0.05

  private var channel: FlutterMethodChannel?

  private var recorder: AVAudioRecorder?
  private var levels: Timer?

  /// The length of a recording the phone ended by itself, until Dart asks.
  private var ended: Int?

  private var player: AVAudioPlayer?
  private var playing = 0
  private var places: Timer?

  func attach(to registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "sakina/voice", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    self.channel = channel

    let centre = NotificationCenter.default
    centre.addObserver(
      self, selector: #selector(interruption(_:)),
      name: AVAudioSession.interruptionNotification, object: nil)
    centre.addObserver(
      self, selector: #selector(routeChanged(_:)),
      name: AVAudioSession.routeChangeNotification, object: nil)
  }

  func detach() {
    NotificationCenter.default.removeObserver(self)
    channel?.setMethodCallHandler(nil)
    channel = nil
    _ = endRecording(keep: true)
    endPlaying()
  }

  /// The app left the screen: nothing of it goes on.
  func stopped() {
    interrupted()
    pauseAndSay()
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any]
    do {
      switch call.method {
      case "permission":
        result(AVAudioSession.sharedInstance().recordPermission == .granted)
      case "askPermission":
        AVAudioSession.sharedInstance().requestRecordPermission { allowed in
          DispatchQueue.main.async { result(allowed) }
        }
      case "start":
        guard let path = arguments?["path"] as? String else { return result(Self.wrong()) }
        try start(URL(fileURLWithPath: path))
        result(nil)
      case "stop":
        result(stop())
      case "throwAway":
        _ = endRecording(keep: false)
        ended = nil
        result(nil)
      case "play":
        guard let id = arguments?["id"] as? Int, let path = arguments?["path"] as? String else {
          return result(Self.wrong())
        }
        let from = arguments?["ms"] as? Int ?? 0
        result(try play(id, URL(fileURLWithPath: path), from: from))
      case "pause", "stopPlaying":
        endPlaying()
        result(nil)
      case "seek":
        if let ms = arguments?["ms"] as? Int { player?.currentTime = Double(ms) / 1000 }
        result(nil)
      default:
        result(FlutterMethodNotImplemented)
      }
    } catch {
      result(Self.wrong())
    }
  }

  private static func wrong() -> FlutterError {
    return FlutterError(code: "voice", message: nil, details: nil)
  }

  private struct DidNotStart: Error {}

  // MARK: - Recording

  private func start(_ url: URL) throws {
    _ = endRecording(keep: false)
    endPlaying()
    ended = nil

    let session = AVAudioSession.sharedInstance()
    // Music of other apps stops here and goes on when the session is given back.
    try session.setCategory(.playAndRecord, mode: .default, options: [.allowBluetooth])
    // Without this the phone gives no touch under the finger while it records.
    try? session.setAllowHapticsAndSystemSoundsDuringRecording(true)
    try session.setActive(true)

    let settings: [String: Any] = [
      AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
      AVSampleRateKey: Self.sampleRate,
      AVNumberOfChannelsKey: 1,
      AVEncoderBitRateKey: Self.bitRate,
    ]
    let next: AVAudioRecorder
    do {
      next = try AVAudioRecorder(url: url, settings: settings)
      next.delegate = self
      next.isMeteringEnabled = true
      if !next.record() { throw DidNotStart() }
    } catch {
      giveBack()
      throw error
    }
    recorder = next
    keepAwake(true)
    levels = Timer.scheduledTimer(withTimeInterval: Self.every, repeats: true) { [weak self] _ in
      guard let self = self, let running = self.recorder else { return }
      running.updateMeters()
      let decibels = Double(running.peakPower(forChannel: 0))
      self.channel?.invokeMethod("level", arguments: ["peak": min(1, pow(10, decibels / 20))])
    }
  }

  /// What was said is kept in its file, and Dart is told.
  private func interrupted() {
    if recorder == nil { return }
    ended = endRecording(keep: true)
    channel?.invokeMethod("interrupted", arguments: nil)
  }

  private func stop() -> Int? {
    if recorder == nil {
      defer { ended = nil }
      return ended
    }
    return endRecording(keep: true)
  }

  /// Ends what is being recorded. Its length in milliseconds when it is kept.
  private func endRecording(keep: Bool) -> Int? {
    guard let running = recorder else { return nil }
    recorder = nil
    levels?.invalidate()
    levels = nil
    // Read before stopping: afterwards it is 0.
    let length = Int(running.currentTime * 1000)
    running.stop()
    if !keep { running.deleteRecording() }
    giveBack()
    keepAwake(false)
    return keep ? length : nil
  }

  func audioRecorderEncodeErrorDidOccur(_ recorder: AVAudioRecorder, error: Error?) {
    DispatchQueue.main.async { self.interrupted() }
  }

  // MARK: - Playing

  private func play(_ id: Int, _ url: URL, from: Int) throws -> Int {
    endPlaying()
    let session = AVAudioSession.sharedInstance()
    try session.setCategory(.playback, mode: .spokenAudio)
    try session.setActive(true)
    let next: AVAudioPlayer
    do {
      next = try AVAudioPlayer(contentsOf: url)
      next.delegate = self
      next.currentTime = Double(from) / 1000
      if !next.play() { throw DidNotStart() }
    } catch {
      giveBack()
      throw error
    }
    player = next
    playing = id
    keepAwake(true)
    places = Timer.scheduledTimer(withTimeInterval: Self.every, repeats: true) { [weak self] _ in
      guard let self = self, let running = self.player else { return }
      self.channel?.invokeMethod(
        "position", arguments: ["id": self.playing, "ms": Int(running.currentTime * 1000)])
    }
    return Int(next.duration * 1000)
  }

  /// The phone stops the sound; Dart is told where it stood.
  private func pauseAndSay() {
    guard let running = player else { return }
    let at = Int(running.currentTime * 1000)
    let id = playing
    endPlaying()
    channel?.invokeMethod("paused", arguments: ["id": id, "ms": at])
  }

  /// Pausing lets the player go: Dart says from where to go on.
  private func endPlaying() {
    guard let running = player else { return }
    player = nil
    places?.invalidate()
    places = nil
    running.stop()
    giveBack()
    if recorder == nil { keepAwake(false) }
  }

  func audioPlayerDidFinishPlaying(_ finished: AVAudioPlayer, successfully flag: Bool) {
    DispatchQueue.main.async {
      if finished !== self.player { return }
      let id = self.playing
      self.endPlaying()
      self.channel?.invokeMethod(flag ? "finished" : "failed", arguments: ["id": id])
    }
  }

  func audioPlayerDecodeErrorDidOccur(_ broken: AVAudioPlayer, error: Error?) {
    DispatchQueue.main.async {
      if broken !== self.player { return }
      let id = self.playing
      self.endPlaying()
      self.channel?.invokeMethod("failed", arguments: ["id": id])
    }
  }

  // MARK: - What the phone does

  /// A call, or another app that takes the sound.
  @objc private func interruption(_ notification: Notification) {
    guard
      let raw = notification.userInfo?[AVAudioSessionInterruptionTypeKey] as? UInt,
      AVAudioSession.InterruptionType(rawValue: raw) == .began
    else { return }
    DispatchQueue.main.async { self.stopped() }
  }

  /// Headphones taken out: the voice does not go on aloud.
  @objc private func routeChanged(_ notification: Notification) {
    guard
      let raw = notification.userInfo?[AVAudioSessionRouteChangeReasonKey] as? UInt,
      AVAudioSession.RouteChangeReason(rawValue: raw) == .oldDeviceUnavailable
    else { return }
    DispatchQueue.main.async { self.pauseAndSay() }
  }

  private func giveBack() {
    try? AVAudioSession.sharedInstance().setActive(false, options: .notifyOthersOnDeactivation)
  }

  /// While a voice is taken or played, the screen stays on and nothing locks.
  private func keepAwake(_ wanted: Bool) {
    UIApplication.shared.isIdleTimerDisabled = wanted
  }
}
