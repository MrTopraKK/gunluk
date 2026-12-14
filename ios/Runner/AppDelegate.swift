import EventKit
import EventKitUI
import Flutter
import UIKit
import UserNotifications

@main
@objc class AppDelegate: FlutterAppDelegate, FlutterImplicitEngineDelegate {
  private let phoneCalendar = PhoneCalendarEditor()

  override func application(
    _ application: UIApplication,
    didFinishLaunchingWithOptions launchOptions: [UIApplication.LaunchOptionsKey: Any]?
  ) -> Bool {
    UNUserNotificationCenter.current().delegate = self as? UNUserNotificationCenterDelegate
    return super.application(application, didFinishLaunchingWithOptions: launchOptions)
  }

  func didInitializeImplicitFlutterEngine(_ engineBridge: FlutterImplicitEngineBridge) {
    GeneratedPluginRegistrant.register(with: engineBridge.pluginRegistry)
    let calendarChannel = FlutterMethodChannel(
      name: "com.example.gunluk/calendar",
      binaryMessenger: engineBridge.applicationRegistrar.messenger()
    )
    calendarChannel.setMethodCallHandler { [editor = self.phoneCalendar] call, result in
      editor.handle(call, result: result)
    }
  }
}

private final class PhoneCalendarEditor: NSObject, EKEventEditViewDelegate {
  private let eventStore = EKEventStore()

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    guard call.method == "openEditor" else {
      result(FlutterMethodNotImplemented)
      return
    }
    guard let args = call.arguments as? [String: Any],
      let title = args["title"] as? String,
      !title.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty,
      let start = (args["startMillis"] as? NSNumber)?.doubleValue,
      let end = (args["endMillis"] as? NSNumber)?.doubleValue,
      end > start,
      let allDay = args["allDay"] as? Bool
    else {
      result(FlutterError(code: "invalid_event", message: nil, details: nil))
      return
    }

    let showEditor = { [self] in
      let event = EKEvent(eventStore: eventStore)
      event.title = title
      event.isAllDay = allDay
      event.timeZone = .current
      event.startDate = Date(timeIntervalSince1970: start / 1000)
      event.endDate = Date(timeIntervalSince1970: end / 1000)
      present(event, result: result)
    }
    if #available(iOS 17.0, *) {
      showEditor()
    } else {
      eventStore.requestAccess(to: .event) { granted, _ in
        DispatchQueue.main.async {
          guard granted else {
            result(FlutterError(code: "calendar_permission", message: nil, details: nil))
            return
          }
          showEditor()
        }
      }
    }
  }

  private func present(_ event: EKEvent, result: @escaping FlutterResult) {
    let root = UIApplication.shared.connectedScenes
      .compactMap { $0 as? UIWindowScene }
      .flatMap { $0.windows }
      .first { $0.isKeyWindow }?.rootViewController
    guard let root, root.presentedViewController == nil else {
      result(FlutterError(code: "calendar_unavailable", message: nil, details: nil))
      return
    }

    let editor = EKEventEditViewController()
    editor.eventStore = eventStore
    editor.event = event
    editor.editViewDelegate = self
    root.present(editor, animated: true) {
      result(nil)
    }
  }

  func eventEditViewController(
    _ controller: EKEventEditViewController,
    didCompleteWith action: EKEventEditViewAction
  ) {
    controller.dismiss(animated: true)
  }
}
