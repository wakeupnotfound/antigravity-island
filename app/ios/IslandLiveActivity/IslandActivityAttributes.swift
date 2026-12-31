import ActivityKit
import Foundation

/// Shared ActivityAttributes compiled into both the Runner target and the
/// IslandLiveActivity Widget Extension target.
struct IslandActivityAttributes: ActivityAttributes {
  struct ContentState: Codable, Hashable {
    var eventId: String
    var kind: String // "pending" | "completed" | "error" | "canceled"
    var title: String
    var headline: String
    var badgeText: String
    var ctaLabel: String
    var compactLeading: String
    var compactTrailing: String
    var questionCount: Int
    var conversationId: String
    var logoStyle: String // "fullColor" | "zenith" | "graphite"
    var isDark: Bool
  }

  var source: String
}
