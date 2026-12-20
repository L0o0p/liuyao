import SwiftUI
import WidgetKit

private let appGroupId = "group.com.loop.liuyao"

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

enum CoinnyArt {
  static func image(_ pose: CoinnyPose) -> Image {
    switch pose {
    case .wave: return Image("CoinnyWave")
    case .stand: return Image("CoinnyStand")
    }
  }
}

struct LiuyaoStreakWidgetView: View {
  @Environment(\.widgetFamily) private var family
  var entry: StreakEntry

  var body: some View {
    let model = StreakEntryModel(
      date: entry.date,
      streak: entry.streak,
      studiedToday: entry.studiedToday
    )
    Group {
      switch family {
      case .systemMedium:
        MediumStreakView(entry: model)
      default:
        SmallStreakView(entry: model)
      }
    }
    .frame(maxWidth: .infinity, maxHeight: .infinity)
    .widgetURL(URL(string: "liuyao://map"))
  }
}

struct LiuyaoStreakWidget: Widget {
  let kind = "LiuyaoStreakWidget"

  var body: some WidgetConfiguration {
    StaticConfiguration(kind: kind, provider: StreakProvider()) { entry in
      if #available(iOS 17.0, *) {
        LiuyaoStreakWidgetView(entry: entry)
          .containerBackground(for: .widget) { WidgetBackdrop() }
      } else {
        LiuyaoStreakWidgetView(entry: entry)
          .background(WidgetBackdrop())
      }
    }
    .configurationDisplayName("Coinny 连胜")
    .description("Coinny 陪你看连胜天数和本周打卡，今天学了没有一眼就知道。")
    .supportedFamilies([.systemSmall, .systemMedium])
    // 自己控制留白，Coinny 可以贴着边站。
    .contentMarginsDisabled()
  }
}

@main
struct LiuyaoStreakWidgetBundle: WidgetBundle {
  var body: some Widget {
    LiuyaoStreakWidget()
  }
}
