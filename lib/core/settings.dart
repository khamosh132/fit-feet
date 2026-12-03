import 'dart:convert';

import 'package:flutter/material.dart';
import 'package:shared_preferences/shared_preferences.dart';

/// Features the user can switch on or off. Anything off disappears from the screens.
enum Feature {
  healthConnect('Health Connect sync', 'Read data from your watch, band and other apps'),
  gps('GPS workouts', 'Track runs, walks and rides with a route map'),
  heartStrap('Heart-rate strap', 'Live heart rate from a Bluetooth strap or armband'),
  floors('Floors climbed', 'Count floors from your devices and the phone sensor'),
  water('Water', 'Log glasses of water'),
  weight('Weight', 'Log your weight and body fat'),
  sleep('Sleep', 'Show and log sleep'),
  gym('Gym log', 'Log sets, reps and weights'),
  badges('Badges & records', 'Earn badges and track personal bests'),
  streaks('Streaks', 'Count days in a row you hit your step goal'),
  vitals('Extra health data', 'Blood oxygen, HRV, blood pressure and more'),
  writeBack('Save to Health Connect', 'Workouts, weight and water also show up in other apps'),
  widget('Home-screen widget', 'Keep the widget updated with today\'s numbers');

  const Feature(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

/// The extra health data types that can each be switched on or off.
enum VitalKind {
  heartRate('Heart rate'),
  restingHr('Resting heart rate'),
  hrv('Heart-rate variability'),
  spo2('Blood oxygen'),
  respiratory('Breathing rate'),
  skinTemp('Skin temperature'),
  sleepStages('Sleep stages'),
  bodyFat('Body fat'),
  bloodPressure('Blood pressure'),
  glucose('Blood sugar');

  const VitalKind(this.title);
  final String title;
}

enum ReminderKind {
  water('Water', 'Every 2 hours, 10 AM to 8 PM'),
  move('Step check', 'A nudge to hit your step goal'),
  workout('Workout', 'Your daily training call'),
  weighIn('Weigh-in', 'A morning reminder to step on the scale');

  const ReminderKind(this.title, this.subtitle);
  final String title;
  final String subtitle;
}

class Settings extends ChangeNotifier {
  Settings._(this._p);

  static late Settings I;

  static Future<Settings> load() async {
    I = Settings._(await SharedPreferences.getInstance());
    return I;
  }

  final SharedPreferences _p;
  SharedPreferences get prefs => _p;

  void _set(String key, Object value) {
    switch (value) {
      case bool v:
        _p.setBool(key, v);
      case int v:
        _p.setInt(key, v);
      case double v:
        _p.setDouble(key, v);
      case String v:
        _p.setString(key, v);
    }
    notifyListeners();
  }

  // ---- Look ----
  ThemeMode get themeMode => ThemeMode.values[_p.getInt('themeMode') ?? ThemeMode.system.index];
  set themeMode(ThemeMode m) => _set('themeMode', m.index);

  // ---- Profile ----
  bool get onboarded => _p.getBool('onboarded') ?? false;
  set onboarded(bool v) => _set('onboarded', v);

  String get name => _p.getString('name') ?? '';
  set name(String v) => _set('name', v.trim());

  int get age => _p.getInt('age') ?? 30;
  set age(int v) {
    _p.setBool('profileDone', true);
    _set('age', v.clamp(10, 100));
  }

  double get weightKg => _p.getDouble('weightKg') ?? 70;
  set weightKg(double v) {
    _p.setBool('profileDone', true);
    _set('weightKg', v.clamp(25.0, 300.0));
  }

  bool get metric => _p.getBool('metric') ?? true;
  set metric(bool v) => _set('metric', v);

  int get maxHr => 220 - age;

  /// True once the user has filled in name/age/weight (or closed the reminder card).
  bool get profileDone => _p.getBool('profileDone') ?? false;
  set profileDone(bool v) => _set('profileDone', v);

  bool get profileCardDismissed => _p.getBool('profileCardDismissed') ?? false;
  set profileCardDismissed(bool v) => _set('profileCardDismissed', v);

  /// The phone step counter permission is asked once, the first time Today opens.
  bool get askedMotion => _p.getBool('askedMotion') ?? false;
  set askedMotion(bool v) => _set('askedMotion', v);

  // ---- Goals ----
  int get stepGoal => _p.getInt('stepGoal') ?? 10000;
  set stepGoal(int v) => _set('stepGoal', v.clamp(1000, 50000));

  int get kcalGoal => _p.getInt('kcalGoal') ?? 500;
  set kcalGoal(int v) => _set('kcalGoal', v.clamp(50, 5000));

  int get activeGoal => _p.getInt('activeGoal') ?? 30;
  set activeGoal(int v) => _set('activeGoal', v.clamp(5, 600));

  int get waterGoalMl => _p.getInt('waterGoalMl') ?? 2500;
  set waterGoalMl(int v) => _set('waterGoalMl', v.clamp(250, 8000));

  int get floorsGoal => _p.getInt('floorsGoal') ?? 10;
  set floorsGoal(int v) => _set('floorsGoal', v.clamp(1, 200));

  int get weeklyWorkoutGoal => _p.getInt('weeklyWorkoutGoal') ?? 4;
  set weeklyWorkoutGoal(int v) => _set('weeklyWorkoutGoal', v.clamp(1, 14));

  int get glassMl => _p.getInt('glassMl') ?? 250;
  set glassMl(int v) => _set('glassMl', v.clamp(50, 1500));

  // ---- Features ----
  bool on(Feature f) => _p.getBool('f_${f.name}') ?? true;
  void setFeature(Feature f, bool v) => _set('f_${f.name}', v);

  bool vital(VitalKind k) => _p.getBool('v_${k.name}') ?? true;
  void setVital(VitalKind k, bool v) => _set('v_${k.name}', v);

  // ---- Reminders ----
  bool reminder(ReminderKind k) => _p.getBool('r_${k.name}') ?? false;
  void setReminder(ReminderKind k, bool v) => _set('r_${k.name}', v);

  TimeOfDay reminderTime(ReminderKind k) {
    final v = _p.getInt('rt_${k.name}');
    if (v != null) return TimeOfDay(hour: v ~/ 60, minute: v % 60);
    return switch (k) {
      ReminderKind.water => const TimeOfDay(hour: 10, minute: 0),
      ReminderKind.move => const TimeOfDay(hour: 18, minute: 0),
      ReminderKind.workout => const TimeOfDay(hour: 7, minute: 0),
      ReminderKind.weighIn => const TimeOfDay(hour: 7, minute: 30),
    };
  }

  void setReminderTime(ReminderKind k, TimeOfDay t) => _set('rt_${k.name}', t.hour * 60 + t.minute);

  // ---- Heart-rate strap ----
  String? get strapAddress => _p.getString('strapAddress');
  String? get strapName => _p.getString('strapName');
  void saveStrap(String? address, String? name) {
    if (address == null) {
      _p.remove('strapAddress');
      _p.remove('strapName');
    } else {
      _p.setString('strapAddress', address);
      _p.setString('strapName', name ?? 'Heart-rate strap');
    }
    notifyListeners();
  }

  // ---- Health Connect state ----
  bool get hcAsked => _p.getBool('hcAsked') ?? false;
  set hcAsked(bool v) => _set('hcAsked', v);

  // ---- Small JSON blobs (badges, records) ----
  Map<String, dynamic> json(String key) {
    final s = _p.getString(key);
    if (s == null) return {};
    try {
      return Map<String, dynamic>.from(jsonDecode(s) as Map);
    } catch (_) {
      return {};
    }
  }

  void setJson(String key, Map<String, dynamic> value) => _set(key, jsonEncode(value));
}
