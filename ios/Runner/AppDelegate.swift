import Flutter
import UIKit
import WidgetKit

final class WidgetBridge {
  static let shared = WidgetBridge()
  var channel: FlutterMethodChannel?
  var pendingAction: String?

  func send(_ action: String) {
    if let channel = channel {
      channel.invokeMethod("launchAction", arguments: action)
    } else {
      pendingAction = action
    }
  }

  func handle(url: URL) {
    guard url.scheme == "finora" else { return }
    let components = URLComponents(url: url, resolvingAgainstBaseURL: false)
    let isQuickAdd = components?.host == "quick-add" || url.path == "/quick-add"
    guard isQuickAdd else { return }
    let kind = components?.queryItems?.first(where: { $0.name == "kind" })?.value
    send(kind == "income" ? "quick_add_income" : "quick_add_expense")
  }
}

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
    WidgetBridge.shared.channel = widgetChannel
    widgetChannel.setMethodCallHandler { [weak self] call, result in
      switch call.method {
      case "update":
        self?.syncWidgetData()
        result(nil)
      case "canPin", "pin":
        // iOS widgets are added from the system widget gallery.
        result(false)
      case "getLaunchAction":
        let action = WidgetBridge.shared.pendingAction
        WidgetBridge.shared.pendingAction = nil
        result(action)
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
        let enabled = (call.arguments as? Bool) ?? false
        if let window = UIApplication.shared.connectedScenes
          .compactMap({ $0 as? UIWindowScene })
          .flatMap({ $0.windows })
          .first,
          window.responds(to: NSSelectorFromString("isSecureCaptureProtected")) {
          window.setValue(enabled, forKey: "isSecureCaptureProtected")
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
    let keys = [
      "widget_balance_value",
      "widget_balance_label",
      "widget_summary",
      "widget_today_income",
      "widget_today_expense",
      "widget_month_income",
      "widget_month_expense",
      "widget_chart_income",
      "widget_chart_expense",
      "widget_chart_labels",
      "widget_style",
      "widget_updated_at"
    ]
    for key in keys {
      if let value = defaults.object(forKey: "flutter.\(key)") {
        group.set(value, forKey: key)
      }
    }
    group.set(
      defaults.bool(forKey: "flutter.widget_balance_hidden"),
      forKey: "widget_balance_hidden"
    )
    group.synchronize()
    WidgetCenter.shared.reloadAllTimelines()
  }
}
