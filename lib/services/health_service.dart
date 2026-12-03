import 'package:flutter/foundation.dart';
import 'package:health/health.dart';

import '../core/settings.dart';
import '../data/models.dart';

enum HcStatus { unknown, unavailable, needsInstall, notConnected, connected }

/// One reading of a health value.
class Reading {
  Reading(this.value, this.time, {this.value2, this.source});
  final double value;
  final double? value2;
  final DateTime time;
  final String? source;
}

class SleepNight {
  SleepNight(this.start, this.end, this.stages);
  final DateTime start;
  final DateTime end;

  /// Minutes per stage: deep, light, rem, awake.
  final Map<String, int> stages;
  int get minutes => end.difference(start).inMinutes - (stages['awake'] ?? 0);
}

/// Everything Health Connect related. Every call is wrapped so a missing
/// permission or an old Health Connect never crashes the app.
class HealthService {
  HealthService._();
  static final HealthService I = HealthService._();

  final Health _h = Health();
  bool _configured = false;
  HcStatus status = HcStatus.unknown;
  bool _skinTempAvailable = false;

  Future<void> _configure() async {
    if (_configured) return;
    await _h.configure();
    _configured = true;
  }

  static const _readCore = [
    HealthDataType.STEPS,
    HealthDataType.DISTANCE_DELTA,
    HealthDataType.ACTIVE_ENERGY_BURNED,
    HealthDataType.TOTAL_CALORIES_BURNED,
    HealthDataType.FLIGHTS_CLIMBED,
    HealthDataType.WORKOUT,
    HealthDataType.HEART_RATE,
    HealthDataType.RESTING_HEART_RATE,
    HealthDataType.SLEEP_SESSION,
    HealthDataType.SLEEP_ASLEEP,
    HealthDataType.SLEEP_DEEP,
    HealthDataType.SLEEP_LIGHT,
    HealthDataType.SLEEP_REM,
    HealthDataType.SLEEP_AWAKE,
    HealthDataType.WEIGHT,
    HealthDataType.BODY_FAT_PERCENTAGE,
    HealthDataType.WATER,
    HealthDataType.BLOOD_OXYGEN,
    HealthDataType.HEART_RATE_VARIABILITY_RMSSD,
    HealthDataType.RESPIRATORY_RATE,
    HealthDataType.BLOOD_PRESSURE_SYSTOLIC,
    HealthDataType.BLOOD_PRESSURE_DIASTOLIC,
    HealthDataType.BLOOD_GLUCOSE,
  ];

  static const _write = [
    HealthDataType.WORKOUT,
    HealthDataType.DISTANCE_DELTA,
    HealthDataType.TOTAL_CALORIES_BURNED,
    HealthDataType.WEIGHT,
    HealthDataType.BODY_FAT_PERCENTAGE,
    HealthDataType.WATER,
  ];

  Future<HcStatus> checkStatus() async {
    try {
      await _configure();
      final s = await _h.getHealthConnectSdkStatus();
      if (s == HealthConnectSdkStatus.sdkUnavailableProviderUpdateRequired) {
        status = HcStatus.needsInstall;
      } else if (s != HealthConnectSdkStatus.sdkAvailable) {
        status = HcStatus.unavailable;
      } else {
        _skinTempAvailable = await _h.isSkinTemperatureAvailable();
        final has = await _h.hasPermissions([HealthDataType.STEPS]);
        status = has == true ? HcStatus.connected : HcStatus.notConnected;
      }
    } catch (e) {
      debugPrint('HC status failed: $e');
      status = HcStatus.unavailable;
    }
    return status;
  }

  Future<void> install() => _h.installHealthConnect();

  /// Opens the Health Connect permission screen. Returns true if anything was allowed.
  Future<bool> connect() async {
    try {
      await _configure();
      final types = <HealthDataType>[..._readCore];
      if (_skinTempAvailable) types.add(HealthDataType.SKIN_TEMPERATURE);
      final access = <HealthDataAccess>[
        for (final t in types) _write.contains(t) ? HealthDataAccess.READ_WRITE : HealthDataAccess.READ,
      ];
      final ok = await _h.requestAuthorization(types, permissions: access);
      try {
        await _h.requestHealthDataHistoryAuthorization();
      } catch (_) {}
      Settings.I.hcAsked = true;
      await checkStatus();
      return ok;
    } catch (e) {
      debugPrint('HC connect failed: $e');
      return false;
    }
  }

  bool get ready => status == HcStatus.connected && Settings.I.on(Feature.healthConnect);

