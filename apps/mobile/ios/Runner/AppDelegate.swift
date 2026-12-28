import Flutter
import UIKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var phone: PhoneChannel?
  private var network: PhoneNetwork?
  private let voice = VoiceRecorder()
  private let codes = QrCamera()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    // An app with scenes is told this way when it leaves the screen.
    NotificationCenter.default.addObserver(
      self, selector: #selector(stopped), name: UIApplication.didEnterBackgroundNotification,
      object: nil)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let messenger = engineBridge.applicationRegistrar.messenger()
    phone = PhoneChannel(messenger: messenger)
    network = PhoneNetwork(messenger: messenger)
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SakinaVoice") {
      voice.attach(to: registrar)
    }
    if let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "SakinaScan") {
      codes.attach(to: registrar)
    }
  }

  @objc private func stopped() {
    voice.stopped()
    codes.stopped()
  }
}
