import AVFoundation
import Flutter
import UIKit

/// The iPhone half of the page that reads a code, on 'sakina/scan'.
///
/// The camera draws into a Flutter texture and the phone's own reader looks for
/// a code in the same frames. Nothing leaves the phone.
final class QrCamera: NSObject {
  private var channel: FlutterMethodChannel?
  private var textures: FlutterTextureRegistry?
  private var run: CodeCamera?

  /// How bright the screen was before it was turned up for a code.
  private var brightnessBefore: CGFloat?

  func attach(to registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: "sakina/scan", binaryMessenger: registrar.messenger())
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
    self.channel = channel
    textures = registrar.textures()
  }

  func detach() {
    stopped()
    channel?.setMethodCallHandler(nil)
    channel = nil
    textures = nil
  }

  /// The app left the screen: nothing of it goes on.
  func stopped() {
    run?.close()
    run = nil
    bright(false)
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "permission":
      if AVCaptureDevice.default(for: .video) == nil {
        result("none")
      } else {
        result(AVCaptureDevice.authorizationStatus(for: .video) == .authorized ? "granted" : "no")
      }
    case "ask":
      // Where the answer was "no" before, the phone does not ask again.
      AVCaptureDevice.requestAccess(for: .video) { granted in
        DispatchQueue.main.async { result(granted) }
      }
    case "start":
      run?.close()
      run = nil
      guard let textures = textures,
        AVCaptureDevice.authorizationStatus(for: .video) == .authorized
      else {
        result(FlutterError(code: "camera", message: "not allowed", details: nil))
        return
      }
      let camera = CodeCamera(textures: textures) { [weak self] text in
        self?.channel?.invokeMethod("code", arguments: text)
      }
      run = camera
      camera.open { [weak self] opened in
        if opened {
          result([
            "texture": camera.id,
            "width": 720,
            "height": 1280,
            "turns": Self.turns(),
          ])
        } else {
          camera.close()
          if self?.run === camera { self?.run = nil }
          result(FlutterError(code: "camera", message: "did not open", details: nil))
        }
      }
    case "stop":
      run?.close()
      run = nil
      result(nil)
    case "turns":
      result(Self.turns())
    case "bright":
      bright((call.arguments as? [String: Any])?["on"] as? Bool == true)
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func bright(_ on: Bool) {
    if on {
      if brightnessBefore == nil { brightnessBefore = UIScreen.main.brightness }
      UIScreen.main.brightness = 1
    } else if let before = brightnessBefore {
      UIScreen.main.brightness = before
      brightnessBefore = nil
    }
  }

  /// Quarter turns that stand the upright picture right as the phone is held.
  private static func turns() -> Int {
    let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }.first
    switch scene?.interfaceOrientation {
    case .landscapeRight: return 3
    case .portraitUpsideDown: return 2
    case .landscapeLeft: return 1
    default: return 0
    }
  }
}

/// One run of the camera, from `open` to `close`.
private final class CodeCamera: NSObject, FlutterTexture,
  AVCaptureVideoDataOutputSampleBufferDelegate, AVCaptureMetadataOutputObjectsDelegate
{
  private(set) var id: Int64 = 0

  private let textures: FlutterTextureRegistry
  private let found: (String) -> Void
  private let session = AVCaptureSession()
  private let queue = DispatchQueue(label: "sakina.codes")
  private let lock = NSLock()

  /// The frame to be drawn next, guarded by `lock`.
  private var latest: CVPixelBuffer?

  /// Read and written on the main thread.
  private var closed = false

  init(textures: FlutterTextureRegistry, found: @escaping (String) -> Void) {
    self.textures = textures
    self.found = found
    super.init()
    id = textures.register(self)
  }

  /// Answers on the main thread, once.
  func open(_ answer: @escaping (Bool) -> Void) {
    queue.async {
      let opened = self.setUp()
      if opened { self.session.startRunning() }
      DispatchQueue.main.async { answer(opened && !self.closed) }
    }
  }

  private func setUp() -> Bool {
    let back = AVCaptureDevice.default(.builtInWideAngleCamera, for: .video, position: .back)
    guard let device = back ?? AVCaptureDevice.default(for: .video),
      let input = try? AVCaptureDeviceInput(device: device)
    else { return false }

    session.beginConfiguration()
    defer { session.commitConfiguration() }
    if session.canSetSessionPreset(.hd1280x720) { session.sessionPreset = .hd1280x720 }

    let pictures = AVCaptureVideoDataOutput()
    pictures.videoSettings = [
      kCVPixelBufferPixelFormatTypeKey as String: kCVPixelFormatType_32BGRA
    ]
    pictures.alwaysDiscardsLateVideoFrames = true
    pictures.setSampleBufferDelegate(self, queue: queue)
    let codes = AVCaptureMetadataOutput()

    guard session.canAddInput(input) else { return false }
    session.addInput(input)
    guard session.canAddOutput(pictures), session.canAddOutput(codes) else { return false }
    session.addOutput(pictures)
    session.addOutput(codes)

    // Both are asked only once the outputs belong to the session.
    guard codes.availableMetadataObjectTypes.contains(.qr) else { return false }
    codes.metadataObjectTypes = [.qr]
    codes.setMetadataObjectsDelegate(self, queue: .main)
    if let line = pictures.connection(with: .video), line.isVideoOrientationSupported {
      line.videoOrientation = .portrait
    }
    return true
  }

  func close() {
    if closed { return }
    closed = true
    textures.unregisterTexture(id)
    queue.async {
      if self.session.isRunning { self.session.stopRunning() }
    }
  }

  func copyPixelBuffer() -> Unmanaged<CVPixelBuffer>? {
    lock.lock()
    defer { lock.unlock() }
    guard let latest = latest else { return nil }
    return Unmanaged.passRetained(latest)
  }

  func captureOutput(
    _ output: AVCaptureOutput, didOutput sampleBuffer: CMSampleBuffer,
    from connection: AVCaptureConnection
  ) {
    guard let frame = CMSampleBufferGetImageBuffer(sampleBuffer) else { return }
    lock.lock()
    latest = frame
    lock.unlock()
    DispatchQueue.main.async {
      if !self.closed { self.textures.textureFrameAvailable(self.id) }
    }
  }

  func metadataOutput(
    _ output: AVCaptureMetadataOutput, didOutput metadataObjects: [AVMetadataObject],
    from connection: AVCaptureConnection
  ) {
    if closed { return }
    for object in metadataObjects {
      if let code = object as? AVMetadataMachineReadableCodeObject, let text = code.stringValue {
        found(text)
        return
      }
    }
  }
}