  Future<List<HealthDataPoint>> _read(HealthDataType t, DateTime from, DateTime to) async {
    if (!ready) return <HealthDataPoint>[];
    try {
      return List.of(await _h.getHealthDataFromTypes(types: [t], startTime: from, endTime: to));
    } catch (e) {
      debugPrint('HC read $t failed: $e');
      return <HealthDataPoint>[];
    }
  }

  static double _num(HealthDataPoint p) {
    final v = p.value;
    if (v is NumericHealthValue) return v.numericValue.toDouble();
    if (v is SkinTemperatureHealthValue) return v.temperatureDelta;
    return 0;
  }

  Future<int?> steps(DateTime from, DateTime to) async {
    if (!ready) return null;
    try {
      return await _h.getTotalStepsInInterval(from, to);
    } catch (e) {
      debugPrint('HC steps failed: $e');
      return null;
    }
  }

  Future<double?> _sum(HealthDataType t, DateTime from, DateTime to) async {
    final pts = await _read(t, from, to);
    if (pts.isEmpty) return null;
    return pts.fold<double>(0, (a, p) => a + _num(p));
  }

  Future<double?> distance(DateTime from, DateTime to) => _sum(HealthDataType.DISTANCE_DELTA, from, to);
  Future<double?> activeKcal(DateTime from, DateTime to) => _sum(HealthDataType.ACTIVE_ENERGY_BURNED, from, to);
  Future<double?> floors(DateTime from, DateTime to) => _sum(HealthDataType.FLIGHTS_CLIMBED, from, to);

  /// Water in ml.
  Future<double?> water(DateTime from, DateTime to) async {
    final pts = await _read(HealthDataType.WATER, from, to);
    final others = pts.where((p) => !_isMine(p));
    if (others.isEmpty) return null;
    return others.fold<double>(0, (a, p) => a + _num(p) * 1000);
  }

  static bool _isMine(HealthDataPoint p) => p.sourceId.contains('fitfeet');

  Future<Reading?> latest(HealthDataType t, {int days = 7}) async {
    final now = DateTime.now();
    final pts = await _read(t, now.subtract(Duration(days: days)), now);
    if (pts.isEmpty) return null;
    pts.sort((a, b) => a.dateTo.compareTo(b.dateTo));
    final p = pts.last;
    return Reading(_num(p), p.dateTo, source: p.sourceName);
  }

  Future<List<Reading>> series(HealthDataType t, DateTime from, DateTime to) async {
    final pts = await _read(t, from, to);
    pts.sort((a, b) => a.dateFrom.compareTo(b.dateFrom));
    return [for (final p in pts) Reading(_num(p), p.dateFrom, source: p.sourceName)];
  }

  Future<Reading?> bloodPressure() async {
    final now = DateTime.now();
    final from = now.subtract(const Duration(days: 30));
    final sys = await _read(HealthDataType.BLOOD_PRESSURE_SYSTOLIC, from, now);
    final dia = await _read(HealthDataType.BLOOD_PRESSURE_DIASTOLIC, from, now);
    if (sys.isEmpty) return null;
    sys.sort((a, b) => a.dateTo.compareTo(b.dateTo));
    dia.sort((a, b) => a.dateTo.compareTo(b.dateTo));
    return Reading(_num(sys.last), sys.last.dateTo, value2: dia.isEmpty ? null : _num(dia.last));
  }

  /// Heart rate summary for a period: (min, avg, max, latest).
  Future<(int, int, int, Reading)?> heartRate(DateTime from, DateTime to) async {
    final pts = await _read(HealthDataType.HEART_RATE, from, to);
    if (pts.isEmpty) return null;
    pts.sort((a, b) => a.dateTo.compareTo(b.dateTo));
    final vals = pts.map(_num).toList();
    final mn = vals.reduce((a, b) => a < b ? a : b).round();
    final mx = vals.reduce((a, b) => a > b ? a : b).round();
    final avg = (vals.reduce((a, b) => a + b) / vals.length).round();
    return (mn, avg, mx, Reading(vals.last, pts.last.dateTo));
  }

