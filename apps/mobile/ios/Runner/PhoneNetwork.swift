import Flutter
import Foundation
import Network

/// The iPhone half of lib/src/network.dart, on 'sakina/network': says 'none',
/// 'wifi' or 'mobile' whenever the network the phone uses is another one, also
/// when it goes from one Wi-Fi to the next.
final class PhoneNetwork: NSObject, FlutterStreamHandler {
  private let channel: FlutterEventChannel
  private var monitor: NWPathMonitor?

  /// The network that was said last, by its word and the way out of it.
  private var said: String?

  init(messenger: FlutterBinaryMessenger) {
    channel = FlutterEventChannel(name: "sakina/network", binaryMessenger: messenger)
    super.init()
    channel.setStreamHandler(self)
  }

  func onListen(
    withArguments arguments: Any?, eventSink events: @escaping FlutterEventSink
  ) -> FlutterError? {
    stop()
    let monitor = NWPathMonitor()
    monitor.pathUpdateHandler = { [weak self, weak monitor] path in
      guard let self = self, let monitor = monitor, self.monitor === monitor else { return }
      let word = Self.word(for: path)
      let network = "\(word) \(path.gateways)"
      if network == self.said { return }
      self.said = network
      events(word)
    }
    self.monitor = monitor
    monitor.start(queue: .main)
    return nil
  }

  func onCancel(withArguments arguments: Any?) -> FlutterError? {
    stop()
    return nil
  }

  private func stop() {
    monitor?.cancel()
    monitor = nil
    said = nil
  }

  private static func word(for path: NWPath) -> String {
    guard path.status == .satisfied else { return "none" }
    if path.usesInterfaceType(.wifi) || path.usesInterfaceType(.wiredEthernet) { return "wifi" }
    if path.usesInterfaceType(.cellular) { return "mobile" }
    // The app counts what it does not know as a mobile network.
    return "unknown"
  }
}
