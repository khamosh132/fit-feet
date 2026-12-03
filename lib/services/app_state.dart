import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:health/health.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/format.dart';
import '../core/settings.dart';
import '../data/db.dart';
import '../data/models.dart';
import 'awards.dart';
import 'health_service.dart';
import 'native.dart';

/// Today's numbers, all in one place.
class Today {
  int steps = 0;
  double kcal = 0;
  double distanceM = 0;
  int floors = 0;
  int activeMin = 0;
  int waterMl = 0;
  SleepNight? sleep;
  int? sleepLoggedMin;
  (int, int, int, Reading)? heart;
  Reading? restingHr;
  double? weightKg;
  DateTime? weightAt;
  double? bodyFat;
  Reading? spo2;
  Reading? hrv;
  Reading? respiratory;
  Reading? skinTemp;
  Reading? bloodPressure;
  Reading? glucose;
  List<Workout> workouts = [];

  /// Where steps came from: 'Health Connect', 'Phone sensor' or null.
  String? stepsSource;
}

class AppState extends ChangeNotifier {
  AppState._();
  static final AppState I = AppState._();

  Today today = Today();
  bool syncing = false;
  DateTime? lastSync;
  int streak = 0;
  int bestStreak = 0;
  Workout? lastWorkout;
  int workoutsThisWeek = 0;

  /// Badges earned during the last refresh, for the celebration popup.
  final List<Award> newAwards = [];

  Timer? _ticker;

  Future<void> start() async {
    await HealthService.I.checkStatus();
    await refresh(full: true);
    // Keep the phone step count fresh while the app is open.
    _ticker?.cancel();
    _ticker = Timer.periodic(const Duration(seconds: 45), (_) => refresh(light: true));
  }

  @override
  void dispose() {
    _ticker?.cancel();
    super.dispose();
  }

  // ---- Phone step counter ----
  // The phone's counter only knows "steps since switch-on", so we remember the
  // last reading and add up the difference for the current day.
  Future<int?> _phoneSteps() async {
    if (!await Permission.activityRecognition.isGranted) return null;
    final v = await Native.readStepCounter();
    if (v == null) return null;
    final p = Settings.I.prefs;
    final today = dayKey(DateTime.now());
    final day = p.getString('pc_day');
    final last = p.getInt('pc_last');
    var count = p.getInt('pc_today') ?? 0;
    if (day != today || last == null) {
      count = day == today ? count : 0;
    } else if (v >= last) {
      // Ignore impossible jumps (sensor glitches).
      final d = v - last;
      if (d < 60000) count += d;
    } else {
      // Phone restarted, the counter began again from zero.
      count += v;
    }
    await p.setString('pc_day', today);
    await p.setInt('pc_last', v);
    await p.setInt('pc_today', count);
    return count;
  }

