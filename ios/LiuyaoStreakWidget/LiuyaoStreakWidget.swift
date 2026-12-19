import SwiftUI
import WidgetKit

private let appGroupId = "group.com.loop.liuyao"

private enum Palette {
  static let page = Color(red: 253 / 255, green: 249 / 255, blue: 238 / 255)
  static let ink = Color(red: 96 / 255, green: 55 / 255, blue: 24 / 255)
  static let border = Color(red: 123 / 255, green: 78 / 255, blue: 45 / 255)
  static let flame = Color(red: 255 / 255, green: 150 / 255, blue: 0 / 255)
  static let doneInk = Color(red: 20 / 255, green: 83 / 255, blue: 45 / 255)
  static let doneFill = Color(red: 187 / 255, green: 247 / 255, blue: 208 / 255)
  static let remindInk = Color(red: 153 / 255, green: 27 / 255, blue: 27 / 255)
  static let remindFill = Color(red: 254 / 255, green: 202 / 255, blue: 202 / 255)
}

struct StreakEntry: TimelineEntry {
  let date: Date
  let streak: Int
  let studiedToday: Bool
}

struct StreakProvider: TimelineProvider {
  func placeholder(in context: Context) -> StreakEntry {
    StreakEntry(date: Date(), streak: 3, studiedToday: false)
  }

  func getSnapshot(in context: Context, completion: @escaping (StreakEntry) -> Void) {
    completion(currentEntry(at: Date()))
  }

  func getTimeline(in context: Context, completion: @escaping (Timeline<StreakEntry>) -> Void) {
    let now = Date()
    let entry = currentEntry(at: now)
    let midnight = Calendar.current.nextDate(
      after: now,
      matching: DateComponents(hour: 0, minute: 0, second: 0),
      matchingPolicy: .nextTime
    ) ?? now.addingTimeInterval(60 * 60)
    // 午夜后再出一条：日期已经不是快照那天，就改成「今天还没学」。
    let next = currentEntry(at: midnight)
    completion(Timeline(entries: [entry, next], policy: .after(midnight)))
  }

  private func currentEntry(at date: Date) -> StreakEntry {
    let defaults = UserDefaults(suiteName: appGroupId)
    let streak = defaults?.integer(forKey: "streak") ?? 0
    let storedDay = defaults?.string(forKey: "day") ?? ""
    let studied = defaults?.bool(forKey: "studiedToday") ?? false
    let today = Self.dayStamp(date)
    return StreakEntry(
      date: date,
      streak: streak,
      studiedToday: studied && storedDay == today
    )
  }

  private static func dayStamp(_ date: Date) -> String {
    let parts = Calendar.current.dateComponents([.year, .month, .day], from: date)
    return String(format: "%04d-%02d-%02d", parts.year ?? 0, parts.month ?? 0, parts.day ?? 0)
  }
}

struct LiuyaoStreakWidgetView: View {
  var entry: StreakEntry

  var body: some View {
    VStack(alignment: .leading, spacing: 6) {
      HStack(spacing: 4) {
        Image(systemName: "flame.fill")
          .font(.system(size: 16, weight: .bold))
          .foregroundStyle(entry.streak > 0 ? Palette.flame : Palette.border.opacity(0.45))
        Text("连胜")
          .font(.system(size: 13, weight: .semibold))
          .foregroundStyle(Palette.ink.opacity(0.72))
      }
      Text("\(entry.streak)")
        .font(.system(size: 40, weight: .heavy, design: .rounded))
        .foregroundStyle(Palette.ink)
        .minimumScaleFactor(0.6)
        .lineLimit(1)
      Text(entry.streak > 0 ? "天" : "还没开始")
        .font(.system(size: 13, weight: .semibold))
        .foregroundStyle(Palette.ink.opacity(0.7))
      Spacer(minLength: 0)
      Text(entry.studiedToday ? "今天学过了" : "今天还没学")
        .font(.system(size: 13, weight: .bold))
        .foregroundStyle(entry.studiedToday ? Palette.doneInk : Palette.remindInk)
        .padding(.horizontal, 8)
        .padding(.vertical, 4)
        .background(
          Capsule().fill(entry.studiedToday ? Palette.doneFill : Palette.remindFill)
        )
      if !entry.studiedToday {
        Text("去学一课")
          .font(.system(size: 12, weight: .semibold))
          .foregroundStyle(Palette.remindInk)
      }
    }
    .padding(14)
    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    .widgetURL(URL(string: "liuyao://map"))
  }
}

struct LiuyaoStreakWidget: Widget {
  let kind = "LiuyaoStreakWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: StreakProvider()) { entry in
      if #available(iOS 17.0, *) {
        LiuyaoStreakWidgetView(entry: entry)
          .containerBackground(Palette.page, for: .widget)
      } else {
        LiuyaoStreakWidgetView(entry: entry)
          .background(Palette.page)
      }
    }
    .configurationDisplayName("连胜")
    .description("看连续学习天数，以及今天学了没有。")
    .supportedFamilies([.systemSmall])
  }
}

@main
struct LiuyaoStreakWidgetBundle: WidgetBundle {
  var body: some Widget {
    LiuyaoStreakWidget()
  }
}
