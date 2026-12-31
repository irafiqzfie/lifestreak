import 'dart:ui';

import 'package:flutter/foundation.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter/services.dart';
import 'package:flutter_web_plugins/url_strategy.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';

import 'core/day.dart';
import 'core/motion.dart';
import 'core/store.dart';
import 'core/theme.dart';
import 'features/account/account_service.dart';
import 'features/export/exporter.dart';
import 'features/friends/friends_controller.dart';
import 'features/friends/friends_remote.dart';
import 'features/habits/habits_controller.dart';
import 'features/home/home_shell.dart';
import 'features/home_widget/widget_controller.dart';
import 'features/home_widget/widget_service.dart';
import 'features/pro/pro_controller.dart';
import 'features/pro/shop.dart';
import 'features/reminders/reminder_controller.dart';
import 'features/reminders/reminder_service.dart';
import 'features/settings/settings_controller.dart';
import 'features/sync/sync_controller.dart';
import 'features/sync/sync_remote.dart';
import 'features/welcome/preview.dart';
import 'features/welcome/first_steps.dart';

/// A copy for the owner's own phone. It isn't from a store, so it sells
/// nothing and has no limits.
const _isOwnCopy = bool.fromEnvironment('OWN_COPY');

Future<void> main() async {
  // The preview runs inside another page, which owns the address bar.
  if (isPreview) setUrlStrategy(null);
  WidgetsFlutterBinding.ensureInitialized();
  LicenseRegistry.addLicense(() async* {
    for (final font in const ['Archivo', 'HankenGrotesk']) {
      yield LicenseEntryWithLineBreaks([
        font,
      ], await rootBundle.loadString('assets/fonts/OFL-$font.txt'));
    }
    yield LicenseEntryWithLineBreaks([
      'sign_in_with_apple',
    ], await rootBundle.loadString('assets/licences/apple-logo.txt'));
  });
  final store = await Store.open();
  // The preview can't reach the outside world, so it leaves accounts out.
  final accounts = isPreview ? null : await FirebaseAccountService.open();
  final reminders = isPreview
      ? PretendReminders()
      : await PhoneReminderService.open();
  final shop = _isOwnCopy
      ? null
      : isPreview
      ? PretendShop()
      : PhoneShop.open();
  runApp(
    ProviderScope(
      overrides: [
        storeProvider.overrideWithValue(store),
        accountServiceProvider.overrideWithValue(accounts),
        reminderServiceProvider.overrideWithValue(reminders),
        shopProvider.overrideWithValue(shop),
        widgetServiceProvider.overrideWithValue(PhoneWidgetService.open()),
        syncRemoteProvider.overrideWithValue(
          accounts == null ? null : FirebaseSyncRemote(accounts.database),
        ),
        friendsRemoteProvider.overrideWithValue(
          isPreview
              ? PretendFriends(Day.from(DateTime.now()))
              : accounts == null
              ? null
              : FirebaseFriendsRemote(accounts.database),
        ),
        if (isPreview) exporterProvider.overrideWithValue(PretendExporter()),
        if (isPreview) friendAccountProvider.overrideWith(pretendAccount),
      ],
      child: const LifestreakApp(),
    ),
  );
}

class LifestreakApp extends ConsumerWidget {
  const LifestreakApp({super.key});

  @override
  Widget build(BuildContext context, WidgetRef ref) {
    final settings = ref.watch(settingsProvider);
    // These keep working on every page.
    ref.listen(syncProvider, (_, _) {});
    ref.listen(reminderSchedulerProvider, (_, _) {});
    ref.listen(proProvider, (_, _) {});
    ref.listen(widgetUpdaterProvider, (_, _) {});
    ref.listen(friendsPublisherProvider, (_, _) {});
    // Someone who already has habits never needs the welcome screen.
    final ready =
        settings.welcomed ||
        ref.watch(habitsProvider.select((state) => state.habits.isNotEmpty));
    return MaterialApp(
      title: 'Lifestreak',
      debugShowCheckedModeBanner: false,
      theme: buildTheme(Brightness.light),
      darkTheme: buildTheme(Brightness.dark),
      themeMode: settings.theme,
      scrollBehavior: const MaterialScrollBehavior().copyWith(
        scrollbars: false,
        dragDevices: PointerDeviceKind.values.toSet(),
      ),
      builder: (context, child) => AnnotatedRegion<SystemUiOverlayStyle>(
        value: Theme.of(context).brightness == Brightness.dark
            ? SystemUiOverlayStyle.light
            : SystemUiOverlayStyle.dark,
        child: child!,
      ),
      home: Builder(
        builder: (context) => ColoredBox(
          color: Palette.of(context).ground,
          child: AnimatedSwitcher(
            duration: motion(context, Pace.move),
            child: ready ? const HomeShell() : const FirstSteps(),
          ),
        ),
      ),
    );
  }
}