  Future<void> refresh({bool full = false, bool light = false}) async {
    if (syncing) return;
    syncing = true;
    notifyListeners();
    try {
      final s = Settings.I;
      final hc = HealthService.I;
      final now = DateTime.now();
      final dayStart = startOfDay(now);
      final dayEnd = dayStart.add(const Duration(days: 1));
      final t = light ? today : Today();
      if (!light) {
        t.workouts = await DB.I.workouts(from: dayStart, to: dayEnd);
      }

      // Steps: the higher of Health Connect and the phone's own counter.
      final hcSteps = await hc.steps(dayStart, now);
      final phone = await _phoneSteps();
      if ((hcSteps ?? -1) >= (phone ?? -1) && hcSteps != null) {
        t.steps = hcSteps;
        t.stepsSource = 'Health Connect';
      } else if (phone != null) {
        t.steps = phone;
        t.stepsSource = 'Phone sensor';
      } else {
        t.steps = 0;
        t.stepsSource = null;
      }

      // Distance and calories: from devices if they report them, otherwise estimated from steps.
      final stride = 0.415 * 1.72; // average stride in meters
      final appDist = t.workouts.where((w) => w.source == 'app').fold<double>(0, (a, w) => a + w.distanceM);
      final appKcal = t.workouts.where((w) => w.source == 'app').fold<double>(0, (a, w) => a + w.kcal);
      if (!light || hc.ready) {
        final hcDist = await hc.distance(dayStart, now);
        t.distanceM = math.max(hcDist ?? 0.0, math.max(t.steps * stride, appDist));
        final hcKcal = await hc.activeKcal(dayStart, now);
        final stepKcal = t.steps * 0.04 * (s.weightKg / 70);
        t.kcal = math.max(hcKcal ?? 0.0, stepKcal + appKcal);
      }

      // Active minutes: workouts, or brisk walking estimated from steps.
      final workoutMin = t.workouts.fold<int>(0, (a, w) => a + w.durationS ~/ 60);
      t.activeMin = math.max(workoutMin, t.steps ~/ 110);

      if (!light) {
        // Floors
        if (s.on(Feature.floors)) {
          final hcFloors = await hc.floors(dayStart, now);
          final appFloors = t.workouts.fold<int>(0, (a, w) => a + w.floors);
          t.floors = math.max((hcFloors ?? 0).round(), appFloors);
        }

        // Water
        if (s.on(Feature.water)) {
          final logged = await DB.I.logSum(LogKind.water, dayStart, dayEnd);
          final hcWater = await hc.water(dayStart, now);
          t.waterMl = (logged + (hcWater ?? 0)).round();
        }

        // Sleep
        if (s.on(Feature.sleep)) {
          t.sleep = await hc.lastNight();
          final lastSleep = await DB.I.latestLog(LogKind.sleep);
          if (lastSleep != null && now.difference(lastSleep.time).inHours < 18) {
            t.sleepLoggedMin = lastSleep.value.round();
          }
        }

        // Weight
        if (s.on(Feature.weight)) {
          final mine = await DB.I.latestLog(LogKind.weight);
          final theirs = await hc.latest(HealthDataType.WEIGHT, days: 90);
          if (theirs != null && (mine == null || theirs.time.isAfter(mine.time))) {
            t.weightKg = theirs.value;
            t.weightAt = theirs.time;
          } else if (mine != null) {
            t.weightKg = mine.value;
            t.weightAt = mine.time;
          }
          if (t.weightKg != null && (t.weightKg! - s.weightKg).abs() > 0.01) s.weightKg = t.weightKg!;
          if (s.vital(VitalKind.bodyFat)) {
            final bf = await DB.I.latestLog(LogKind.bodyFat);
            final hbf = await hc.latest(HealthDataType.BODY_FAT_PERCENTAGE, days: 90);
            t.bodyFat = hbf?.value ?? bf?.value;
          }
        }

        // Heart and extra health data
        if (s.vital(VitalKind.heartRate)) t.heart = await hc.heartRate(dayStart, now);
        if (s.on(Feature.vitals)) {
          if (s.vital(VitalKind.restingHr)) t.restingHr = await hc.latest(HealthDataType.RESTING_HEART_RATE);
          if (s.vital(VitalKind.spo2)) t.spo2 = await hc.latest(HealthDataType.BLOOD_OXYGEN);
          if (s.vital(VitalKind.hrv)) t.hrv = await hc.latest(HealthDataType.HEART_RATE_VARIABILITY_RMSSD);
          if (s.vital(VitalKind.respiratory)) t.respiratory = await hc.latest(HealthDataType.RESPIRATORY_RATE);
          if (s.vital(VitalKind.skinTemp)) t.skinTemp = await hc.skinTemp();
          if (s.vital(VitalKind.bloodPressure)) t.bloodPressure = await hc.bloodPressure();
          if (s.vital(VitalKind.glucose)) t.glucose = await hc.latest(HealthDataType.BLOOD_GLUCOSE, days: 30);
        }

        if (full) await _importHistory();
        t.workouts = await DB.I.workouts(from: dayStart, to: dayEnd);
      }

      today = t;
      await DB.I.saveDay(DaySummary(
        day: dayKey(now),
        steps: t.steps,
        kcal: t.kcal,
        distanceM: t.distanceM,
        floors: t.floors,
        activeMin: t.activeMin,
      ));

      await _computeStreak();
      if (!light) {
        final recent = await DB.I.workouts(limit: 1);
        lastWorkout = recent.isEmpty ? null : recent.first;
        final weekStart = dayStart.subtract(Duration(days: now.weekday - 1));
        workoutsThisWeek = (await DB.I.workouts(from: weekStart)).length;
        if (s.on(Feature.badges)) {
          newAwards.addAll(await Awards.check());
        }
      }
      lastSync = DateTime.now();
      await pushWidget();
    } catch (e, st) {
      debugPrint('Refresh failed: $e\n$st');
    } finally {
      syncing = false;
      notifyListeners();
    }
  }

