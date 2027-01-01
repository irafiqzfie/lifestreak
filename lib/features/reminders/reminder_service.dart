import 'package:flutter/foundation.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_riverpod/flutter_riverpod.dart';
import 'package:timezone/timezone.dart';

/// A message to show [at] a time: about one habit, or about all of them.
typedef Reminder = ({DateTime at, String? habit, String? name});

/// Shows a message on the phone at chosen times, even with the app closed.
abstract class ReminderService {
  /// Asks the person if the app may do this. False when they said no.
  Future<bool> allow();

  /// Replaces every waiting reminder with these.
  Future<void> schedule(List<Reminder> reminders);
}

class PhoneReminderService implements ReminderService {
  PhoneReminderService._(this._plugin);
  final FlutterLocalNotificationsPlugin _plugin;

  /// Null where reminders can't work, such as in a browser.
  static Future<ReminderService?> open() async {
    if (kIsWeb ||
        !const {
          TargetPlatform.iOS,
          TargetPlatform.android,
        }.contains(defaultTargetPlatform)) {
      return null;
    }
    try {
      final plugin = FlutterLocalNotificationsPlugin();
      await plugin.initialize(
        settings: const InitializationSettings(
          android: AndroidInitializationSettings('ic_notification'),
          // Permission is asked for when the reminder is switched on.
          iOS: DarwinInitializationSettings(
            requestAlertPermission: false,
            requestBadgePermission: false,
            requestSoundPermission: false,
          ),
        ),
      );
      return PhoneReminderService._(plugin);
    } catch (error) {
      debugPrint('Reminders are unavailable: $error');
      return null;
    }
  }

  @override
  Future<bool> allow() async =>
      await (defaultTargetPlatform == TargetPlatform.iOS
          ? _plugin
                .resolvePlatformSpecificImplementation<
                  IOSFlutterLocalNotificationsPlugin
                >()
                ?.requestPermissions(alert: true, sound: true)
          : _plugin
                .resolvePlatformSpecificImplementation<
                  AndroidFlutterLocalNotificationsPlugin
                >()
                ?.requestNotificationsPermission()) ??
      false;

  @override
  Future<void> schedule(List<Reminder> reminders) async {
    await _plugin.cancelAll();
    for (final (id, (:at, :habit, :name)) in reminders.indexed) {
      await _plugin.zonedSchedule(
        id: id,
        title: name ?? 'Time for your habits',
        body: name == null
            ? 'One tap for each one you’ve done today.'
            : 'One tap when it’s done.',
        // Lets the widget take back the reminder of a habit ticked there. Read
        // by `ios/LifestreakWidget/TickIntent.swift`.
        payload: habit,
        scheduledDate: TZDateTime.from(at, UTC),
        notificationDetails: const NotificationDetails(
          android: AndroidNotificationDetails(
            'daily_reminder',
            'Daily reminder',
          ),
          iOS: DarwinNotificationDetails(),
        ),
        // A few minutes late is fine, and needs no extra permission.
        androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
      );
    }
  }
}

/// Replaced in main(). Null where reminders can't work.
final reminderServiceProvider = Provider<ReminderService?>((ref) => null);
