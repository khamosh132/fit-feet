import 'dart:math' as math;

import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../data/db.dart';
import '../../data/models.dart';
import '../../services/app_state.dart';
import '../ff_icons.dart';
import '../route_map.dart';
import '../theme.dart';
import '../widgets.dart';
import 'share_card.dart';

/// Compact workout row used in lists.
class WorkoutCard extends StatelessWidget {
  const WorkoutCard({super.key, required this.workout});
  final Workout workout;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final w = workout;
    final main = w.distanceM > 0
        ? '${Fmt.dist(w.distanceM)} ${Fmt.distUnit}'
        : Fmt.clock(Duration(seconds: w.durationS));
    return SlashCard(
      onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => WorkoutDetail(workout: w))),
      child: Row(
        children: [
          Container(
            width: 48,
            height: 48,
            decoration: ShapeDecoration(
              color: w.source == 'app' ? c.volt : c.surface2,
              shape: const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(10))),
            ),
            child: Center(child: FFIcon(w.type.icon, size: 28, color: w.source == 'app' ? c.onVolt : c.text)),
          ),
          const SizedBox(width: 14),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(w.displayTitle.toUpperCase(),
                    style: FFText.label(14, color: c.text), maxLines: 1, overflow: TextOverflow.ellipsis),
                const SizedBox(height: 2),
                Text('${Fmt.weekday(w.start)} ${Fmt.dayMonth(w.start)} · ${Fmt.time(w.start)}',
                    style: FFText.body(12.5, color: c.muted)),
              ],
            ),
          ),
          Column(
            crossAxisAlignment: CrossAxisAlignment.end,
            children: [
              Text(main, style: FFText.punch(24, color: c.text)),
              Text('${Fmt.int0(w.kcal)} KCAL', style: FFText.label(11, color: c.blaze)),
            ],
          ),
        ],
      ),
    );
  }
}

class WorkoutDetail extends StatelessWidget {
  const WorkoutDetail({super.key, required this.workout, this.justFinished = false});
  final Workout workout;
  final bool justFinished;

