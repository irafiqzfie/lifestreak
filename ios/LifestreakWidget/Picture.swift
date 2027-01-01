import Foundation

/// What the app last knew. Written by
/// `lib/features/home_widget/widget_controller.dart`.
struct Picture: Codable {
  struct Habit: Codable, Identifiable {
    let id, name, icon: String
    let done: Bool

    /// Whether a friend ticked it. Only the app can undo that.
    let friends: Bool
  }

  /// Days are counted from 1 January 1970.
  let day: Int
  let theme: String
  let sunday: Bool
  let ramp: [Int]

  /// The shades on a dark ground. Missing until the app was opened once.
  var darkRamp: [Int]? = nil

  /// The streak that ended the day before `day`.
  let before: Int

  /// A shade for each day before `day`, or a dot before the first habit.
  let past: String
  let habits: [Habit]
}

/// The habits on one day: the app's picture, with the widget's taps on top.
struct DayView {
  let day: Int
  let habits: [Picture.Habit]
  let picture: Picture?

  /// See `Shelf.held`.
  var held: [String: Bool] = [:]
  private let taps: [String: Bool]
  private let past: [Character]

  init(day: Int, picture: Picture?, taps: [String: Bool]) {
    self.day = day
    self.picture = picture
    self.taps = taps
    habits = picture?.habits ?? []
    past = Array(picture?.past ?? "")
  }

  func holding(_ held: [String: Bool]) -> DayView {
    var view = self
    view.held = held
    return view
  }

  static func load(day: Int = today()) -> DayView {
    let picture = Shelf.picture.flatMap {
      try? JSONDecoder().decode(Picture.self, from: Data($0.utf8))
    }
    return DayView(day: day, picture: picture, taps: Shelf.taps)
  }

  /// The day on the person's own calendar.
  static func today(_ date: Date = Date()) -> Int {
    var here = Calendar(identifier: .gregorian)
    here.timeZone = .current
    var utc = here
    utc.timeZone = TimeZone(identifier: "UTC")!
    let parts = here.dateComponents([.year, .month, .day], from: date)
    return Int((utc.date(from: parts)!.timeIntervalSince1970 / 86400).rounded(.down))
  }

  func isDone(_ habit: Picture.Habit, on day: Int? = nil) -> Bool {
    let day = day ?? self.day
    return taps["\(day)|\(habit.id)"] ?? (day == picture?.day && habit.done)
  }

  /// The habits for a list with [room] for so many, in the app's order. When
  /// they don't fit, the ones still to do come first.
  func listed(_ room: Int) -> [Picture.Habit] {
    if habits.count <= room { return habits }
    let down = habits.filter { held[$0.id] ?? isDone($0) }.map(\.id)
    return Array(
      (habits.filter { !down.contains($0.id) } + habits.filter { down.contains($0.id) })
        .prefix(room))
  }

  func isLocked(_ habit: Picture.Habit) -> Bool { day == picture?.day && habit.friends }

  var done: Int { habits.filter { isDone($0) }.count }
  var isPerfect: Bool { !habits.isEmpty && done == habits.count }

  /// From 0 to 6 as in the app's `shadeFor`, or nil when nothing counted yet.
  func shade(on day: Int) -> Int? {
    guard let picture, day <= self.day else { return nil }
    if day < picture.day {
      let i = past.count - (picture.day - day)
      return i < 0 ? nil : past[i].wholeNumberValue
    }
    if habits.isEmpty { return nil }
    let done = habits.filter { isDone($0, on: day) }.count
    if done == 0 { return 0 }
    if done == habits.count { return 6 }
    return min(5, max(1, Int((Double(done) / Double(habits.count) * 6).rounded())))
  }

  /// Days in a row with something done. Today isn't over, so it can't break it.
  var streak: Int {
    guard let picture else { return 0 }
    var length = 0
    var at = (shade(on: day) ?? 0) > 0 ? day : day - 1
    while at >= picture.day {
      if (shade(on: at) ?? 0) == 0 { return length }
      length += 1
      at -= 1
    }
    // An evening flight west can make the picture a day ahead.
    return at == picture.day - 1 ? length + picture.before : length
  }
}
