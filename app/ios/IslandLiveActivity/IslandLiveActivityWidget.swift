import ActivityKit
import SwiftUI
import WidgetKit

/// Authentic iOS ActivityKit / WidgetKit Dynamic Island & Lock Screen presentation
/// styled after Vitra glass + Sync Status Toast with the Antigravity arch icon
/// (`fullColor` | `zenith` | `graphite`) and automatic light/dark tile distinction.
struct IslandLiveActivityWidget: Widget {
  var body: some WidgetConfiguration {
    ActivityConfiguration(for: IslandActivityAttributes.self) { context in
      LockScreenBannerView(state: context.state)
        .widgetURL(replyURL(for: context.state))
        .activityBackgroundTint(
          context.state.isDark
            ? Color(red: 0.06, green: 0.07, blue: 0.09).opacity(0.92)
            : Color.white.opacity(0.92)
        )
        .activitySystemActionForegroundColor(
          context.state.isDark
            ? Color(red: 0.96, green: 0.96, blue: 0.95)
            : Color(red: 0.05, green: 0.06, blue: 0.08)
        )
    } dynamicIsland: { context in
      DynamicIsland {
        DynamicIslandExpandedRegion(.leading) {
          HStack(spacing: 8) {
            AntigravityIconTileView(
              logoStyle: context.state.logoStyle,
              isDark: true,
              size: 28
            )
            VStack(alignment: .leading, spacing: 1) {
              Text("Antigravity")
                .font(.caption.weight(.semibold))
                .foregroundStyle(Color(red: 0.96, green: 0.96, blue: 0.95))
              Text(subtitleText(for: context.state.kind))
                .font(.caption2)
                .foregroundStyle(Color.white.opacity(0.62))
                .lineLimit(1)
            }
          }
        }
        DynamicIslandExpandedRegion(.trailing) {
          StatusDotPill(
            kind: context.state.kind,
            label: statusPillText(for: context.state),
            isDark: true
          )
        }
        DynamicIslandExpandedRegion(.bottom) {
          VStack(alignment: .leading, spacing: 10) {
            Rectangle()
              .fill(
                LinearGradient(
                  colors: [Color.white.opacity(0.28), Color.white.opacity(0.08)],
                  startPoint: .leading,
                  endPoint: .trailing
                )
              )
              .frame(height: 1)

            Text(context.state.headline)
              .font(.subheadline.weight(.semibold))
              .foregroundStyle(Color(red: 0.96, green: 0.96, blue: 0.95))
              .lineLimit(2)

            if let url = replyURL(for: context.state) {
              Link(destination: url) {
                VitraPillCTA(label: context.state.ctaLabel, height: 38, isDark: true)
              }
            }
          }
          .padding(.top, 4)
        }
      } compactLeading: {
        HStack(spacing: 6) {
          AntigravityArchGlyph(logoStyle: context.state.logoStyle, isDark: true)
            .frame(width: 17, height: 17)
          Text(context.state.compactLeading)
            .font(.caption2.weight(.medium))
            .foregroundStyle(Color(red: 0.96, green: 0.96, blue: 0.95))
            .lineLimit(1)
        }
      } compactTrailing: {
        Text(context.state.compactTrailing)
          .font(.caption.weight(.semibold).monospacedDigit())
          .foregroundStyle(.white)
          .lineLimit(1)
      } minimal: {
        AntigravityArchGlyph(logoStyle: context.state.logoStyle, isDark: true)
          .frame(width: 17, height: 17)
      }
      .widgetURL(replyURL(for: context.state))
      .keylineTint(Color.white.opacity(0.55))
    }
  }
}

private struct LockScreenBannerView: View {
  let state: IslandActivityAttributes.ContentState

