import Flutter
import UIKit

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
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "AerviaItinerary") else { return }
    FlutterMethodChannel(name: "dev.aervia/itinerary", binaryMessenger: registrar.messenger())
      .setMethodCallHandler { call, result in
        guard call.method == "share", let text = call.arguments as? String else {
          result(FlutterMethodNotImplemented)
          return
        }
        let scene = UIApplication.shared.connectedScenes.compactMap { $0 as? UIWindowScene }
          .first { $0.activationState == .foregroundActive }
        guard var presenter = scene?.windows.first(where: { $0.isKeyWindow })?.rootViewController else {
          result(FlutterError(code: "unavailable", message: "Share sheet unavailable", details: nil))
          return
        }
        while let presented = presenter.presentedViewController { presenter = presented }
        let sheet = UIActivityViewController(activityItems: [text], applicationActivities: nil)
        sheet.popoverPresentationController?.sourceView = presenter.view
        sheet.popoverPresentationController?.sourceRect = CGRect(x: presenter.view.bounds.midX,
          y: presenter.view.bounds.maxY, width: 1, height: 1)
        presenter.present(sheet, animated: true) { result(nil) }
      }
  }
}
