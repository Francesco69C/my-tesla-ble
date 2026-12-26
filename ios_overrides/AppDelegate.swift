import UIKit
import Flutter
import TeslaCrypto

@main
@objc class AppDelegate: FlutterAppDelegate {
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    let controller = window?.rootViewController as! FlutterViewController
    let channel = FlutterMethodChannel(name: "com.mytesla/crypto", binaryMessenger: controller.binaryMessenger)

    channel.setMethodCallHandler { (call: FlutterMethodCall, result: @escaping FlutterResult) in
      var error: NSError?
      switch call.method {
      case "generateKey":
        let pem = TeslacryptoGeneratePrivateKeyPEM(&error)
        if let err = error { result(FlutterError(code: "KEY_ERR", message: err.localizedDescription, details: nil)) }
        else { result(pem) }

      case "buildAddKey":
        guard let args = call.arguments as? [String: Any], let pem = args["privateKey"] as? String else { return }
        let data = TeslacryptoBuildAddKeyPayload(pem, &error)
        if let err = error { result(FlutterError(code: "PAIR_ERR", message: err.localizedDescription, details: nil)) }
        else { result(FlutterStandardTypedData(bytes: data!)) }

      case "buildClosure":
        guard let args = call.arguments as? [String: Any], let target = args["target"] as? String else { return }
        let data = TeslacryptoBuildClosurePayload(target, &error)
        if let err = error { result(FlutterError(code: "CMD_ERR", message: err.localizedDescription, details: nil)) }
        else { result(FlutterStandardTypedData(bytes: data!)) }

      default:
        result(FlutterMethodNotImplemented)
      }
    }

    GeneratedPluginRegistrant.register(with: self)
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }
}
