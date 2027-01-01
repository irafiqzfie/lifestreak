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
    if view.day == day { await Reminders.quiet(view.isPerfect) }
    WidgetCenter.shared.reloadAllTimelines()
    return .result()
  }
}

/// Keeps a finished day quiet, as the app does.
enum Reminders {
  static func quiet(_ finished: Bool) async {
    let centre = UNUserNotificationCenter.current()
    if finished {
      let today = await centre.pendingNotificationRequests().filter {
        guard let trigger = $0.trigger as? UNCalendarNotificationTrigger,
          let next = trigger.nextTriggerDate()
        else { return false }
        return Calendar.current.isDateInToday(next)
      }
      if today.isEmpty { return }
      // One by one: iOS crashes on reading back a list of them.
      Shelf.reminders = today.compactMap {
        try? NSKeyedArchiver.archivedData(withRootObject: $0, requiringSecureCoding: true)
      }
      centre.removePendingNotificationRequests(withIdentifiers: today.map(\.identifier))
    } else if let saved = Shelf.reminders {
      // Undone again. A time that has passed by now simply never comes.
      Shelf.reminders = nil
      for data in saved {
        let request = try? NSKeyedUnarchiver.unarchivedObject(
          ofClass: UNNotificationRequest.self, from: data)
        if let request { try? await centre.add(request) }
      }
    }
  }
}
