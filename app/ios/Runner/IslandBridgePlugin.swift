import Flutter
import Foundation
import UIKit
import UserNotifications

#if canImport(ActivityKit)
import ActivityKit
#endif

/// Flutter MethodChannel plugin exposing iOS ActivityKit (Dynamic Island / Live Activities)
/// and UNUserNotificationCenter alerts.
final class IslandBridgePlugin: NSObject, FlutterPlugin {
  private static let channelName = "com.juheng.antigravity_island/native"
  private var latestPushTokenHex: String?

  static func register(with registrar: FlutterPluginRegistrar) {
    let channel = FlutterMethodChannel(name: channelName, binaryMessenger: registrar.messenger())
    let instance = IslandBridgePlugin()
    registrar.addMethodCallDelegate(instance, channel: channel)
  }

  func handle(_ call: FlutterMethodCall, result: @escaping FlutterResult) {
    switch call.method {
    case "getCapabilities":
      var liveEnabled = false
      if #available(iOS 16.2, *) {
        #if canImport(ActivityKit)
        liveEnabled = ActivityAuthorizationInfo().areActivitiesEnabled
        #endif
      }
      result([
        "platform": "ios",
        "supportsDynamicIsland": liveEnabled,
        "supportsFloatingOverlay": false,
        "liveActivitiesEnabled": liveEnabled,
        "note": "iOS system Live Activities disallow custom outer neon glow borders.",
      ])

    case "requestNotificationPermission":
      UNUserNotificationCenter.current().requestAuthorization(options: [.alert, .sound, .badge]) { granted, _ in
        DispatchQueue.main.async { result(granted) }
      }

    case "showEvent":
      guard let args = call.arguments as? [String: Any] else {
        result(FlutterError(code: "INVALID_ARGS", message: "Expected map payload", details: nil))
        return
      }
      showEvent(args)
      result(nil)

    case "dismiss":
      dismissAll()
      result(nil)

    case "getPushToken":
      result(latestPushTokenHex)

    default:
      result(FlutterMethodNotImplemented)
    }
  }

  private func showEvent(_ args: [String: Any]) {
    let state = makeContentState(from: args)

    if #available(iOS 16.2, *) {
      #if canImport(ActivityKit)
      if ActivityAuthorizationInfo().areActivitiesEnabled {
        let content = ActivityContent(state: state, staleDate: Date().addingTimeInterval(600))
        if let existing = Activity<IslandActivityAttributes>.activities.first {
          Task { await existing.update(content) }
        } else {
          do {
            let activity = try Activity<IslandActivityAttributes>.request(
              attributes: IslandActivityAttributes(source: "antigravity"),
              content: content,
              pushType: .token
            )
            Task {
              for await tokenData in activity.pushTokenUpdates {
                let hex = tokenData.map { String(format: "%02x", $0) }.joined()
                self.latestPushTokenHex = hex
              }
            }
          } catch {
            postFallbackNotification(state)
          }
        }
        return
      }
      #endif
    }

    postFallbackNotification(state)
  }

  private func dismissAll() {
    if #available(iOS 16.2, *) {
      #if canImport(ActivityKit)
      Task {
        for activity in Activity<IslandActivityAttributes>.activities {
          await activity.end(nil, dismissalPolicy: .immediate)
        }
      }
      #endif
    }
    UNUserNotificationCenter.current().removeAllDeliveredNotifications()
  }

  private func postFallbackNotification(_ state: IslandActivityAttributes.ContentState) {
    let content = UNMutableNotificationContent()
    content.title = state.title
    content.body = state.badgeText.isEmpty ? state.headline : "\(state.headline)  \(state.badgeText)"
    content.sound = .default
    let request = UNNotificationRequest(
      identifier: state.eventId.isEmpty ? UUID().uuidString : state.eventId,
      content: content,
      trigger: nil
    )
    UNUserNotificationCenter.current().add(request)
  }

  private func makeContentState(from args: [String: Any]) -> IslandActivityAttributes.ContentState {
    IslandActivityAttributes.ContentState(
      eventId: args["id"] as? String ?? "",
      kind: args["kind"] as? String ?? "pending",
      title: args["title"] as? String ?? "Antigravity 通知",
      headline: args["headline"] as? String ?? "",
      badgeText: args["badgeText"] as? String ?? "",
      ctaLabel: args["ctaLabel"] as? String ?? "去回复",
      compactLeading: args["compactLeading"] as? String ?? "等你拍板",
      compactTrailing: args["compactTrailing"] as? String ?? "",
      questionCount: args["questionCount"] as? Int ?? 0,
      conversationId: args["conversationId"] as? String ?? "",
      logoStyle: args["logoStyle"] as? String ?? "fullColor",
      isDark: args["isDark"] as? Bool ?? true
    )
  }
}