  /// Last night's sleep (sessions ending since yesterday 6 PM).
  Future<SleepNight?> lastNight() async {
    final now = DateTime.now();
    final from = DateTime(now.year, now.month, now.day).subtract(const Duration(hours: 6));
    final sessions = await _read(HealthDataType.SLEEP_SESSION, from.subtract(const Duration(hours: 12)), now);
    final ended = sessions.where((s) => s.dateTo.isAfter(from)).toList();
    if (ended.isEmpty) return null;
    ended.sort((a, b) => a.dateTo.compareTo(b.dateTo));
    final s = ended.last;
    int mins(List<HealthDataPoint> pts) => pts
        .where((p) => !p.dateFrom.isBefore(s.dateFrom) && !p.dateTo.isAfter(s.dateTo))
        .fold<int>(0, (a, p) => a + p.dateTo.difference(p.dateFrom).inMinutes);
    final stages = <String, int>{};
    if (Settings.I.vital(VitalKind.sleepStages)) {
      stages['deep'] = mins(await _read(HealthDataType.SLEEP_DEEP, s.dateFrom, s.dateTo));
      stages['light'] = mins(await _read(HealthDataType.SLEEP_LIGHT, s.dateFrom, s.dateTo));
      stages['rem'] = mins(await _read(HealthDataType.SLEEP_REM, s.dateFrom, s.dateTo));
      stages['awake'] = mins(await _read(HealthDataType.SLEEP_AWAKE, s.dateFrom, s.dateTo));
    }
    return SleepNight(s.dateFrom, s.dateTo, stages);
  }

  Future<Reading?> skinTemp() async {
    if (!_skinTempAvailable) return null;
    return latest(HealthDataType.SKIN_TEMPERATURE, days: 14);
  }

  /// Workouts recorded by other apps and devices.
  Future<List<Workout>> externalWorkouts(DateTime from, DateTime to) async {
    final pts = await _read(HealthDataType.WORKOUT, from, to);
    final out = <Workout>[];
    for (final p in pts) {
      if (_isMine(p)) continue;
      final v = p.value;
      if (v is! WorkoutHealthValue) continue;
      final type = switch (v.workoutActivityType) {
        HealthWorkoutActivityType.RUNNING || HealthWorkoutActivityType.RUNNING_TREADMILL => WorkoutType.run,
        HealthWorkoutActivityType.WALKING => WorkoutType.walk,
        HealthWorkoutActivityType.BIKING => WorkoutType.ride,
        HealthWorkoutActivityType.HIKING => WorkoutType.hike,
        HealthWorkoutActivityType.STRENGTH_TRAINING ||
        HealthWorkoutActivityType.TRADITIONAL_STRENGTH_TRAINING ||
        HealthWorkoutActivityType.FUNCTIONAL_STRENGTH_TRAINING ||
        HealthWorkoutActivityType.WEIGHTLIFTING =>
          WorkoutType.gym,
        _ => WorkoutType.other,
      };
      out.add(Workout(
        type: type,
        start: p.dateFrom,
        end: p.dateTo,
        durationS: p.dateTo.difference(p.dateFrom).inSeconds,
        distanceM: (v.totalDistance ?? 0).toDouble(),
        kcal: (v.totalEnergyBurned ?? 0).toDouble(),
        source: 'hc',
        extId: p.uuid,
        title: '${type.title} · ${p.sourceName}',
      ));
    }
    return out;
  }

  // ---- Writing back ----
  bool get _canWrite => ready && Settings.I.on(Feature.writeBack);

  Future<void> writeWorkout(Workout w) async {
    if (!_canWrite) return;
    final type = switch (w.type) {
      WorkoutType.run => HealthWorkoutActivityType.RUNNING,
      WorkoutType.walk => HealthWorkoutActivityType.WALKING,
      WorkoutType.ride => HealthWorkoutActivityType.BIKING,
      WorkoutType.hike => HealthWorkoutActivityType.HIKING,
      WorkoutType.gym => HealthWorkoutActivityType.STRENGTH_TRAINING,
      WorkoutType.other => HealthWorkoutActivityType.OTHER,
    };
    try {
      await _h.writeWorkoutData(
        activityType: type,
        start: w.start,
        end: w.end,
        totalDistance: w.distanceM > 0 ? w.distanceM.round() : null,
        totalEnergyBurned: w.kcal > 0 ? w.kcal.round() : null,
        title: 'Fit Feet ${w.type.title}',
      );
    } catch (e) {
      debugPrint('HC write workout failed: $e');
    }
  }

  Future<void> writeValue(HealthDataType t, double value, DateTime at) async {
    if (!_canWrite) return;
    try {
      final end = (t == HealthDataType.WATER) ? at.add(const Duration(seconds: 1)) : null;
      await _h.writeHealthData(value: value, type: t, startTime: at, endTime: end);
    } catch (e) {
      debugPrint('HC write $t failed: $e');
    }
  }
}
