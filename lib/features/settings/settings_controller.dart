import 'package:material_ui/material_ui.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import '../../core/store.dart';

enum HeatColours { green, redToGreen }

@immutable
class Settings {
  const Settings({
    this.theme = ThemeMode.light,
    this.colours = HeatColours.green,
    this.weekStartsSunday = false,
    this.welcomed = false,
  });

  final ThemeMode theme;
  final HeatColours colours;
  final bool weekStartsSunday;

  /// Whether the welcome screen has been passed.
  final bool welcomed;

  Settings copyWith({
    ThemeMode? theme,
    HeatColours? colours,
    bool? weekStartsSunday,
    bool? welcomed,
  }) => Settings(
    theme: theme ?? this.theme,
    colours: colours ?? this.colours,
    weekStartsSunday: weekStartsSunday ?? this.weekStartsSunday,
    welcomed: welcomed ?? this.welcomed,
  );
}

class SettingsController extends Notifier<Settings> {
  static const _theme = 'theme_mode';
  static const _colours = 'heatmap_colours';
  static const _week = 'start_of_week';
  static const _welcomed = 'welcomed';

  static const _themeNames = {
    ThemeMode.light: 'Light',
    ThemeMode.dark: 'Dark',
    ThemeMode.system: 'System',
  };

  Store get _store => ref.read(storeProvider);

  @override
  Settings build() {
    final store = ref.watch(storeProvider);
    return Settings(
      theme: switch (store.read(_theme)) {
        'Dark' => ThemeMode.dark,
        'System' => ThemeMode.system,
        _ => ThemeMode.light,
      },
      colours: store.read(_colours) == HeatColours.redToGreen.name
          ? HeatColours.redToGreen
          : HeatColours.green,
      weekStartsSunday: store.read(_week) == 'Sun',
      welcomed: store.read(_welcomed) == true,
    );
  }

  Future<void> setTheme(ThemeMode mode) {
    state = state.copyWith(theme: mode);
    return _store.write(_theme, _themeNames[mode]!);
  }

  Future<void> setColours(HeatColours colours) {
    state = state.copyWith(colours: colours);
    return _store.write(_colours, colours.name);
  }

  Future<void> setWeekStartsSunday(bool sunday) {
    state = state.copyWith(weekStartsSunday: sunday);
    return _store.write(_week, sunday ? 'Sun' : 'Mon');
  }

  Future<void> setWelcomed(bool welcomed) {
    state = state.copyWith(welcomed: welcomed);
    return _store.write(_welcomed, welcomed);
  }
}

final settingsProvider = NotifierProvider<SettingsController, Settings>(
  SettingsController.new,
);
