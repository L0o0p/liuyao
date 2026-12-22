import SwiftUI

// 小组件的纯 SwiftUI 视图，不依赖 WidgetKit，方便单独渲染预览图。
// 色板和 App 的 lib/theme/app_theme.dart（AppColors）保持一致。

enum Palette {
  static func hex(_ value: UInt32) -> Color {
    Color(
      red: Double((value >> 16) & 0xFF) / 255,
      green: Double((value >> 8) & 0xFF) / 255,
      blue: Double(value & 0xFF) / 255
    )
  }

  static let page = hex(0xFDF9EE)
  static let pageDot = hex(0xD6C3B8)
  static let card = hex(0xFFFDF7)
  static let ink = hex(0x603718)
  static let border = hex(0x7B4E2D)
  static let shadow = hex(0x5C381E)
  static let cheese = hex(0xFECB4D)
  static let glow = hex(0xFFE9A8)

  static let flame = hex(0xFF9600)
  static let flameDeep = hex(0xA85400)
  static let flameSoft = hex(0xFFE2B8)

  static let doneBg = hex(0xECF9EA)
  static let doneBorder = hex(0x548050)
  static let doneShadow = hex(0x385A35)
  static let doneText = hex(0x234221)

  static let unseenBg = hex(0xF1EEE3)
  static let unseenBorder = hex(0xD6C3B8)
  static let muted = hex(0x83746B)
}

/// Coinny 的两种姿势：挥手招呼你来学，站好表示今天搞定了。
enum CoinnyPose {
  case wave
  case stand
}

struct StreakEntryModel {
  let date: Date
  let streak: Int
  let studiedToday: Bool

  /// 本周（周一开始）每一天是否在连胜里。连胜是连续的，所以从今天往回数即可。
  func weekMarks(calendar: Calendar = .current) -> [DayMark] {
    let today = calendar.startOfDay(for: date)
    let weekday = calendar.component(.weekday, from: today)  // 1 = 周日
    let offsetFromMonday = (weekday + 5) % 7
    return (0..<7).map { index in
      let diff = offsetFromMonday - index  // 今天往前几天；负数是未来
      if diff < 0 { return .future }
      if diff == 0 { return studiedToday ? .studied : .todayPending }
      // 今天学过：连胜含今天，往前 streak-1 天；没学：连胜到昨天为止。
      let covered = studiedToday ? diff < streak : diff <= streak
      return covered ? .studied : .missed
    }
  }

  var coinnyLine: String {
    if studiedToday { return streak >= 7 ? "火力全开！" : "今天学过啦" }
    if streak == 0 { return "一起开个头？" }
    return "还差一课哦"
  }
}

enum DayMark {
  case studied
  case todayPending
  case missed
  case future
}

// MARK: - 共用小部件

/// 奶油网点纸底，和 App 页面背景一致。
struct PaperDots: View {
  var body: some View {
    Canvas { context, size in
      let step: CGFloat = 12
      var y: CGFloat = step / 2
      var row = 0
      while y < size.height {
        var x: CGFloat = row.isMultiple(of: 2) ? step / 2 : step
        while x < size.width {
          let dot = CGRect(x: x - 0.9, y: y - 0.9, width: 1.8, height: 1.8)
          context.fill(Path(ellipseIn: dot), with: .color(Palette.pageDot.opacity(0.55)))
          x += step
        }
        y += step
        row += 1
      }
    }
  }
}

struct WidgetBackdrop: View {
  var body: some View {
    ZStack {
      Palette.page
      PaperDots()
    }
  }
}

/// App 里 TactileCard 的胶囊版：描边 + 往下错开的实心投影。
struct TactilePill<Content: View>: View {
  let fill: Color
  let stroke: Color
  let shadow: Color
  @ViewBuilder var content: Content

  var body: some View {
    content
      .padding(.horizontal, 10)
      .padding(.vertical, 5)
      .background(
        ZStack {
          Capsule().fill(shadow).offset(y: 2.5)
          Capsule().fill(fill)
          Capsule().strokeBorder(stroke, lineWidth: 1.8)
        }
      )
      .padding(.bottom, 2.5)
  }
}

struct StatusPill: View {
  let studied: Bool
  let streak: Int

