import Flutter
import UIKit

public class AppLogKitPlugin: NSObject, FlutterPlugin {
  public static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(
      name: "app_log_kit",
      binaryMessenger: registrar.messenger()
    )
    let instance = AppLogKitPlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  public func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "installIosCollectors" else {
      result(FlutterMethodNotImplemented)
      return
    }

    let arguments = call.arguments as? [String: Any]
    let collectUncaughtExceptions =
      arguments?["collectUncaughtExceptions"] as? Bool ?? true
    let collectMetricKitDiagnostics =
      arguments?["collectMetricKitDiagnostics"] as? Bool ?? true

    AppLogIosCollector.shared.install(
      collectUncaughtExceptions: collectUncaughtExceptions,
      collectMetricKitDiagnostics: collectMetricKitDiagnostics
    )

    result(nil)
  }
}
