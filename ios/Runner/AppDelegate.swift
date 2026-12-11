import Flutter
import UIKit
import UserNotifications
#if canImport(firebase_messaging)
import firebase_messaging
#endif

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private var reminders: FlutterMethodChannel?
  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    #if canImport(firebase_messaging)
    FLTFirebaseMessagingPlugin.configureNotificationCenterDelegate()
    #endif
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    guard let registrar = engineBridge.pluginRegistry.registrar(forPlugin: "OceanReminders") else { return }
    let channel = FlutterMethodChannel(name: "ocean/appointment_reminders", binaryMessenger: registrar.messenger())
    reminders = channel
    channel.setMethodCallHandler { call, result in
      let center = UNUserNotificationCenter.current()
      let args = call.arguments as? [String: Any] ?? [:]
      let id = args["id"] as? String ?? ""
      let prefix = "ocean-appointment-"
      switch call.method {
      case "schedule":
        guard UUID(uuidString: id) != nil,
              let time = args["when"] as? NSNumber,
              let start = args["startsAt"] as? NSNumber,
              time.doubleValue < start.doubleValue else { result(false); return }
        center.requestAuthorization(options: [.alert, .sound]) { allowed, _ in
          let interval = time.doubleValue / 1000 - Date().timeIntervalSince1970
          guard allowed, interval > 0 else { DispatchQueue.main.async { result(false) }; return }
          let content = UNMutableNotificationContent()
          content.title = "Tu cita de Ocean se acerca"
          content.body = "Abre Mis citas para confirmar el horario y estado actualizado."
          content.sound = .default
          let request = UNNotificationRequest(identifier: prefix + id, content: content,
              trigger: UNTimeIntervalNotificationTrigger(timeInterval: max(1, interval), repeats: false))
          center.add(request) { error in DispatchQueue.main.async { result(error == nil) } }
        }
      case "cancel":
        if UUID(uuidString: id) != nil {
          center.removePendingNotificationRequests(withIdentifiers: [prefix + id])
          center.removeDeliveredNotifications(withIdentifiers: [prefix + id])
        }
        result(nil)
      case "cancelAll":
        center.getPendingNotificationRequests { requests in
          center.removePendingNotificationRequests(withIdentifiers: requests.map { $0.identifier }.filter { $0.hasPrefix(prefix) })
          center.getDeliveredNotifications { items in
            center.removeDeliveredNotifications(withIdentifiers: items.map { $0.request.identifier }.filter { $0.hasPrefix(prefix) })
            DispatchQueue.main.async { result(nil) }
          }
        }
      default: result(FlutterMethodNotImplemented)
      }
    }
  }
}

