import SwiftUI
import WidgetKit

/// The app's colours, as in `lib/core/theme.dart`.
struct Look {
  let ground, text, muted, ring, idle, idleInk: Color

  /// True when the phone paints all widgets in one colour of its own. Only
  /// see-through and solid can be told apart then.
  var oneColour = false
  var isDark = false

  static let green = Color(hex: 0x22CC6B)
  static let ink = Color(hex: 0x14181A)

  static let light = Look(
    ground: .white, text: ink, muted: Color(hex: 0x5F676A), ring: Color(hex: 0xA9B2AD),
    idle: Color(hex: 0xDFE4E0), idleInk: Color(hex: 0x6A7376))
  // Lighter greys than in the app, as iOS brightens a dark widget's ground.
  static let dark = Look(
    ground: Color(hex: 0x3A4045), text: .white, muted: Color(hex: 0xC3C9CD),
    ring: Color(hex: 0xA3ABB0), idle: Color(hex: 0x747D83), idleInk: Color(hex: 0xC3C9CD),
    isDark: true)
  static let plain = Look(
    ground: .clear, text: .white, muted: .white.opacity(0.7), ring: .white.opacity(0.6),
    idle: .white.opacity(0.25), idleInk: .white, oneColour: true)

  /// The heatmap's shades and its square for a day without habits.
  func ramp(_ picture: Picture?) -> [Int]? {
    isDark ? picture?.darkRamp ?? picture?.ramp : picture?.ramp
  }
  var blankDay: Color { Color(hex: isDark ? 0x343A3E : 0xF4F6F4) }

  static func of(_ picture: Picture?, _ scheme: ColorScheme, _ mode: WidgetRenderingMode) -> Look {
    if mode != .fullColor { return plain }
    switch picture?.theme {
    case "dark": return dark
    case "system": return scheme == .dark ? dark : light
    default: return light
    }
  }
}

extension Color {
  init(hex: Int) {
    self.init(
      red: Double(hex >> 16 & 255) / 255, green: Double(hex >> 8 & 255) / 255,
      blue: Double(hex & 255) / 255)
  }
}

extension Font {
  static func display(_ size: CGFloat) -> Font { .custom("ArchivoRoman-Bold", fixedSize: size) }
  static func words(_ size: CGFloat) -> Font { .custom("HankenGrotesk-Regular", fixedSize: size) }
}

/// A line icon on a 24 by 24 grid, in the steps the app wrote down.
struct IconLine: Shape {
  let steps: String

  static let check = IconLine(steps: "M 5 12.5 L 9.5 17 L 19 7.5")
  static let flame = IconLine(
    steps: "M 12 3 C 13 7 17.5 8.5 17.5 14 C 17.5 17.04 15.04 19.5 12 19.5"
      + " C 8.96 19.5 6.5 17.04 6.5 14 C 6.5 11.5 8 10.5 8.5 8.5"
      + " C 10 9 10.5 10 11 11 C 12 9 12.5 6 12 3 Z")

  func path(in rect: CGRect) -> Path {
    let scale = min(rect.width, rect.height) / 24
    var words = steps.split(separator: " ")[...]
    func point() -> CGPoint {
      let x = Double(words.popFirst() ?? "") ?? 0
      let y = Double(words.popFirst() ?? "") ?? 0
      return CGPoint(x: rect.minX + x * scale, y: rect.minY + y * scale)
    }
    var path = Path()
    while let step = words.popFirst() {
      switch step {
      case "M": path.move(to: point())
      case "L": path.addLine(to: point())
      case "C":
        let first = point()
        let second = point()
        path.addCurve(to: point(), control1: first, control2: second)
      default: path.closeSubpath()
      }
    }
    return path
  }
}

struct LineIcon: View {
  let icon: IconLine
  let size: CGFloat
  var weight: CGFloat = 1.9

  var body: some View {
    icon
      .stroke(style: StrokeStyle(lineWidth: weight * size / 24, lineCap: .round, lineJoin: .round))
      .frame(width: size, height: size)
  }
}

/// One piece of the half ring on Today, as in `lib/features/habits/dial.dart`.
struct RingPiece: Shape {
  let index, of: Int

  static let shape = CGSize(width: 358, height: 182)
  var corner: CGFloat { of > 10 ? 5 : 10 }

  func path(in rect: CGRect) -> Path {
    let scale = rect.width / Self.shape.width
    let centre = CGPoint(x: rect.minX + 179 * scale, y: rect.minY + 176 * scale)
    let gap: CGFloat = of > 10 ? 3 : 5
    let inner = 116 + corner / 2
    let outer = 169 - corner / 2
    let step = Double.pi / Double(of)
    let start = Double.pi + Double(index) * step
    func trim(_ radius: CGFloat) -> Double { Double((gap / 2 + corner / 2) / radius) }
    func arc(_ path: inout Path, _ radius: CGFloat, back: Bool) {
      let from = start + trim(radius)
      let to = max(from, start + step - trim(radius))
      path.addArc(
        center: centre, radius: radius * scale, startAngle: .radians(back ? to : from),
        endAngle: .radians(back ? from : to), clockwise: back)
    }
    var path = Path()
    arc(&path, outer, back: false)
    arc(&path, inner, back: true)
    path.closeSubpath()
    // A thick round pen softens the corners.
    return path.union(
      path.strokedPath(StrokeStyle(lineWidth: corner * scale, lineJoin: .round)))
  }
}