  Future<void> _delete(BuildContext context) async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('DELETE WORKOUT?', style: FFText.punch(26, color: ctx.ff.text)),
        content: const Text('It will be removed from Fit Feet.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('CANCEL')),
          TextButton(
            onPressed: () => Navigator.pop(ctx, true),
            child: Text('DELETE', style: TextStyle(color: ctx.ff.red)),
          ),
        ],
      ),
    );
    if (ok != true || workout.id == null) return;
    await DB.I.deleteWorkout(workout.id!);
    AppState.I.refresh();
    if (context.mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final w = workout;
    final ride = w.type == WorkoutType.ride;
    final stats = <(String, String, String, Color)>[
      ('TIME', Fmt.clock(Duration(seconds: w.durationS)), '', c.text),
      if (w.distanceM > 0) ('DISTANCE', Fmt.dist(w.distanceM), Fmt.distUnit, c.voltText),
      if (w.distanceM > 0)
        ride
            ? ('AVG SPEED', Fmt.speed(w.avgSpeed), Fmt.speedUnit, c.text)
            : ('AVG PACE', Fmt.pace(w.avgSpeed), Fmt.paceUnit, c.text),
      ('CALORIES', Fmt.int0(w.kcal), 'KCAL', c.blaze),
      if (w.avgHr != null) ('AVG HEART', '${w.avgHr}', 'BPM', c.red),
      if (w.maxHr != null) ('MAX HEART', '${w.maxHr}', 'BPM', c.red),
      if (w.elevGainM > 0) ('CLIMB', Fmt.elev(w.elevGainM), '${w.floors} FL', c.aqua),
      if (w.sets.isNotEmpty) ('SETS', '${w.sets.length}', '', c.voltText),
      if (w.sets.isNotEmpty)
        (
          'VOLUME',
          Fmt.int0(Fmt.weightValue(w.sets.fold<double>(0, (a, s) => a + s.kg * s.reps))),
          Fmt.weightUnit,
          c.text
        ),
    ];

    return Scaffold(
      appBar: AppBar(
        title: Text(w.type.label),
        actions: [
          IconButton(
            onPressed: () => shareWorkout(context, w),
            icon: FFIcon(FF.share, size: 22, color: c.text),
          ),
          if (w.id != null)
            IconButton(onPressed: () => _delete(context), icon: Icon(Icons.delete_outline_rounded, color: c.muted)),
        ],
      ),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
        children: [
          if (justFinished)
            Stack(
              alignment: Alignment.center,
              children: [
                SlashCard(
                  color: c.volt,
                  cut: 24,
                  padding: const EdgeInsets.symmetric(vertical: 20, horizontal: 18),
                  child: Row(
                    children: [
                      FFIcon(FF.trophy, size: 42, color: c.onVolt),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text('WORKOUT CRUSHED', style: FFText.punch(32, color: c.onVolt)),
                            Text('Saved. Recovery starts now.', style: FFText.body(14, color: c.onVolt)),
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
                Burst(colors: [c.blaze, c.volt, Colors.white], size: 320),
              ],
            ),
          const SizedBox(height: 12),
          Text(
            '${Fmt.fullDate(w.start)} · ${Fmt.time(w.start)}',
            style: FFText.label(13, color: c.muted, spacing: 1.5),
          ),
          if (w.source == 'hc')
            Text('Imported from Health Connect', style: FFText.body(12.5, color: c.muted)),
          const SizedBox(height: 8),
          Text(
            w.distanceM > 0 ? Fmt.dist(w.distanceM) : Fmt.clock(Duration(seconds: w.durationS)),
            style: FFText.punch(96, color: c.text),
          ),
          Text(w.distanceM > 0 ? '${Fmt.distUnit}  ·  ${w.type.title.toUpperCase()}' : w.type.title.toUpperCase(),
              style: FFText.label(15, color: c.voltText, spacing: 2)),
          if (w.route.length >= 2) ...[
            const SizedBox(height: 16),
            SizedBox(
              height: 260,
              child: ClipPath(
                clipper: const ShapeBorderClipper(
                  shape: BeveledRectangleBorder(
                    borderRadius: BorderRadius.only(topRight: Radius.circular(22), bottomLeft: Radius.circular(22)),
                  ),
                ),
                child: RouteMap(route: w.route),
              ),
            ),
          ],
          const SectionLabel('THE NUMBERS'),
          GridView.count(
            crossAxisCount: 2,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 1.9,
            children: [
              for (final (label, value, unit, color) in stats)
                SlashCard(
                  padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    mainAxisAlignment: MainAxisAlignment.spaceBetween,
                    children: [
                      Text(label, style: FFText.label(12, color: c.muted)),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Row(
                          crossAxisAlignment: CrossAxisAlignment.baseline,
                          textBaseline: TextBaseline.alphabetic,
                          children: [
                            Text(value, style: FFText.punch(36, color: color)),
                            if (unit.isNotEmpty) ...[
                              const SizedBox(width: 4),
                              Text(unit, style: FFText.label(12, color: c.muted)),
                            ],
                          ],
                        ),
                      ),
                    ],
                  ),
                ),
            ],
          ),
          if (w.splitsS.isNotEmpty) ...[
            SectionLabel('SPLITS PER ${Fmt.distUnit}'),
            _Splits(splits: w.splitsS),
          ],
          if (w.hr.length >= 3) ...[
            const SectionLabel('HEART RATE'),
            SlashCard(
              child: LineChart(
                points: [
                  for (final h in w.hr) (h.$1 / math.max(1, w.durationS), h.$2.toDouble()),
                ],
                color: c.red,
              ),
            ),
          ],
          if (w.sets.isNotEmpty) ...[
            const SectionLabel('SETS'),
            for (var i = 0; i < w.sets.length; i++)
              Padding(
                padding: const EdgeInsets.only(bottom: 6),
                child: SlashCard(
                  padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 12),
                  child: Row(
                    children: [
                      Text('${i + 1}', style: FFText.punch(24, color: c.voltText)),
                      const SizedBox(width: 12),
                      Expanded(
                        child: Text(w.sets[i].exercise, style: FFText.body(15, color: c.text, weight: FontWeight.w600)),
                      ),
                      Text('${w.sets[i].reps} × ${Fmt.weight(w.sets[i].kg)} ${Fmt.weightUnit}',
                          style: FFText.label(14, color: c.text)),
                    ],
                  ),
                ),
              ),
          ],
          const SizedBox(height: 20),
          PunchButton(label: 'SHARE IT', icon: FF.share, onTap: () => shareWorkout(context, w)),
        ],
      ),
    );
  }
}

class _Splits extends StatelessWidget {
  const _Splits({required this.splits});
  final List<int> splits;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final fastest = splits.reduce(math.min);
    final slowest = splits.reduce(math.max);
    return SlashCard(
      child: Column(
        children: [
          for (var i = 0; i < splits.length; i++)
            Padding(
              padding: const EdgeInsets.symmetric(vertical: 4),
              child: Row(
                children: [
                  SizedBox(width: 28, child: Text('${i + 1}', style: FFText.punch(20, color: c.muted))),
                  Expanded(
                    child: SlantBar(
                      progress: slowest == 0 ? 0 : 0.35 + 0.65 * (fastest / splits[i]),
                      color: splits[i] == fastest ? c.blaze : c.volt,
                      height: 14,
                    ),
                  ),
                  const SizedBox(width: 12),
                  SizedBox(
                    width: 62,
                    child: Text(
                      Fmt.clock(Duration(seconds: splits[i])),
                      textAlign: TextAlign.right,
                      style: FFText.punch(20, color: splits[i] == fastest ? c.blaze : c.text),
                    ),
                  ),
                ],
              ),
            ),
        ],
      ),
    );
  }
}
