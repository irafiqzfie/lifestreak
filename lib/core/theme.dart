import 'package:material_ui/material_ui.dart';

/// The app's colours. Green only ever means progress.
@immutable
class Palette extends ThemeExtension<Palette> {
  const Palette({
    required this.ground,
    required this.surface,
    required this.inset,
    required this.text,
    required this.muted,
    required this.line,
    required this.ring,
    required this.button,
    required this.onButton,
    required this.selected,
    required this.idle,
    required this.idleInk,
    required this.shadow,
    required this.blankDay,
    required this.greens,
    required this.redToGreens,
    required this.blues,
  });

  final Color ground, surface, inset, text, muted, line, ring;
  final Color button, onButton, selected, idle, idleInk, shadow;

  /// A heatmap square before the first habit, after today or on a rest day.
  final Color blankDay;

  /// Heatmap shades, from nothing done to everything done. They get darker on
  /// a light card and brighter on a dark one. A friend's days are blue.
  final List<Color> greens, redToGreens, blues;

  static const green = Color(0xFF22CC6B);
  static const deepGreen = Color(0xFF0B6B3A);
  static const ink = Color(0xFF14181A);
  static const danger = Color(0xFFC62F37);

  static const light = Palette(
    ground: Color(0xFFF4F6F4),
    surface: Color(0xFFFFFFFF),
    inset: Color(0xFFEBEEEB),
    text: ink,
    muted: Color(0xFF5F676A),
    line: Color(0xFFE3E7E4),
    ring: Color(0xFFA9B2AD),
    button: ink,
    onButton: Color(0xFFFFFFFF),
    selected: Color(0xFFFFFFFF),
    idle: Color(0xFFDFE4E0),
    idleInk: Color(0xFF6A7376),
    shadow: Color(0x2914201A),
    blankDay: Color(0xFFF4F6F4),
    greens: greenRamp,
    redToGreens: _redToGreenRamp,
    blues: _blueRamp,
  );

  static const dark = Palette(
    ground: Color(0xFF2A2F33),
    surface: Color(0xFF3A4045),
    inset: Color(0xFF23282B),
    text: Color(0xFFFFFFFF),
    muted: Color(0xFFC3C9CD),
    line: Color(0xFF50575D),
    ring: Color(0xFF8A9399),
    button: Color(0xFFFFFFFF),
    onButton: ink,
    selected: Color(0xFF535B61),
    idle: Color(0xFF454C52),
    idleInk: Color(0xFFC3C9CD),
    shadow: Color(0x47000000),
    blankDay: Color(0xFF343A3E),
    greens: _greenOnDark,
    redToGreens: _redToGreenOnDark,
    blues: _blueOnDark,
  );

  static Palette of(BuildContext context) =>
      Theme.of(context).extension<Palette>()!;

  @override
  Palette copyWith() => this;

  @override
  Palette lerp(Palette? other, double t) {
    if (other == null) return this;
    Color mix(Color a, Color b) => Color.lerp(a, b, t)!;
    List<Color> mixAll(List<Color> a, List<Color> b) => [
      for (final (i, colour) in a.indexed) mix(colour, b[i]),
    ];
    return Palette(
      ground: mix(ground, other.ground),
      surface: mix(surface, other.surface),
      inset: mix(inset, other.inset),
      text: mix(text, other.text),
      muted: mix(muted, other.muted),
      line: mix(line, other.line),
      ring: mix(ring, other.ring),
      button: mix(button, other.button),
      onButton: mix(onButton, other.onButton),
      selected: mix(selected, other.selected),
      idle: mix(idle, other.idle),
      idleInk: mix(idleInk, other.idleInk),
      shadow: mix(shadow, other.shadow),
      blankDay: mix(blankDay, other.blankDay),
      greens: mixAll(greens, other.greens),
      redToGreens: mixAll(redToGreens, other.redToGreens),
      blues: mixAll(blues, other.blues),
    );
  }
}

const _body = 'Hanken Grotesk';

/// The bold display lettering used for titles and scores.
TextStyle display(double size, {Color? color, double height = 1.12}) =>
    TextStyle(
      fontFamily: 'Archivo',
      fontWeight: FontWeight.w700,
      fontSize: size,
      height: height,
      letterSpacing: size * -0.01,
      color: color,
      fontFeatures: const [FontFeature.tabularFigures()],
    );

