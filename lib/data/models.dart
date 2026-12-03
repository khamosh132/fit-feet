import 'dart:convert';

import '../ui/ff_icons.dart';

enum WorkoutType {
  run('RUN', FF.run, 'Run', true),
  walk('WALK', FF.walk, 'Walk', true),
  ride('RIDE', FF.bike, 'Ride', true),
  hike('HIKE', FF.mountain, 'Hike', true),
  gym('GYM', FF.dumbbell, 'Gym', false),
  other('TRAIN', FF.bolt, 'Workout', false);

  const WorkoutType(this.label, this.icon, this.title, this.usesGps);
  final String label;
  final String icon;
  final String title;
  final bool usesGps;

  static WorkoutType parse(String? s) =>
      WorkoutType.values.firstWhere((t) => t.name == s, orElse: () => WorkoutType.other);
}

class GymSet {
  GymSet(this.exercise, this.reps, this.kg);
  final String exercise;
  final int reps;
  final double kg;

  Map<String, dynamic> toJson() => {'e': exercise, 'r': reps, 'k': kg};
  static GymSet fromJson(Map<String, dynamic> j) =>
      GymSet(j['e'] as String? ?? '', (j['r'] as num?)?.toInt() ?? 0, (j['k'] as num?)?.toDouble() ?? 0);
}

class Workout {
  Workout({
    this.id,
    required this.type,
    required this.start,
    required this.end,
    required this.durationS,
    this.distanceM = 0,
    this.kcal = 0,
    this.avgHr,
    this.maxHr,
    this.elevGainM = 0,
    this.route = const [],
    this.splitsS = const [],
    this.hr = const [],
    this.sets = const [],
    this.source = 'app',
    this.extId,
    this.title,
    this.usedStrap = false,
  });

  int? id;
  final WorkoutType type;
  final DateTime start;
  final DateTime end;
  final int durationS;
  final double distanceM;
  final double kcal;
  final int? avgHr;
  final int? maxHr;
  final double elevGainM;

  /// Route points as (lat, lng).
  final List<(double, double)> route;

  /// Seconds taken for each full km (or mile).
  final List<int> splitsS;

  /// Heart-rate samples as (seconds from start, bpm).
  final List<(int, int)> hr;
  final List<GymSet> sets;

  /// 'app' for workouts recorded here, 'hc' for ones imported from Health Connect.
  final String source;
  final String? extId;
  final String? title;
  final bool usedStrap;

  int get floors => (elevGainM / 3).floor();
  double get avgSpeed => durationS > 0 ? distanceM / durationS : 0;
  String get displayTitle => title ?? type.title;

  Map<String, Object?> toRow() => {
        'id': id,
        'type': type.name,
        'startMs': start.millisecondsSinceEpoch,
        'endMs': end.millisecondsSinceEpoch,
        'durationS': durationS,
        'distanceM': distanceM,
        'kcal': kcal,
        'avgHr': avgHr,
        'maxHr': maxHr,
        'elevGainM': elevGainM,
        'route': jsonEncode([
          for (final p in route) [double.parse(p.$1.toStringAsFixed(6)), double.parse(p.$2.toStringAsFixed(6))]
        ]),
        'splits': jsonEncode(splitsS),
        'hr': jsonEncode([
          for (final h in hr) [h.$1, h.$2]
        ]),
        'sets': jsonEncode([for (final s in sets) s.toJson()]),
        'source': source,
        'extId': extId,
        'title': title,
        'strap': usedStrap ? 1 : 0,
      };

  static Workout fromRow(Map<String, Object?> r) {
    List<dynamic> list(Object? v) {
      if (v is! String || v.isEmpty) return const [];
      try {
        return jsonDecode(v) as List<dynamic>;
      } catch (_) {
        return const [];
      }
    }

    return Workout(
      id: r['id'] as int?,
      type: WorkoutType.parse(r['type'] as String?),
      start: DateTime.fromMillisecondsSinceEpoch(r['startMs'] as int),
      end: DateTime.fromMillisecondsSinceEpoch(r['endMs'] as int),
      durationS: (r['durationS'] as num?)?.toInt() ?? 0,
      distanceM: (r['distanceM'] as num?)?.toDouble() ?? 0,
      kcal: (r['kcal'] as num?)?.toDouble() ?? 0,
      avgHr: (r['avgHr'] as num?)?.toInt(),
      maxHr: (r['maxHr'] as num?)?.toInt(),
      elevGainM: (r['elevGainM'] as num?)?.toDouble() ?? 0,
      route: [
        for (final p in list(r['route'])) (((p as List)[0] as num).toDouble(), (p[1] as num).toDouble())
      ],
      splitsS: [for (final s in list(r['splits'])) (s as num).toInt()],
      hr: [
        for (final h in list(r['hr'])) (((h as List)[0] as num).toInt(), (h[1] as num).toInt())
      ],
      sets: [for (final s in list(r['sets'])) GymSet.fromJson(Map<String, dynamic>.from(s as Map))],
      source: r['source'] as String? ?? 'app',
      extId: r['extId'] as String?,
      title: r['title'] as String?,
      usedStrap: (r['strap'] as int? ?? 0) == 1,
    );
  }
}

enum LogKind { water, weight, bodyFat, sleep }

class LogEntry {
  LogEntry({this.id, required this.kind, required this.time, required this.value, this.extra});

  int? id;
  final LogKind kind;
  final DateTime time;

  /// water: ml, weight: kg, bodyFat: %, sleep: minutes.
  final double value;

  /// sleep: bedtime in ms since epoch.
  final String? extra;

  Map<String, Object?> toRow() => {
        'id': id,
        'kind': kind.name,
        'ts': time.millisecondsSinceEpoch,
        'value': value,
        'extra': extra,
      };

  static LogEntry fromRow(Map<String, Object?> r) => LogEntry(
        id: r['id'] as int?,
        kind: LogKind.values.firstWhere((k) => k.name == r['kind'], orElse: () => LogKind.water),
        time: DateTime.fromMillisecondsSinceEpoch(r['ts'] as int),
        value: (r['value'] as num).toDouble(),
        extra: r['extra'] as String?,
      );
}

/// One day's totals, kept so history and charts work offline.
class DaySummary {
  DaySummary({
    required this.day,
    this.steps = 0,
    this.kcal = 0,
    this.distanceM = 0,
    this.floors = 0,
    this.activeMin = 0,
  });

  final String day;
  final int steps;
  final double kcal;
  final double distanceM;
  final int floors;
  final int activeMin;

  Map<String, Object?> toRow() => {
        'day': day,
        'steps': steps,
        'kcal': kcal,
        'distanceM': distanceM,
        'floors': floors,
        'activeMin': activeMin,
      };

  static DaySummary fromRow(Map<String, Object?> r) => DaySummary(
        day: r['day'] as String,
        steps: (r['steps'] as num?)?.toInt() ?? 0,
        kcal: (r['kcal'] as num?)?.toDouble() ?? 0,
        distanceM: (r['distanceM'] as num?)?.toDouble() ?? 0,
        floors: (r['floors'] as num?)?.toInt() ?? 0,
        activeMin: (r['activeMin'] as num?)?.toInt() ?? 0,
      );
}
