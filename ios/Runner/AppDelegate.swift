import Flutter
import UIKit
import WidgetKit

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let appGroup = "group.com.example.keuangan"

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)

    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "FinoraChannels") else {
      return
    }
    let messenger = registrar.messenger()

    let widgetChannel = FlutterMethodChannel(
      name: "keuangan/widget",
      binaryMessenger: messenger
    )
    widgetChannel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "update":
        self?.syncWidgetData()
        result(nil)
      case "canPin", "pin":
        // iOS widgets are added from the system widget gallery.
        result(false)
      default:
        result(FlutterMethodNotImplemented)
      }
    }

    let securityChannel = FlutterMethodChannel(
      name: "keuangan/security",
      binaryMessenger: messenger
    )
    securityChannel.setMethodCallHandler { call, result in
      if call.method == "setSecure" {
        if let window = UIApplication.shared.connectedScenes
          .compactMap({ $0 as? UIWindowScene })
          .flatMap({ $0.windows })
          .first {
          window.isSecureCaptureProtected = true
        }
        result(nil)
      } else {
        result(FlutterMethodNotImplemented)
      }
    }
  }

  /// Copies the summary written by Flutter into the App Group store so the
  /// WidgetKit extension can read it.
  private func syncWidgetData() {
    let defaults = UserDefaults.standard
    guard let group = UserDefaults(suiteName: appGroup) else { return }
    group.set(
      defaults.string(forKey: "flutter.widget_balance_label") ?? "Rp 0",
      forKey: "widget_balance_label"
    )
    group.set(
      defaults.string(forKey: "flutter.widget_summary") ?? "Belum ada data",
      forKey: "widget_summary"
    )
    group.set(
      defaults.string(forKey: "flutter.widget_updated_at") ?? "",
      forKey: "widget_updated_at"
    )
    group.synchronize()
    WidgetCenter.shared.reloadAllTimelines()
  }
}
