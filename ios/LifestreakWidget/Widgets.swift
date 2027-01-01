import AppIntents
import SwiftUI
import WidgetKit

@main
struct LifestreakWidgets: WidgetBundle {
  var body: some Widget {
    TodayWidget()
    HeatmapWidget()
  }
}

// When to draw

struct Entry: TimelineEntry {
  let date: Date
  let view: DayView
}

struct Provider: TimelineProvider {
  func placeholder(in context: Context) -> Entry {
    Entry(date: Date(), view: DayView(day: DayView.today(), picture: .sample, taps: [:]))
  }

  func getSnapshot(in context: Context, completion: @escaping (Entry) -> Void) {
    let now = Entry(date: Date(), view: .load())
    // Where widgets are chosen, it's nicer to see one with something in it.
    completion(context.isPreview && now.view.habits.isEmpty ? placeholder(in: context) : now)
  }

  /// Now, and a fresh start at each of the next midnights.
  func getTimeline(in context: Context, completion: @escaping (Timeline<Entry>) -> Void) {
    let now = Date()
    let calendar = Calendar.current
    let midnights = (1...3).compactMap {
      calendar.date(byAdding: .day, value: $0, to: calendar.startOfDay(for: now))
    }
    var entries = ([now] + midnights).map {
      Entry(date: $0, view: .load(day: DayView.today($0)))
    }
    let held = Shelf.held
    if !held.isEmpty, Shelf.heldUntil < midnights[0] {
      // First the list as it was, then the next habits move up.
      entries.insert(Entry(date: Shelf.heldUntil, view: entries[0].view), at: 1)
      entries[0] = Entry(date: now, view: entries[0].view.holding(held))
      entries.sort { $0.date < $1.date }
    }
    completion(Timeline(entries: entries, policy: .atEnd))
  }
}

extension Picture {
  /// Shown before there is anything of one's own.
  static var sample: Picture {
    let icons = [
      ("Drink water", "M 12 3.5 C 16 8 18 10.8 18 14 C 18 17.3 15.3 20 12 20 C 8.7 20 6 17.3 6 14 C 6 10.8 8 8 12 3.5 Z"),
      ("Read 10 pages", "M 12 6 C 10 4.4 7 4 4 4 L 4 18 C 7 18 10 18.4 12 20 C 14 18.4 17 18 20 18 L 20 4 C 17 4 14 4.4 12 6 Z M 12 6 L 12 20"),
      ("Exercise", "M 3 17 L 7 17 L 10 12 L 13 19 L 16 10 L 18 14 L 21 14"),
    ]
    return Picture(
      day: DayView.today(), theme: "light", sunday: false,
      ramp: [0xE4E8E5, 0xCDF3D8, 0x97E7B0, 0x4FD380, 0x1DB05D, 0x0E8145, 0x07502B],
      before: 11,
      past: String((0..<140).map { Character("\([4, 2, 6, 0, 4, 6, 2, 6, 4, 4, 0][$0 * 7 % 11])") }),
      habits: icons.enumerated().map {
        Habit(id: "\($0)", name: $1.0, icon: $1.1, done: $0 < 2, friends: false)
      })
  }
}

// Today

struct TodayWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "Today", provider: Provider()) { TodayView(view: $0.view) }
      .configurationDisplayName("Today")
      .description("Your habits, one tap each.")
      .supportedFamilies([.systemSmall, .systemMedium, .systemLarge])
  }
}

struct TodayView: View {
  let view: DayView
  @Environment(\.widgetFamily) private var family
  @Environment(\.colorScheme) private var scheme
  @Environment(\.widgetRenderingMode) private var mode

  var body: some View {
    let look = Look.of(view.picture, scheme, mode)
    Group {
      if view.habits.isEmpty {
        VStack(spacing: 10) {
          Dial(view: view, look: look).frame(maxWidth: 130)
          Text("Add your first habit").font(.words(14)).foregroundStyle(look.text)
        }
      } else {
        switch family {
        case .systemSmall:
          VStack(spacing: 10) {
            Dial(view: view, look: look)
            StreakLine(days: view.streak, look: look)
          }
        case .systemMedium:
          HStack(spacing: 16) {
            VStack(spacing: 10) {
              Dial(view: view, look: look)
              StreakLine(days: view.streak, look: look)
            }
            .frame(width: 116)
            HabitList(view: view, look: look, room: 4)
          }
        default:
          VStack(spacing: 12) {
            HStack(spacing: 18) {
              Dial(view: view, look: look).frame(width: 150)
              VStack(alignment: .leading, spacing: 6) {
                Text(message).font(.display(20)).foregroundStyle(look.text)
                StreakLine(days: view.streak, look: look)
              }
              Spacer(minLength: 0)
            }
            HabitList(view: view, look: look, room: 6)
          }
        }
      }
    }
    .lineLimit(1)
    .containerBackground(look.ground, for: .widget)
  }

  private var message: String {
    view.done == 0
      ? "Tap one to start" : view.isPerfect ? "Perfect day" : "\(view.habits.count - view.done) to go"
  }
}

/// The half ring, one piece for each habit, around how many are done.
struct Dial: View {
  let view: DayView
  let look: Look