ThemeData buildTheme(Brightness brightness) {
  final p = brightness == Brightness.dark ? Palette.dark : Palette.light;
  return ThemeData(
    brightness: brightness,
    fontFamily: _body,
    scaffoldBackgroundColor: p.ground,
    colorScheme: ColorScheme.fromSeed(
      seedColor: Palette.green,
      brightness: brightness,
      primary: p.button,
      onPrimary: p.onButton,
      surface: p.surface,
      onSurface: p.text,
      error: Palette.danger,
    ),
    splashFactory: NoSplash.splashFactory,
    highlightColor: Colors.transparent,
    textSelectionTheme: TextSelectionThemeData(
      cursorColor: p.text,
      selectionColor: Palette.green.withValues(alpha: .35),
      selectionHandleColor: Palette.green,
    ),
    textTheme: TextTheme(
      bodyMedium: TextStyle(
        fontFamily: _body,
        fontSize: 16,
        height: 1.4,
        color: p.text,
      ),
    ),
    timePickerTheme: _timePicker(p),
    extensions: [p],
  );
}

TimePickerThemeData _timePicker(Palette p) {
  Color on(Set<WidgetState> states, Color yes, Color no) =>
      states.contains(WidgetState.selected) ? yes : no;
  final button = TextButton.styleFrom(
    foregroundColor: p.text,
    textStyle: const TextStyle(
      fontFamily: _body,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    ),
  );
  RoundedRectangleBorder round(double radius) =>
      RoundedRectangleBorder(borderRadius: BorderRadius.circular(radius));
  return TimePickerThemeData(
    backgroundColor: p.surface,
    shape: round(30),
    helpTextStyle: TextStyle(
      fontFamily: _body,
      fontSize: 16,
      fontWeight: FontWeight.w700,
      color: p.text,
    ),
    hourMinuteShape: round(20),
    hourMinuteTextStyle: display(48),
    hourMinuteColor: WidgetStateColor.resolveWith(
      (states) => on(states, p.button, p.inset),
    ),
    hourMinuteTextColor: WidgetStateColor.resolveWith(
      (states) => on(states, p.onButton, p.text),
    ),
    dayPeriodShape: round(20),
    dayPeriodBorderSide: BorderSide(color: p.line),
    dayPeriodTextStyle: const TextStyle(
      fontFamily: _body,
      fontSize: 16,
      fontWeight: FontWeight.w700,
    ),
    dayPeriodColor: WidgetStateColor.resolveWith(
      (states) => on(states, p.button, p.surface),
    ),
    dayPeriodTextColor: WidgetStateColor.resolveWith(
      (states) => on(states, p.onButton, p.muted),
    ),
    dialBackgroundColor: p.inset,
    dialHandColor: Palette.green,
    dialTextColor: WidgetStateColor.resolveWith(
      (states) => on(states, Palette.ink, p.text),
    ),
    entryModeIconColor: p.muted,
    cancelButtonStyle: button,
    confirmButtonStyle: button,
  );
}

/// The green shades for a light card, also used in the app's picture.
const greenRamp = [
  Color(0xFFE4E8E5), Color(0xFFCDF3D8), Color(0xFF97E7B0), Color(0xFF4FD380), //
  Color(0xFF1DB05D), Color(0xFF0E8145), Color(0xFF07502B),
];
const _redToGreenRamp = [
  Color(0xFFD63B41), Color(0xFFFFE9A8), Color(0xFFFFDD7A), Color(0xFFFBCB45), //
  Color(0xFFF2B61C), Color(0xFF4CC970), Color(0xFF0E8145),
];

const _greenOnDark = [
  Color(0xFF23282B), Color(0xFF2C6B49), Color(0xFF278352), Color(0xFF239C5B), //
  Color(0xFF22B865), Color(0xFF45DB86), Color(0xFF9BF5BF),
];
const _redToGreenOnDark = [
  Color(0xFFCF484E), Color(0xFF8F6E22), Color(0xFFB38A25), Color(0xFFD8A92D), //
  Color(0xFFFACD4B), Color(0xFF2DBB69), Color(0xFF9BF5BF),
];

/// A friend's days are blue, to tell them from mine.
const friendBlue = Color(0xFF66B7E8);
const _blueRamp = [
  Color(0xFFE4E8E5), Color(0xFFD3EBFB), Color(0xFFA5D7F7), friendBlue, //
  Color(0xFF3192CB), Color(0xFF176A9B), Color(0xFF0B4468),
];
const _blueOnDark = [
  Color(0xFF23282B), Color(0xFF2A5A78), Color(0xFF2C7099), Color(0xFF3389BA), //
  Color(0xFF48A6DB), Color(0xFF7CC6F1), Color(0xFFBFE6FD),
];

/// Which shade a day gets. Any progress is visible, and only a full day gets
/// the last shade.
int shadeFor(int done, int total) {
  if (done <= 0 || total <= 0) return 0;
  if (done >= total) return 6;
  return (done / total * 6).round().clamp(1, 5);
}
