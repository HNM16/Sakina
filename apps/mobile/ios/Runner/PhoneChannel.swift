import AVFoundation
import Flutter
import ImageIO
import Photos
import UIKit
import UniformTypeIdentifiers

/// The iPhone half of lib/src/phone.dart, on the channel 'sakina/phone'.
final class PhoneChannel: NSObject, UIDocumentInteractionControllerDelegate {
  private let channel: FlutterMethodChannel
  private var opened: UIDocumentInteractionController?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterMethodChannel(name: "sakina/phone", binaryMessenger: messenger)
    super.init()
    channel.setMethodCallHandler { [weak self] call, result in
      self?.handle(call, result: result)
    }
  }

  private func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    let arguments = call.arguments as? [String: Any] ?? [:]
    switch call.method {
    case "about":
      var answer: [String: String] = ["name": Self.modelName()]
      answer["attestation"] = UIDevice.current.identifierForVendor?.uuidString
      result(answer)
    case "keepOutOfBackups":
      keepOutOfBackups(arguments["path"] as? String, result: result)
    case "reduceTransparency":
      result(UIAccessibility.isReduceTransparencyEnabled)
    case "openFile":
      result(openFile(arguments["path"] as? String, mime: arguments["mime"] as? String))
    case "cleanJpeg":
      cleanJpeg(arguments, result: result)
    case "smallerPicture":
      smallerPicture(arguments, result: result)
    case "measure":
      measure(arguments, result: result)
    case "saveToGallery":
      saveToGallery(arguments, result: result)
    case "share":
      share(arguments["text"] as? String ?? "")
      result(nil)
    case "openWeb":
      openWeb(arguments["address"] as? String ?? "", result: result)
    case "openSettings":
      open(UIApplication.openSettingsURLString)
      result(nil)
    case "openAlertSettings":
      if #available(iOS 16.0, *) {
        open(UIApplication.openNotificationSettingsURLString)
      } else {
        open(UIApplication.openSettingsURLString)
      }
      result(nil)
    case "keepScreenOn":
      UIApplication.shared.isIdleTimerDisabled = arguments["on"] as? Bool ?? false
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }

  // MARK: - The phone's name

  /// iOS gives an identifier such as "iPhone15,4", not the name. A model that
  /// is not in the list is just "iPhone".
  private static func modelName() -> String {
    var system = utsname()
    uname(&system)
    let identifier = withUnsafeBytes(of: &system.machine) { bytes in
      String(decoding: bytes.prefix(while: { $0 != 0 }), as: UTF8.self)
    }
    return names[identifier] ?? UIDevice.current.model
  }

  /// The iPhones that run iOS 15 or later.
  private static let names: [String: String] = [
    "iPhone8,1": "iPhone 6s", "iPhone8,2": "iPhone 6s Plus", "iPhone8,4": "iPhone SE",
    "iPhone9,1": "iPhone 7", "iPhone9,3": "iPhone 7",
    "iPhone9,2": "iPhone 7 Plus", "iPhone9,4": "iPhone 7 Plus",
    "iPhone10,1": "iPhone 8", "iPhone10,4": "iPhone 8",
    "iPhone10,2": "iPhone 8 Plus", "iPhone10,5": "iPhone 8 Plus",
    "iPhone10,3": "iPhone X", "iPhone10,6": "iPhone X",
    "iPhone11,2": "iPhone XS", "iPhone11,4": "iPhone XS Max",
    "iPhone11,6": "iPhone XS Max", "iPhone11,8": "iPhone XR",
    "iPhone12,1": "iPhone 11", "iPhone12,3": "iPhone 11 Pro",
    "iPhone12,5": "iPhone 11 Pro Max", "iPhone12,8": "iPhone SE (2)",
    "iPhone13,1": "iPhone 12 mini", "iPhone13,2": "iPhone 12",
    "iPhone13,3": "iPhone 12 Pro", "iPhone13,4": "iPhone 12 Pro Max",
    "iPhone14,4": "iPhone 13 mini", "iPhone14,5": "iPhone 13",
    "iPhone14,2": "iPhone 13 Pro", "iPhone14,3": "iPhone 13 Pro Max",
    "iPhone14,6": "iPhone SE (3)", "iPhone14,7": "iPhone 14",
    "iPhone14,8": "iPhone 14 Plus", "iPhone15,2": "iPhone 14 Pro",
    "iPhone15,3": "iPhone 14 Pro Max", "iPhone15,4": "iPhone 15",
    "iPhone15,5": "iPhone 15 Plus", "iPhone16,1": "iPhone 15 Pro",
    "iPhone16,2": "iPhone 15 Pro Max", "iPhone17,3": "iPhone 16",
    "iPhone17,4": "iPhone 16 Plus", "iPhone17,1": "iPhone 16 Pro",
    "iPhone17,2": "iPhone 16 Pro Max", "iPhone17,5": "iPhone 16e",
    "iPhone18,3": "iPhone 17", "iPhone18,1": "iPhone 17 Pro",
    "iPhone18,2": "iPhone 17 Pro Max", "iPhone18,4": "iPhone Air",
    "iPhone18,5": "iPhone 17e",
  ]

  // MARK: - Backups

  private func keepOutOfBackups(_ path: String?, result: FlutterResult) {
    guard let path = path else {
      result(FlutterError(code: "unreadable", message: "no path", details: nil))
      return
    }
    var url = URL(fileURLWithPath: path)
    var values = URLResourceValues()
    values.isExcludedFromBackup = true
    do {
      try url.setResourceValues(values)
      result(nil)
    } catch {
      result(FlutterError(code: "unreadable", message: error.localizedDescription, details: nil))
    }
  }

  // MARK: - Opening a file

  /// Only files of the media cache are handed on.
  private func openFile(_ path: String?, mime: String?) -> Bool {
    guard let path = path,
      let caches = FileManager.default.urls(for: .cachesDirectory, in: .userDomainMask).first,
      let front = Self.frontController()
    else { return false }
    let file = URL(fileURLWithPath: path).resolvingSymlinksInPath()
    let media = caches.appendingPathComponent("media").resolvingSymlinksInPath()
    guard file.path.hasPrefix(media.path + "/"),
      FileManager.default.fileExists(atPath: file.path)
    else { return false }

    let controller = UIDocumentInteractionController(url: file)
    if let mime = mime, let type = UTType(mimeType: mime) {
      controller.uti = type.identifier
    }
    controller.delegate = self
    opened = controller
    if controller.presentPreview(animated: true) { return true }
    let view: UIView = front.view
    let middle = CGRect(x: view.bounds.midX, y: view.bounds.midY, width: 1, height: 1)
    return controller.presentOptionsMenu(from: middle, in: view, animated: true)
  }

  func documentInteractionControllerViewControllerForPreview(
    _ controller: UIDocumentInteractionController
  ) -> UIViewController {
    return Self.frontController() ?? UIViewController()
  }

  private static func frontController() -> UIViewController? {
    var controller = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }?
      .rootViewController
    while let next = controller?.presentedViewController {
      controller = next
    }
    return controller
  }

  // MARK: - Out of the app

  /// The phone's own sheet. It takes a text and nothing else.
  private func share(_ text: String) {
    guard !text.isEmpty, let front = Self.frontController() else { return }
    let sheet = UIActivityViewController(activityItems: [text], applicationActivities: nil)
    // Where it would hang from on a screen wide enough for that.
    sheet.popoverPresentationController?.sourceView = front.view
    front.present(sheet, animated: true)
  }

  /// Only addresses of the web go out.
  private func openWeb(_ address: String, result: @escaping FlutterResult) {
    guard let url = URL(string: address), let scheme = url.scheme?.lowercased(),
      scheme == "https" || scheme == "http", url.host?.isEmpty == false
    else {
      result(false)
      return
    }
    UIApplication.shared.open(url, options: [:]) { result($0) }
  }

  private func open(_ address: String) {
    guard let url = URL(string: address) else { return }
    UIApplication.shared.open(url)
  }

  // MARK: - Pictures and videos

  /// A new JPEG file made to be sent, with its width and height.
  private func smallerPicture(_ arguments: [String: Any], result: @escaping FlutterResult) {
    guard let path = arguments["path"] as? String,
      let longestSide = arguments["longestSide"] as? Int,
      let quality = arguments["quality"] as? Int,
      longestSide > 0, (1...100).contains(quality)
    else {
      result(FlutterError(code: "unreadable", message: "path, side and quality", details: nil))
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      let made = Self.smaller(path, longestSide: longestSide, quality: quality)
      DispatchQueue.main.async {
        if let made = made {
          result(made)
        } else {
          result(FlutterError(code: "unreadable", message: "not a picture", details: nil))
        }
      }
    }
  }

  private static func smaller(_ path: String, longestSide: Int, quality: Int) -> [String: Any]? {
    guard let picture = upright(path, longestSide: longestSide),
      let jpeg = picture.jpegData(compressionQuality: CGFloat(quality) / 100),
      let bytes = strip(jpeg), let file = keepReady(bytes)
    else { return nil }
    return [
      "path": file.path, "width": Int(picture.size.width), "height": Int(picture.size.height),
    ]
  }

  /// A picture that was made and never sent goes after a day. When it was made
  /// stands in its name.
  private static func keepReady(_ bytes: Data) -> URL? {
    let files = FileManager.default
    guard let caches = files.urls(for: .cachesDirectory, in: .userDomainMask).first else {
      return nil
    }
    let folder = caches.appendingPathComponent("ready")
    try? files.createDirectory(at: folder, withIntermediateDirectories: true)
    let now = Int(Date().timeIntervalSince1970)
    for name in (try? files.contentsOfDirectory(atPath: folder.path)) ?? [] {
      let made = Int(name.prefix { $0 != "-" }) ?? 0
      if made < now - 24 * 60 * 60 {
        try? files.removeItem(at: folder.appendingPathComponent(name))
      }
    }
    let file = folder.appendingPathComponent("\(now)-\(UUID().uuidString).jpg")
    do {
      try bytes.write(to: file)
      return file
    } catch {
      return nil
    }
  }

  /// How wide and high a picture or a video is as it is seen, and how long.
  private func measure(_ arguments: [String: Any], result: @escaping FlutterResult) {
    guard let path = arguments["path"] as? String else {
      result(nil)
      return
    }
    let video = arguments["video"] as? Bool ?? false
    DispatchQueue.global(qos: .userInitiated).async {
      let url = URL(fileURLWithPath: path)
      let answer: [String: Int]? = video ? Self.measureVideo(url) : Self.measurePicture(url)
      DispatchQueue.main.async { result(answer) }
    }
  }

  private static func measurePicture(_ url: URL) -> [String: Int]? {
    guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
      let about = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
      let width = about[kCGImagePropertyPixelWidth] as? Int,
      let height = about[kCGImagePropertyPixelHeight] as? Int
    else { return nil }
    // From 5 on it lies on its side.
    let lying = (about[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
    return ["width": lying ? height : width, "height": lying ? width : height]
  }

  private static func measureVideo(_ url: URL) -> [String: Int] {
    let film = AVURLAsset(url: url)
    var answer: [String: Int] = [:]
    let seconds = CMTimeGetSeconds(film.duration)
    if seconds.isFinite { answer["durationMs"] = Int(seconds * 1000) }
    if let track = film.tracks(withMediaType: .video).first {
      let seen = track.naturalSize.applying(track.preferredTransform)
      answer["width"] = Int(abs(seen.width))
      answer["height"] = Int(abs(seen.height))
    }
    return answer
  }

  // MARK: - The person's photos

  /// Only adds: the app does not see what else is there.
  private func saveToGallery(_ arguments: [String: Any], result: @escaping FlutterResult) {
    let mime = arguments["mime"] as? String ?? ""
    guard let path = arguments["path"] as? String,
      FileManager.default.fileExists(atPath: path),
      mime.hasPrefix("image/") || mime.hasPrefix("video/")
    else {
      result(FlutterError(code: "failed", message: "not a picture or a video", details: nil))
      return
    }
    let file = URL(fileURLWithPath: path)
    let name = arguments["name"] as? String
    PHPhotoLibrary.requestAuthorization(for: .addOnly) { allowed in
      guard allowed == .authorized || allowed == .limited else {
        DispatchQueue.main.async {
          result(FlutterError(code: "denied", message: "not allowed by the person", details: nil))
        }
        return
      }
      PHPhotoLibrary.shared().performChanges({
        let options = PHAssetResourceCreationOptions()
        options.originalFilename = name
        PHAssetCreationRequest.forAsset()
          .addResource(with: mime.hasPrefix("video/") ? .video : .photo, fileURL: file, options: options)
      }) { done, _ in
        DispatchQueue.main.async {
          result(done ? nil : FlutterError(code: "failed", message: "not written", details: nil))
        }
      }
    }
  }

  // MARK: - A clean JPEG

  private static let qualities: [CGFloat] = [0.85, 0.75, 0.65, 0.55, 0.45, 0.35]

  private func cleanJpeg(_ arguments: [String: Any], result: @escaping FlutterResult) {
    guard let path = arguments["path"] as? String,
      let longestSide = arguments["longestSide"] as? Int,
      let maxBytes = arguments["maxBytes"] as? Int,
      longestSide > 0, maxBytes > 0
    else {
      result(FlutterError(code: "unreadable", message: "path, side and size", details: nil))
      return
    }
    DispatchQueue.global(qos: .userInitiated).async {
      let answer: Any
      if var picture = Self.upright(path, longestSide: longestSide) {
        if let bytes = Self.fit(&picture, maxBytes: maxBytes) {
          answer = FlutterStandardTypedData(bytes: bytes)
        } else {
          answer = FlutterError(code: "too_large", message: "cannot be made to fit", details: nil)
        }
      } else {
        answer = FlutterError(code: "unreadable", message: "not a picture", details: nil)
      }
      DispatchQueue.main.async { result(answer) }
    }
  }

  /// Turned by its orientation and no longer than `longestSide`.
  private static func upright(_ path: String, longestSide: Int) -> UIImage? {
    let url = URL(fileURLWithPath: path) as CFURL
    let options: [CFString: Any] = [
      kCGImageSourceCreateThumbnailFromImageAlways: true,
      kCGImageSourceCreateThumbnailWithTransform: true,
      kCGImageSourceThumbnailMaxPixelSize: longestSide,
    ]
    guard let source = CGImageSourceCreateWithURL(url, nil),
      let image = CGImageSourceCreateThumbnailAtIndex(source, 0, options as CFDictionary)
    else { return nil }
    return redraw(UIImage(cgImage: image), size: CGSize(width: image.width, height: image.height))
  }

  /// Onto white, in sRGB, one pixel to a point.
  private static func redraw(_ image: UIImage, size: CGSize) -> UIImage {
    let format = UIGraphicsImageRendererFormat()
    format.scale = 1
    format.opaque = true
    format.preferredRange = .standard
    return UIGraphicsImageRenderer(size: size, format: format).image { context in
      UIColor.white.setFill()
      context.fill(CGRect(origin: .zero, size: size))
      image.draw(in: CGRect(origin: .zero, size: size))
    }
  }

  /// Lower quality first, then a smaller picture, until it fits.
  private static func fit(_ picture: inout UIImage, maxBytes: Int) -> Data? {
    while true {
      for quality in qualities {
        guard let jpeg = picture.jpegData(compressionQuality: quality),
          let bytes = strip(jpeg)
        else { return nil }
        if bytes.count <= maxBytes { return bytes }
      }
      let size = CGSize(
        width: (picture.size.width * 0.8).rounded(),
        height: (picture.size.height * 0.8).rounded())
      if size.width < 32 || size.height < 32 { return nil }
      picture = redraw(picture, size: size)
    }
  }

  /// Keeps only what draws the picture: every application segment but the JFIF
  /// header, and every comment, is left out. The same as JpegSegments.kt.
  private static func strip(_ jpeg: Data) -> Data? {
    let bytes = [UInt8](jpeg)
    guard bytes.count > 4, bytes[0] == 0xFF, bytes[1] == 0xD8 else { return nil }
    var out = Data([0xFF, 0xD8])
    var i = 2
    while i + 4 <= bytes.count, bytes[i] == 0xFF {
      let marker = bytes[i + 1]
      // From the start of the scan on it is picture data to the end.
      if marker == 0xDA { break }
      let end = i + 2 + (Int(bytes[i + 2]) << 8 | Int(bytes[i + 3]))
      if end > bytes.count { return nil }
      if !(0xE1...0xEF).contains(marker) && marker != 0xFE {
        out.append(contentsOf: bytes[i..<end])
      }
      i = end
    }
    out.append(contentsOf: bytes[i...])
    return out
  }
}
