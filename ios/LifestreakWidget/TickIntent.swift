import AppIntents
import UserNotifications
import WidgetKit

/// One tap on a habit in the widget. The app takes it in when it next opens.
struct TickIntent: AppIntent {
  static let title: LocalizedStringResource = "Mark a habit"
  static let isDiscoverable = false

  @Parameter(title: "Habit") var habit: String
  @Parameter(title: "Day") var day: Int
  @Parameter(title: "Done") var done: Bool

  init() {}
  init(habit: String, day: Int, done: Bool) {
    self.habit = habit
    self.day = day
    self.done = done
  }

  func perform() async throws -> some IntentResult {
    let before = Shelf.held
    Shelf.held = before.merging([habit: !done]) { first, _ in first }
    Shelf.taps["\(day)|\(habit)"] = done
    let view = DayView.load()
    if view.day == day { await Reminders.update(view) }
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}

/// Keeps quiet about what is done, as the app does: a habit's own reminder once
/// that habit is done, and the daily ones once every habit is.
enum Reminders {
  static func update(_ view: DayView) async {
    let done = Set(view.habits.filter { view.isDone($0) }.map(\.id))
    func isNeeded(_ reminder: UNNotificationRequest) -> Bool {
      // The habit it's about, set in `reminder_service.dart`.
      if let habit = reminder.content.userInfo["payload"] as? String, !habit.isEmpty {
        return !done.contains(habit)
      }
      return !view.isPerfect
    }

    let centre = UNUserNotificationCenter.current()
    // Undone again. A time that has passed by now simply never comes.
    var aside: [Data] = []
    for data in Shelf.reminders ?? [] {
      let request = try? NSKeyedUnarchiver.unarchivedObject(
        ofClass: UNNotificationRequest.self, from: data)
      guard let request else { continue }
      if isNeeded(request) {
        try? await centre.add(request)
      } else {
        aside.append(data)
      }
    }
    let quiet = await centre.pendingNotificationRequests().filter {
      guard let trigger = $0.trigger as? UNCalendarNotificationTrigger,
        let next = trigger.nextTriggerDate()
      else { return false }
      return Calendar.current.isDateInToday(next) && !isNeeded($0)
    }
    // One by one: iOS crashes on reading back a list of them.
    aside += quiet.compactMap {
      try? NSKeyedArchiver.archivedData(withRootObject: $0, requiringSecureCoding: true)
    }
    Shelf.reminders = aside.isEmpty ? nil : aside
    centre.removePendingNotificationRequests(withIdentifiers: quiet.map(\.identifier))
  }
}