  var body: some View {
    let dark = state.isDark
    let primaryInk = dark
      ? Color(red: 0.96, green: 0.96, blue: 0.95)
      : Color(red: 0.05, green: 0.06, blue: 0.08)
    let mutedInk = dark ? Color.white.opacity(0.6) : Color.black.opacity(0.55)

    VStack(alignment: .leading, spacing: 12) {
      HStack(spacing: 10) {
        AntigravityIconTileView(logoStyle: state.logoStyle, isDark: dark, size: 32)
        VStack(alignment: .leading, spacing: 2) {
          Text("Antigravity")
            .font(.caption.weight(.semibold))
            .foregroundStyle(primaryInk)
          Text(subtitleText(for: state.kind))
            .font(.caption2)
            .foregroundStyle(mutedInk)
            .lineLimit(1)
        }
        Spacer(minLength: 4)
        StatusDotPill(kind: state.kind, label: statusPillText(for: state), isDark: dark)
      }

      Rectangle()
        .fill(
          LinearGradient(
            colors: dark
              ? [Color.white.opacity(0.28), Color.white.opacity(0.08)]
              : [Color.black.opacity(0.14), Color.black.opacity(0.03)],
            startPoint: .leading,
            endPoint: .trailing
          )
        )
        .frame(height: 1)

      Text(state.headline)
        .font(.headline.weight(.semibold))
        .foregroundStyle(primaryInk)
        .lineLimit(2)

      if let url = replyURL(for: state) {
        Link(destination: url) {
          VitraPillCTA(label: state.ctaLabel, height: 42, isDark: dark)
        }
      }
    }
    .padding(16)
    .overlay(
      RoundedRectangle(cornerRadius: 22, style: .continuous)
        .stroke(dark ? Color.white.opacity(0.22) : Color.black.opacity(0.10), lineWidth: 1)
    )
  }
}

private struct AntigravityIconTileView: View {
  let logoStyle: String
  let isDark: Bool
  let size: CGFloat

  var body: some View {
    ZStack {
      RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
        .fill(isDark ? Color(red: 0.02, green: 0.03, blue: 0.04) : Color.white)
        .overlay(
          RoundedRectangle(cornerRadius: size * 0.27, style: .continuous)
            .stroke(isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.08), lineWidth: 0.9)
        )
      AntigravityArchGlyph(logoStyle: logoStyle, isDark: isDark)
        .frame(width: size * 0.72, height: size * 0.72)
    }
    .frame(width: size, height: size)
  }
}

private struct AntigravityArchShape: Shape {
  func path(in rect: CGRect) -> Path {
    let w = rect.width
    let h = rect.height
    var path = Path()
    path.move(to: CGPoint(x: w * 0.50, y: h * 0.11))
    path.addCurve(
      to: CGPoint(x: w * 0.76, y: h * 0.58),
      control1: CGPoint(x: w * 0.62, y: h * 0.11),
      control2: CGPoint(x: w * 0.69, y: h * 0.34)
    )
    path.addCurve(
      to: CGPoint(x: w * 0.86, y: h * 0.84),
      control1: CGPoint(x: w * 0.80, y: h * 0.70),
      control2: CGPoint(x: w * 0.88, y: h * 0.78)
    )
    path.addCurve(
      to: CGPoint(x: w * 0.69, y: h * 0.78),
      control1: CGPoint(x: w * 0.83, y: h * 0.90),
      control2: CGPoint(x: w * 0.74, y: h * 0.86)
    )
    path.addCurve(
      to: CGPoint(x: w * 0.50, y: h * 0.59),
      control1: CGPoint(x: w * 0.63, y: h * 0.69),
      control2: CGPoint(x: w * 0.59, y: h * 0.59)
    )
    path.addCurve(
      to: CGPoint(x: w * 0.31, y: h * 0.78),
      control1: CGPoint(x: w * 0.41, y: h * 0.59),
      control2: CGPoint(x: w * 0.37, y: h * 0.69)
    )
    path.addCurve(
      to: CGPoint(x: w * 0.14, y: h * 0.84),
      control1: CGPoint(x: w * 0.26, y: h * 0.86),
      control2: CGPoint(x: w * 0.17, y: h * 0.90)
    )
    path.addCurve(
      to: CGPoint(x: w * 0.24, y: h * 0.58),
      control1: CGPoint(x: w * 0.12, y: h * 0.78),
      control2: CGPoint(x: w * 0.20, y: h * 0.70)
    )
    path.addCurve(
      to: CGPoint(x: w * 0.50, y: h * 0.11),
      control1: CGPoint(x: w * 0.31, y: h * 0.34),
      control2: CGPoint(x: w * 0.38, y: h * 0.11)
    )
    path.closeSubpath()
    return path
  }
}

private struct AntigravityArchGlyph: View {
  let logoStyle: String
  let isDark: Bool

