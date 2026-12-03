import 'dart:math' as math;

import '../core/format.dart';
import '../core/settings.dart';
import '../data/db.dart';
import '../data/models.dart';
import '../ui/ff_icons.dart';

/// Stats the badges are checked against.
class AwardStats {
  AwardStats({
    required this.workouts,
    required this.days,
    required this.streak,
    required this.waterToday,
    required this.gymLogs,
  });

  final List<Workout> workouts;
  final List<DaySummary> days;
  final int streak;
  final int waterToday;
  final int gymLogs;

  int get maxSteps => days.fold(0, (a, d) => math.max(a, d.steps));
  int get maxFloors => days.fold(0, (a, d) => math.max(a, d.floors));
  double get totalKm => workouts.fold<double>(0, (a, w) => a + w.distanceM) / 1000;
  double longest(WorkoutType? t) => workouts
      .where((w) => t == null || w.type == t)
      .fold<double>(0, (a, w) => math.max(a, w.distanceM));
}

class Award {
  const Award(this.id, this.title, this.desc, this.icon, this.tier, this.test);
  final String id;
  final String title;
  final String desc;
  final String icon;

  /// 1 bronze-ish (orange), 2 volt, 3 legendary (violet).
  final int tier;
  final bool Function(AwardStats s) test;
}

abstract final class Awards {
  static final List<Award> all = [
    Award('first', 'FIRST BLOOD', 'Finish your first workout', FF.bolt, 1, (s) => s.workouts.isNotEmpty),
    Award('goal', 'GOAL CRUSHER', 'Hit your daily step goal', FF.target, 1,
        (s) => s.maxSteps >= Settings.I.stepGoal),
    Award('10k', 'TEN K CLUB', '10,000 steps in one day', FF.steps, 1, (s) => s.maxSteps >= 10000),
    Award('20k', 'STEP MONSTER', '20,000 steps in one day', FF.foot, 2, (s) => s.maxSteps >= 20000),
    Award('30k', 'LEGS OF STEEL', '30,000 steps in one day', FF.crown, 3, (s) => s.maxSteps >= 30000),
    Award('s3', 'HEATING UP', '3-day step streak', FF.flame, 1, (s) => s.streak >= 3),
    Award('s7', 'ON FIRE', '7-day step streak', FF.flame, 2, (s) => s.streak >= 7),
    Award('s30', 'UNSTOPPABLE', '30-day step streak', FF.flame, 3, (s) => s.streak >= 30),
    Award('5k', '5K DONE', 'Run 5 km in one go', FF.run, 1, (s) => s.longest(WorkoutType.run) >= 5000),
    Award('10krun', '10K WARRIOR', 'Run 10 km in one go', FF.run, 2, (s) => s.longest(WorkoutType.run) >= 10000),
    Award('half', 'HALF BEAST', 'Run a half marathon distance', FF.crown, 3,
        (s) => s.longest(WorkoutType.run) >= 21097),
    Award('ride50', 'ROAD WARRIOR', 'Ride 50 km in one go', FF.bike, 2, (s) => s.longest(WorkoutType.ride) >= 50000),
    Award('km100', 'CENTURY', '100 km of workouts in total', FF.route, 2, (s) => s.totalKm >= 100),
    Award('km500', 'GLOBE TROTTER', '500 km of workouts in total', FF.route, 3, (s) => s.totalKm >= 500),
    Award('w10', 'GRINDER', 'Finish 10 workouts', FF.dumbbell, 1, (s) => s.workouts.length >= 10),
    Award('w50', 'MACHINE', 'Finish 50 workouts', FF.dumbbell, 2, (s) => s.workouts.length >= 50),
    Award('w100', 'LEGEND', 'Finish 100 workouts', FF.trophy, 3, (s) => s.workouts.length >= 100),
    Award('early', 'EARLY BIRD', 'Start a workout before 7 AM', FF.timer, 1,
        (s) => s.workouts.any((w) => w.start.hour < 7)),
    Award('night', 'NIGHT OWL', 'Start a workout after 9 PM', FF.moon, 1,
        (s) => s.workouts.any((w) => w.start.hour >= 21)),
    Award('sky', 'SKY WALKER', 'Climb 25 floors in one day', FF.stairs, 2, (s) => s.maxFloors >= 25),
    Award('water', 'HYDRATED', 'Hit your water goal', FF.drop, 1, (s) => s.waterToday >= Settings.I.waterGoalMl),
    Award('strap', 'WIRED IN', 'Train with a heart-rate strap', FF.heart, 1, (s) => s.workouts.any((w) => w.usedStrap)),
    Award('iron', 'IRON', 'Log your first gym session', FF.dumbbell, 1,
        (s) => s.workouts.any((w) => w.type == WorkoutType.gym && w.sets.isNotEmpty)),
    Award('hour', 'ENDURANCE', 'One workout over 60 minutes', FF.timer, 2,
        (s) => s.workouts.any((w) => w.durationS >= 3600)),
  ];

