import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter_local_notifications/flutter_local_notifications.dart';
import 'package:flutter_timezone/flutter_timezone.dart';
import 'package:timezone/data/latest_all.dart' as tzdata;
import 'package:timezone/timezone.dart' as tz;

import '../core/settings.dart';

/// Daily reminders. All are off until the user switches them on in Settings.
abstract final class Reminders {
  static final _plugin = FlutterLocalNotificationsPlugin();
  static bool _ready = false;

  static Future<void> init() async {
    if (_ready) return;
    try {
      tzdata.initializeTimeZones();
      final zone = await FlutterTimezone.getLocalTimezone();
      tz.setLocalLocation(tz.getLocation(zone.identifier));
    } catch (_) {
      // Unknown zone name: fall back to UTC, times will still be close.
    }
    await _plugin.initialize(
      settings: const InitializationSettings(android: AndroidInitializationSettings('ic_stat_fitfeet')),
    );
    _ready = true;
  }

  static Future<bool> askPermission() async {
    await init();
    final android = _plugin.resolvePlatformSpecificImplementation<AndroidFlutterLocalNotificationsPlugin>();
    return await android?.requestNotificationsPermission() ?? true;
  }

  static const _details = NotificationDetails(
    android: AndroidNotificationDetails(
      'fitfeet_reminders',
      'Reminders',
      channelDescription: 'Water, steps, workout and weigh-in reminders',
      icon: 'ic_stat_fitfeet',
      importance: Importance.high,
      priority: Priority.high,
      color: Color(0xFFC6FF00),
    ),
  );

  static const _messages = {
    ReminderKind.water: [
      ('HYDRATE. 💧', 'Down a glass of water. Your muscles will thank you.'),
      ('WATER BREAK', 'Fuel the machine. Drink up.'),
      ('STAY SHARP', 'A glass of water now keeps the energy up.'),
    ],
    ReminderKind.move: [
      ('STEP CHECK 👣', 'Is the goal crushed yet? Open Fit Feet and see.'),
      ('KEEP MOVING', 'A quick walk now finishes the day strong.'),
      ('NO ZERO DAYS', 'Check your steps and close that ring.'),
    ],
    ReminderKind.workout: [
      ('TIME TO TRAIN ⚡', 'No excuses. Lace up and go.'),
      ('GO TIME', "Today's workout won't do itself."),
      ('LET\'S GO', 'Start a workout and make it count.'),
    ],
    ReminderKind.weighIn: [
      ('WEIGH-IN ⚖️', 'Step on the scale and log it.'),
      ('CHECK IN', 'Morning weigh-in keeps you honest.'),
    ],
  };

  /// Re-schedules everything from the current settings.
  static Future<void> apply() async {
    await init();
    await _plugin.cancelAll();
    final s = Settings.I;
    final rnd = math.Random();
    for (final k in ReminderKind.values) {
      if (!s.reminder(k)) continue;
      if (k == ReminderKind.water && !s.on(Feature.water)) continue;
      if (k == ReminderKind.weighIn && !s.on(Feature.weight)) continue;
      final times = k == ReminderKind.water
          ? const [10, 12, 14, 16, 18, 20].map((h) => TimeOfDay(hour: h, minute: 0)).toList()
          : [s.reminderTime(k)];
      for (var i = 0; i < times.length; i++) {
        final msgs = _messages[k]!;
        final (title, body) = msgs[rnd.nextInt(msgs.length)];
        await _plugin.zonedSchedule(
          id: k.index * 100 + i,
          scheduledDate: _next(times[i]),
          notificationDetails: _details,
          androidScheduleMode: AndroidScheduleMode.inexactAllowWhileIdle,
          title: title,
          body: body,
          matchDateTimeComponents: DateTimeComponents.time,
        );
      }
    }
  }

  static tz.TZDateTime _next(TimeOfDay t) {
    final now = tz.TZDateTime.now(tz.local);
    var d = tz.TZDateTime(tz.local, now.year, now.month, now.day, t.hour, t.minute);
    if (!d.isAfter(now)) d = d.add(const Duration(days: 1));
    return d;
  }
}
