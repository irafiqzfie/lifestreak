import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    FlutterMethodChannel(
      name: "lifestreak/widget", binaryMessenger: engineBridge.applicationRegistrar.messenger()
    ).setMethodCallHandler(handleWidgetCall)
  }

  /// The iPhone's side of `lib/features/home_widget/widget_service.dart`.
  private func handleWidgetCall(_ call: FlutterMethodCall, _ result: FlutterResult) {
    switch call.method {
    case "taps":
      result(Shelf.taps)
    case "show":
      guard let given = call.arguments as? [String: Any],
        let picture = given["picture"] as? String,
        let handled = given["handled"] as? [String: Bool]
      else { return result(FlutterError(code: "arguments", message: nil, details: nil)) }
      Shelf.picture = picture
      // Anything tapped since then stays for the next time.
      Shelf.taps = Shelf.taps.filter { handled[$0.key] != $0.value }
      // The app plans the reminders itself.
      Shelf.reminders = nil
      WidgetCenter.shared.reloadAllTimelines()
      result(nil)
    default:
      result(FlutterMethodNotImplemented)
    }
  }
}