  var body: some View {
    if studied {
      TactilePill(fill: Palette.doneBg, stroke: Palette.doneBorder, shadow: Palette.doneShadow) {
        HStack(spacing: 3) {
          Image(systemName: "checkmark")
            .font(.system(size: 10, weight: .black))
          Text("今日已学")
            .font(.system(size: 12, weight: .bold))
        }
        .foregroundStyle(Palette.doneText)
      }
    } else {
      TactilePill(fill: Palette.cheese, stroke: Palette.border, shadow: Palette.shadow) {
        HStack(spacing: 2) {
          Text(streak == 0 ? "开始学" : "去学一课")
            .font(.system(size: 12, weight: .heavy))
          Image(systemName: "chevron.right")
            .font(.system(size: 9, weight: .black))
        }
        .foregroundStyle(Palette.ink)
      }
    }
  }
}

/// 火苗徽章：亮着是橙色，熄灭（连胜 0）是灰的。
struct FlameBadge: View {
  let lit: Bool
  var size: CGFloat = 22

  var body: some View {
    ZStack {
      Circle().fill(lit ? Palette.flameDeep : Palette.unseenBorder).offset(y: 1.5)
      Circle().fill(lit ? Palette.flame : Palette.unseenBg)
      Circle().strokeBorder(lit ? Palette.flameDeep : Palette.unseenBorder, lineWidth: 1.5)
      Image(systemName: "flame.fill")
        .font(.system(size: size * 0.52, weight: .bold))
        .foregroundStyle(lit ? Color.white : Palette.muted)
    }
    .frame(width: size, height: size)
    .padding(.bottom, 1.5)
  }
}

struct StreakNumber: View {
  let streak: Int
  var size: CGFloat = 44
  var suffix = "天"

  var body: some View {
    HStack(alignment: .firstTextBaseline, spacing: 3) {
      Text("\(streak)")
        .font(.system(size: size, weight: .black, design: .rounded))
        .foregroundStyle(streak > 0 ? Palette.flameDeep : Palette.muted)
        .minimumScaleFactor(0.5)
        .lineLimit(1)
      Text(suffix)
        .font(.system(size: max(13, size * 0.32), weight: .heavy))
        .foregroundStyle(Palette.ink)
    }
  }
}

/// Coinny 和身后的暖光。
struct CoinnyFigure: View {
  let pose: CoinnyPose
  let size: CGFloat
  var showSparkles = false

  var body: some View {
    ZStack {
      Circle()
        .fill(
          RadialGradient(
            colors: [Palette.glow, Palette.glow.opacity(0)],
            center: .center,
            startRadius: 0,
            endRadius: size * 0.62
          )
        )
        .frame(width: size * 1.25, height: size * 1.25)
      // 落地的影子
      Ellipse()
        .fill(Palette.border.opacity(0.14))
        .frame(width: size * 0.6, height: size * 0.09)
        .offset(y: size * 0.45)
      CoinnyArt.image(pose)
        .resizable()
        .interpolation(.high)
        .scaledToFit()
        .frame(width: size, height: size)
      if showSparkles {
        Sparkle(size: size * 0.15)
          .offset(x: size * 0.47, y: -size * 0.30)
        Sparkle(size: size * 0.10)
          .offset(x: size * 0.30, y: -size * 0.50)
      }
    }
    .frame(width: size, height: size)
  }
}

struct Sparkle: View {
  let size: CGFloat

  var body: some View {
    Image(systemName: "sparkle")
      .font(.system(size: size, weight: .black))
      .foregroundStyle(Palette.flame)
  }
}

/// Coinny 的对话气泡，尖角朝左下指向 Coinny。
struct SpeechBubble: View {
  let text: String

  var body: some View {
    Text(text)
      .font(.system(size: 12, weight: .heavy))
      .foregroundStyle(Palette.ink)
      .lineLimit(1)
      .fixedSize()
      .padding(.horizontal, 9)
      .padding(.vertical, 5)
      .background(
        ZStack {
          BubbleShape().fill(Palette.border).offset(y: 2)
          BubbleShape().fill(Palette.card)
          BubbleShape().stroke(Palette.border, lineWidth: 1.8)
        }
      )
  }
}

struct BubbleShape: Shape {
  func path(in rect: CGRect) -> Path {
    let radius: CGFloat = 10
    let tailX = rect.minX + 18
    var path = Path(roundedRect: rect, cornerRadius: radius)
    var tail = Path()
    tail.move(to: CGPoint(x: tailX - 6, y: rect.maxY - 1))
    tail.addLine(to: CGPoint(x: tailX - 8, y: rect.maxY + 7))
    tail.addLine(to: CGPoint(x: tailX + 5, y: rect.maxY - 1))
    path.addPath(tail)
    return path.union(tail)
  }
}