  var body: some View {
    switch logoStyle {
    case "zenith":
      AntigravityArchShape()
        .fill(
          LinearGradient(
            colors: [
              Color(red: 0.92, green: 0.96, blue: 1.0),
              Color(red: 0.49, green: 0.72, blue: 1.0),
              Color(red: 0.20, green: 0.47, blue: 1.0),
            ],
            startPoint: .top,
            endPoint: .bottom
          )
        )
    case "graphite":
      AntigravityArchShape()
        .fill(
          LinearGradient(
            colors: isDark
              ? [Color(red: 0.95, green: 0.96, blue: 0.97), Color(red: 0.35, green: 0.38, blue: 0.42)]
              : [Color(red: 0.82, green: 0.84, blue: 0.86), Color(red: 0.28, green: 0.30, blue: 0.34)],
            startPoint: .top,
            endPoint: .bottom
          )
        )
    default:
      AntigravityArchShape()
        .fill(
          LinearGradient(
            colors: [
              Color(red: 0.96, green: 0.72, blue: 0.15),
              Color(red: 0.30, green: 0.83, blue: 0.48),
              Color(red: 0.22, green: 0.46, blue: 1.0),
            ],
            startPoint: .topLeading,
            endPoint: .bottomTrailing
          )
        )
    }
  }
}

private struct VitraPillCTA: View {
  let label: String
  let height: CGFloat
  let isDark: Bool

  var body: some View {
    HStack {
      Spacer()
      Text(label)
        .font(.subheadline.weight(.semibold))
        .foregroundStyle(
          isDark ? Color(red: 0.05, green: 0.05, blue: 0.05) : Color(red: 0.96, green: 0.96, blue: 0.95)
        )
      Spacer()
      ZStack {
        Circle()
          .fill(isDark ? Color(red: 0.05, green: 0.05, blue: 0.05) : Color(red: 0.96, green: 0.96, blue: 0.95))
        Image(systemName: "arrow.right")
          .font(.system(size: 12, weight: .bold))
          .foregroundStyle(
            isDark ? Color(red: 0.96, green: 0.96, blue: 0.95) : Color(red: 0.05, green: 0.05, blue: 0.05)
          )
      }
      .frame(width: height - 10, height: height - 10)
    }
    .padding(.leading, 18)
    .padding(.trailing, 5)
    .frame(maxWidth: .infinity)
    .frame(height: height)
    .background(
      Capsule()
        .fill(
          LinearGradient(
            colors: isDark
              ? [Color.white, Color(red: 0.90, green: 0.89, blue: 0.87)]
              : [Color(red: 0.09, green: 0.10, blue: 0.12), Color(red: 0.05, green: 0.05, blue: 0.06)],
            startPoint: .top,
            endPoint: .bottom
          )
        )
    )
  }
}

private struct StatusDotPill: View {
  let kind: String
  let label: String
  let isDark: Bool

  var body: some View {
    HStack(spacing: 5) {
      Circle()
        .fill(mutedDotColor(for: kind))
        .frame(width: 6, height: 6)
      Text(label)
        .font(.caption2.weight(.medium).monospacedDigit())
        .foregroundStyle(isDark ? Color(red: 0.96, green: 0.96, blue: 0.95) : Color(red: 0.05, green: 0.06, blue: 0.08))
    }
    .padding(.horizontal, 9)
    .padding(.vertical, 4)
    .background(
      Capsule()
        .fill(isDark ? Color.white.opacity(0.08) : Color.black.opacity(0.05))
        .overlay(Capsule().stroke(isDark ? Color.white.opacity(0.18) : Color.black.opacity(0.10), lineWidth: 1))
    )
  }
}

private func mutedDotColor(for kind: String) -> Color {
  switch kind {
  case "completed", "resolved":
    return Color(red: 0.32, green: 0.72, blue: 0.65)
  case "error":
    return Color(red: 0.85, green: 0.45, blue: 0.42)
  case "canceled":
    return Color(red: 0.55, green: 0.57, blue: 0.61)
  default:
    return Color(red: 0.83, green: 0.64, blue: 0.35)
  }
}

private func subtitleText(for kind: String) -> String {
  switch kind {
  case "completed", "resolved":
    return "本轮执行已结束"
  case "error":
    return "执行异常停止"
  case "canceled":
    return "已由用户取消"
  default:
    return "等待你拍板确认"
  }
}

private func statusPillText(for state: IslandActivityAttributes.ContentState) -> String {
  switch state.kind {
  case "completed", "resolved":
    return "已完成"
  case "error":
    return "需处理"
  case "canceled":
    return "已中断"
  default:
    return "\(max(1, state.questionCount)) 项待确认"
  }
}

private func replyURL(for state: IslandActivityAttributes.ContentState) -> URL? {
  var comps = URLComponents()
  comps.scheme = "agisland"
  comps.host = "reply"
  comps.queryItems = [
    URLQueryItem(name: "eventId", value: state.eventId),
    URLQueryItem(name: "conversationId", value: state.conversationId),
  ]
  return comps.url
}