  static Map<String, dynamic> earned() => Settings.I.json('awards');

  static DateTime? earnedAt(String id) {
    final v = earned()[id];
    return v is int ? DateTime.fromMillisecondsSinceEpoch(v) : null;
  }

  static Future<AwardStats> stats() async {
    final now = DateTime.now();
    final day = startOfDay(now);
    final workouts = (await DB.I.workouts()).where((w) => w.source == 'app' || w.type != WorkoutType.other).toList();
    final days = await DB.I.allDays();
    final water = await DB.I.logSum(LogKind.water, day, day.add(const Duration(days: 1)));
    return AwardStats(
      workouts: workouts,
      days: days,
      streak: _streak(days),
      waterToday: water.round(),
      gymLogs: workouts.where((w) => w.type == WorkoutType.gym).length,
    );
  }

  static int _streak(List<DaySummary> days) {
    final goal = Settings.I.stepGoal;
    final met = {for (final d in days) if (d.steps >= goal) d.day};
    var d = startOfDay(DateTime.now());
    if (!met.contains(dayKey(d))) d = d.subtract(const Duration(days: 1));
    var n = 0;
    while (met.contains(dayKey(d))) {
      n++;
      d = d.subtract(const Duration(days: 1));
    }
    return n;
  }

  /// Checks every badge and returns the ones earned just now.
  static Future<List<Award>> check() async {
    if (!Settings.I.on(Feature.badges)) return [];
    final s = await stats();
    final got = earned();
    final fresh = <Award>[];
    for (final a in all) {
      if (got.containsKey(a.id)) continue;
      if (a.test(s)) {
        got[a.id] = DateTime.now().millisecondsSinceEpoch;
        fresh.add(a);
      }
    }
    if (fresh.isNotEmpty) Settings.I.setJson('awards', got);
    return fresh;
  }

  /// Personal bests: (label, value, unit, when, icon).
  static Future<List<(String, String, String, DateTime?, String)>> records() async {
    final workouts = await DB.I.workouts();
    final days = await DB.I.allDays();
    final out = <(String, String, String, DateTime?, String)>[];

    if (days.isNotEmpty) {
      final best = days.reduce((a, b) => a.steps >= b.steps ? a : b);
      if (best.steps > 0) out.add(('MOST STEPS', Fmt.int0(best.steps), 'STEPS', parseDayKey(best.day), FF.steps));
      final fl = days.reduce((a, b) => a.floors >= b.floors ? a : b);
      if (fl.floors > 0) out.add(('MOST FLOORS', '${fl.floors}', 'FLOORS', parseDayKey(fl.day), FF.stairs));
    }

    final gps = workouts.where((w) => w.distanceM > 0).toList();
    if (gps.isNotEmpty) {
      final far = gps.reduce((a, b) => a.distanceM >= b.distanceM ? a : b);
      out.add(('LONGEST DISTANCE', Fmt.dist(far.distanceM), Fmt.distUnit, far.start, FF.route));
    }
    if (workouts.isNotEmpty) {
      final long = workouts.reduce((a, b) => a.durationS >= b.durationS ? a : b);
      out.add(('LONGEST WORKOUT', Fmt.clock(Duration(seconds: long.durationS)), 'TIME', long.start, FF.timer));
    }

    // Fastest single split and fastest 5 km, from runs.
    int? bestSplit;
    DateTime? bestSplitAt;
    int? best5k;
    DateTime? best5kAt;
    final splitsFor5k = (5000 / Fmt.splitMeters).ceil();
    for (final w in workouts.where((w) => w.type == WorkoutType.run)) {
      for (final s in w.splitsS) {
        if (s > 90 && (bestSplit == null || s < bestSplit)) {
          bestSplit = s;
          bestSplitAt = w.start;
        }
      }
      if (Fmt.metric && w.splitsS.length >= splitsFor5k) {
        for (var i = 0; i + splitsFor5k <= w.splitsS.length; i++) {
          final t = w.splitsS.sublist(i, i + splitsFor5k).fold<int>(0, (a, b) => a + b);
          if (best5k == null || t < best5k) {
            best5k = t;
            best5kAt = w.start;
          }
        }
      }
    }
    if (bestSplit != null) {
      out.add(('FASTEST ${Fmt.distUnit}', Fmt.clock(Duration(seconds: bestSplit)), 'PACE', bestSplitAt, FF.bolt));
    }
    if (best5k != null) {
      out.add(('FASTEST 5K', Fmt.clock(Duration(seconds: best5k)), 'TIME', best5kAt, FF.run));
    }
    final hr = workouts.where((w) => w.maxHr != null).toList();
    if (hr.isNotEmpty) {
      final top = hr.reduce((a, b) => a.maxHr! >= b.maxHr! ? a : b);
      out.add(('HIGHEST HEART RATE', '${top.maxHr}', 'BPM', top.start, FF.heart));
    }
    return out;
  }
}