extension Path {
  fileprivate func union(_ other: Path) -> Path {
    if #available(iOS 17.0, macOS 14.0, *) {
      return self.union(other, eoFill: false)
    }
    var merged = self
    merged.addPath(other)
    return merged
  }
}

// MARK: - 小号

struct SmallStreakView: View {
  let entry: StreakEntryModel

  var body: some View {
    ZStack(alignment: .bottomTrailing) {
      CoinnyFigure(
        pose: entry.studiedToday ? .stand : .wave,
        size: 86,
        showSparkles: entry.studiedToday
      )
      .offset(x: 8, y: 6)

      VStack(alignment: .leading, spacing: 0) {
        HStack(spacing: 5) {
          FlameBadge(lit: entry.streak > 0, size: 20)
          Text("连胜")
            .font(.system(size: 12, weight: .bold))
            .foregroundStyle(Palette.ink.opacity(0.75))
        }
        StreakNumber(streak: entry.streak, size: 42)
          .padding(.top, 2)
        Spacer(minLength: 0)
        StatusPill(studied: entry.studiedToday, streak: entry.streak)
      }
      .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
    }
    .padding(14)
  }
}

// MARK: - 中号

struct MediumStreakView: View {
  let entry: StreakEntryModel

  private static let weekdayLabels = ["一", "二", "三", "四", "五", "六", "日"]

  var body: some View {
    HStack(spacing: 10) {
      VStack(alignment: .leading, spacing: 4) {
        SpeechBubble(text: entry.coinnyLine)
          .padding(.leading, 4)
        CoinnyFigure(
          pose: entry.studiedToday ? .stand : .wave,
          size: 100,
          showSparkles: entry.studiedToday
        )
      }
      .frame(width: 118, alignment: .leading)

      VStack(alignment: .leading, spacing: 0) {
        HStack(alignment: .center, spacing: 6) {
          FlameBadge(lit: entry.streak > 0, size: 22)
          StreakNumber(streak: entry.streak, size: 34, suffix: "天连胜")
          Spacer(minLength: 0)
          Text("本周 \(entry.weekMarks().filter { $0 == .studied }.count)/7")
            .font(.system(size: 11, weight: .bold, design: .rounded))
            .foregroundStyle(Palette.muted)
        }
        Spacer(minLength: 6)
        WeekStrip(marks: entry.weekMarks(), labels: Self.weekdayLabels)
        Spacer(minLength: 6)
        StatusPill(studied: entry.studiedToday, streak: entry.streak)
      }
    }
    .padding(.vertical, 12)
    .padding(.leading, 10)
    .padding(.trailing, 14)
  }
}

struct WeekStrip: View {
  let marks: [DayMark]
  let labels: [String]

  var body: some View {
    HStack(spacing: 0) {
      ForEach(0..<7, id: \.self) { index in
        VStack(spacing: 3) {
          Text(labels[index])
            .font(.system(size: 9, weight: .bold))
            .foregroundStyle(
              marks[index] == .todayPending || (marks[index] == .studied && isToday(index))
                ? Palette.ink : Palette.muted
            )
          DayDot(mark: marks[index])
        }
        .frame(maxWidth: .infinity)
      }
    }
  }

  private func isToday(_ index: Int) -> Bool {
    // 今天是最后一个非 future 的格子。
    let lastPast = marks.lastIndex(where: { $0 != .future }) ?? 0
    return index == lastPast
  }
}

struct DayDot: View {
  let mark: DayMark
  private let size: CGFloat = 20

  var body: some View {
    ZStack {
      switch mark {
      case .studied:
        Circle().fill(Palette.flameDeep).offset(y: 1.5)
        Circle().fill(Palette.flame)
        Image(systemName: "flame.fill")
          .font(.system(size: 10, weight: .bold))
          .foregroundStyle(.white)
      case .todayPending:
        Circle().fill(Palette.card)
        Circle().strokeBorder(
          Palette.flame,
          style: StrokeStyle(lineWidth: 2, dash: [3, 2.5])
        )
      case .missed:
        Circle().fill(Palette.unseenBg)
        Circle().strokeBorder(Palette.unseenBorder, lineWidth: 1.5)
      case .future:
        Circle().strokeBorder(Palette.unseenBorder.opacity(0.7), lineWidth: 1.5)
      }
    }
    .frame(width: size, height: size)
    .padding(.bottom, 1.5)
  }
}