  var body: some View {
    let count = view.habits.isEmpty ? 6 : view.habits.count
    ZStack {
      ForEach(0..<count, id: \.self) { i in
        let done = i < view.habits.count && view.isDone(view.habits[i])
        RingPiece(index: i, of: count)
          .fill(done ? (look.oneColour ? .white : Look.green) : look.idle)
          .widgetAccentable(done)
      }
    }
    .aspectRatio(RingPiece.shape, contentMode: .fit)
    .overlay {
      if !view.habits.isEmpty {
        // Sized by the ring, so the number stays clear of it on every widget.
        GeometryReader { ring in
          VStack(spacing: -1) {
            Text("\(view.done)").font(.display(ring.size.width * 0.19)).foregroundStyle(look.text)
              .contentTransition(.numericText())
            Text("of \(view.habits.count)").font(.words(max(10.5, ring.size.width * 0.08)))
              .foregroundStyle(look.muted)
          }
          .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .bottom)
        }
      }
    }
    .accessibilityElement(children: .ignore)
    .accessibilityLabel("\(view.done) of \(view.habits.count) habits done today")
  }
}

struct StreakLine: View {
  let days: Int
  let look: Look

  var body: some View {
    HStack(spacing: 4) {
      LineIcon(icon: .flame, size: 16, weight: 2.2)
      Text(days == 0 ? "Start a streak" : days == 1 ? "1 day" : "\(days) days").font(.words(14))
    }
    .foregroundStyle(look.text)
    .accessibilityElement(children: .ignore)
    .accessibilityLabel(days == 0 ? "No streak yet" : "Streak: \(days) \(days == 1 ? "day" : "days")")
  }
}

struct HabitList: View {
  let view: DayView
  let look: Look
  let room: Int

  var body: some View {
    VStack(spacing: 0) {
      ForEach(view.listed(room)) { habit in
        let done = view.isDone(habit)
        if view.isLocked(habit) {
          // Opens the app, like the rest of the widget.
          HabitLine(habit: habit, done: done, look: look)
            .accessibilityElement(children: .ignore)
            .accessibilityLabel("\(habit.name), done with a friend")
        } else {
          Toggle(isOn: done, intent: TickIntent(habit: habit.id, day: view.day, done: !done)) {
            Text(habit.name)
          }
          .toggleStyle(HabitToggle(habit: habit, look: look))
        }
      }
    }
    // A few habits stay together: under the ring, or beside its middle.
    .frame(maxHeight: .infinity, alignment: room > 4 ? .top : .center)
  }
}

struct HabitToggle: ToggleStyle {
  let habit: Picture.Habit
  let look: Look

  func makeBody(configuration: Configuration) -> some View {
    HabitLine(habit: habit, done: configuration.isOn, look: look)
      .accessibilityElement(children: .ignore)
      .accessibilityLabel(habit.name)
      .accessibilityValue(configuration.isOn ? "Done" : "Not done")
  }
}

struct HabitLine: View {
  let habit: Picture.Habit
  let done: Bool
  let look: Look

  var body: some View {
    HStack(spacing: 8) {
      LineIcon(icon: IconLine(steps: habit.icon), size: 20).foregroundStyle(look.text)
      Text(habit.name).font(.words(15)).foregroundStyle(look.text)
      Spacer(minLength: 4)
      ZStack {
        Circle().strokeBorder(look.ring, lineWidth: 2).opacity(done ? 0 : 1)
        Circle().fill(look.oneColour ? .white : Look.green).scaleEffect(done ? 1 : 0.01)
          .opacity(done ? 1 : 0)
        LineIcon(icon: .check, size: 16, weight: 3)
          .foregroundStyle(Look.ink)
          .opacity(done ? 1 : 0)
          // In one colour, the tick is a hole in the circle.
          .blendMode(look.oneColour ? .destinationOut : .normal)
      }
      .compositingGroup()
      .frame(width: 25, height: 25)
      .widgetAccentable(done)
    }
    .frame(maxWidth: .infinity, maxHeight: 48)
    .contentShape(Rectangle())
  }
}

// Heatmap

struct HeatmapWidget: Widget {
  var body: some WidgetConfiguration {
    StaticConfiguration(kind: "Heatmap", provider: Provider()) { HeatmapView(view: $0.view) }
      .configurationDisplayName("Heatmap")
      .description("Your last weeks, one square a day.")
      .supportedFamilies([.systemSmall, .systemMedium])
  }
}

struct HeatmapView: View {
  let view: DayView
  @Environment(\.widgetRenderingMode) private var mode

  var body: some View {
    // Always on white, as in the app, so its colours are fixed.
    let look = mode == .fullColor ? Look.light : Look.plain
    VStack(alignment: .leading, spacing: 8) {
      StreakLine(days: view.streak, look: look)
      Canvas { canvas, size in
        let gap: CGFloat = 3
        let cell = (size.height - gap * 6) / 7
        let pitch = cell + gap
        let columns = min(20, Int((size.width + gap) / pitch))
        // Spreads what is left over, so the grid ends at the edge.
        let step = columns > 1 ? (size.width - cell) / CGFloat(columns - 1) : 0
        // 1 January 1970 was a Thursday.
        let weekday = (view.day + (view.picture?.sunday == true ? 4 : 3)) % 7
        let first = view.day - weekday - 7 * (columns - 1)
        for i in 0..<(columns * 7) {
          let shade = view.shade(on: first + i)
          let square = Path(
            roundedRect: CGRect(
              x: CGFloat(i / 7) * step, y: CGFloat(i % 7) * pitch, width: cell, height: cell),
            cornerRadius: cell * 0.28)
          canvas.fill(square, with: .color(colour(shade, look)))
        }
      }
      .widgetAccentable()
      .accessibilityLabel("Heatmap of your last weeks")
    }
    .containerBackground(look.ground, for: .widget)
  }

  private func colour(_ shade: Int?, _ look: Look) -> Color {
    if look.oneColour { return .white.opacity(shade.map { 0.18 + 0.82 * Double($0) / 6 } ?? 0.08) }
    guard let shade, let ramp = view.picture?.ramp, shade < ramp.count else {
      return Color(hex: 0xF4F6F4)
    }
    return Color(hex: ramp[shade])
  }
}