  /// Fills past days and workouts from Health Connect (30 days the first
  /// time, then the last 3 days).
  Future<void> _importHistory() async {
    final hc = HealthService.I;
    if (!hc.ready) return;
    final p = Settings.I.prefs;
    final done = p.getBool('historyImported') ?? false;
    final days = done ? 3 : 30;
    final today = startOfDay(DateTime.now());
    final stride = 0.415 * 1.72;
    for (var i = 1; i <= days; i++) {
      final from = today.subtract(Duration(days: i));
      final to = from.add(const Duration(days: 1));
      final steps = await hc.steps(from, to);
      if (steps == null) continue;
      final existing = (await DB.I.days(from, from))[dayKey(from)];
      final dist = await hc.distance(from, to);
      final kcal = await hc.activeKcal(from, to);
      final floors = await hc.floors(from, to);
      final best = math.max(steps, existing?.steps ?? 0);
      await DB.I.saveDay(DaySummary(
        day: dayKey(from),
        steps: best,
        kcal: math.max(kcal ?? best * 0.04 * (Settings.I.weightKg / 70), existing?.kcal ?? 0.0),
        distanceM: math.max(dist ?? best * stride, existing?.distanceM ?? 0.0),
        floors: math.max((floors ?? 0).round(), existing?.floors ?? 0),
        activeMin: math.max(best ~/ 110, existing?.activeMin ?? 0),
      ));
    }
    final ext = await hc.externalWorkouts(today.subtract(Duration(days: days)), DateTime.now());
    for (final w in ext) {
      if (w.extId != null && await DB.I.hasExternal(w.extId!)) continue;
      await DB.I.saveWorkout(w);
    }
    await p.setBool('historyImported', true);
  }

  Future<void> _computeStreak() async {
    final goal = Settings.I.stepGoal;
    final all = await DB.I.allDays();
    final met = {for (final d in all) if (d.steps >= goal) d.day};
    final today = startOfDay(DateTime.now());
    var day = met.contains(dayKey(today)) ? today : today.subtract(const Duration(days: 1));
    var n = 0;
    while (met.contains(dayKey(day))) {
      n++;
      day = day.subtract(const Duration(days: 1));
    }
    streak = n;
    // Longest run ever.
    var best = 0, run = 0;
    DateTime? prev;
    final sorted = met.toList()..sort();
    for (final k in sorted) {
      final d = parseDayKey(k);
      run = (prev != null && d.difference(prev).inHours.abs() <= 25) ? run + 1 : 1;
      best = math.max(best, run);
      prev = d;
    }
    bestStreak = best;
  }

  Future<void> pushWidget() async {
    final s = Settings.I;
    if (!s.on(Feature.widget)) return;
    await Native.updateWidget({
      'steps': today.steps,
      'goal': s.stepGoal,
      'kcal': today.kcal.round(),
      'streak': streak,
      'showKcal': true,
      'showStreak': s.on(Feature.streaks),
    });
  }

  // ---- Quick actions from the UI ----
  Future<void> addWater(int ml) async {
    final now = DateTime.now();
    await DB.I.addLog(LogEntry(kind: LogKind.water, time: now, value: ml.toDouble()));
    today.waterMl += ml;
    notifyListeners();
    unawaited(HealthService.I.writeValue(HealthDataType.WATER, ml / 1000, now));
    final got = await Awards.check();
    if (got.isNotEmpty) {
      newAwards.addAll(got);
      notifyListeners();
    }
  }

  Future<void> addWeight(double kg, {double? bodyFat}) async {
    final now = DateTime.now();
    await DB.I.addLog(LogEntry(kind: LogKind.weight, time: now, value: kg));
    unawaited(HealthService.I.writeValue(HealthDataType.WEIGHT, kg, now));
    if (bodyFat != null) {
      await DB.I.addLog(LogEntry(kind: LogKind.bodyFat, time: now, value: bodyFat));
      unawaited(HealthService.I.writeValue(HealthDataType.BODY_FAT_PERCENTAGE, bodyFat, now));
    }
    Settings.I.weightKg = kg;
    today.weightKg = kg;
    today.weightAt = now;
    if (bodyFat != null) today.bodyFat = bodyFat;
    notifyListeners();
  }

  Future<void> addSleep(DateTime bed, DateTime wake) async {
    final mins = wake.difference(bed).inMinutes;
    if (mins <= 0) return;
    await DB.I.addLog(LogEntry(
      kind: LogKind.sleep,
      time: wake,
      value: mins.toDouble(),
      extra: bed.millisecondsSinceEpoch.toString(),
    ));
    today.sleepLoggedMin = mins;
    notifyListeners();
  }

  Future<void> workoutSaved() => refresh();
}
