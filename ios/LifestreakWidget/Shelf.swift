import Foundation

/// The place the app and its widgets share, like a shelf between two rooms.
/// The app puts a picture of the habits on it, the widget leaves taps on it.
enum Shelf {
  private static let store: UserDefaults? = {
    guard let group = Bundle.main.object(forInfoDictionaryKey: "SharedGroup") as? String
    else { return nil }
    return UserDefaults(suiteName: group)
  }()

  static var picture: String? {
    get { store?.string(forKey: "picture") }
    set { store?.set(newValue, forKey: "picture") }
  }

  /// `<day number>|<habit id>`, and whether it was marked done or not done.
  static var taps: [String: Bool] {
    get { store?.dictionary(forKey: "taps") as? [String: Bool] ?? [:] }
    set { store?.set(newValue, forKey: "taps") }
  }

  /// Habits tapped just now, and whether they were done before. They keep
  /// their place in the list for a moment, so nothing moves under a finger.
  static var held: [String: Bool] {
    get { Date() < heldUntil ? store?.dictionary(forKey: "held") as? [String: Bool] ?? [:] : [:] }
    set {
      store?.set(newValue, forKey: "held")
      store?.set(Date().addingTimeInterval(4), forKey: "heldUntil")
    }
  }

  static var heldUntil: Date { store?.object(forKey: "heldUntil") as? Date ?? .distantPast }

  /// Today's reminders that were put aside because what they're about is done.
  static var reminders: [Data]? {
    get { store?.array(forKey: "reminders") as? [Data] }
    set { store?.set(newValue, forKey: "reminders") }
  }
}
