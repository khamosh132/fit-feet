import 'dart:io';
import 'dart:ui' as ui;

import 'package:flutter/material.dart';
import 'package:flutter/rendering.dart';
import 'package:path_provider/path_provider.dart';
import 'package:share_plus/share_plus.dart';

import '../../core/format.dart';
import '../../core/settings.dart';
import '../../data/models.dart';
import '../../services/app_state.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';

const _black = Color(0xFF0B0B0F);
const _volt = Color(0xFFC6FF00);
const _blaze = Color(0xFFFF4D1A);
const _grey = Color(0xFF8C8C99);

Future<void> shareWorkout(BuildContext context, Workout w) {
  final ride = w.type == WorkoutType.ride;
  final big = w.distanceM > 0 ? Fmt.dist(w.distanceM) : Fmt.clock(Duration(seconds: w.durationS));
  final bigUnit = w.distanceM > 0 ? Fmt.distUnit : 'TIME';
  final stats = <(String, String)>[
    if (w.distanceM > 0) ('TIME', Fmt.clock(Duration(seconds: w.durationS))),
    if (w.distanceM > 0) ride ? ('SPEED', Fmt.speed(w.avgSpeed)) : ('PACE', Fmt.pace(w.avgSpeed)),
    ('KCAL', Fmt.int0(w.kcal)),
    if (w.avgHr != null) ('AVG BPM', '${w.avgHr}'),
    if (w.sets.isNotEmpty) ('SETS', '${w.sets.length}'),
  ];
  return _preview(
    context,
    _Card(
      kicker: w.type.label,
      icon: w.type.icon,
      big: big,
      bigUnit: bigUnit,
      stats: stats.take(3).toList(),
      route: w.route,
      date: '${Fmt.fullDate(w.start)} · ${Fmt.time(w.start)}',
    ),
    'Just crushed a ${w.type.title.toLowerCase()} with Fit Feet 💪',
  );
}

Future<void> shareToday(BuildContext context) {
  final t = AppState.I.today;
  final s = Settings.I;
  return _preview(
    context,
    _Card(
      kicker: t.steps >= s.stepGoal ? 'GOAL CRUSHED' : 'TODAY',
      icon: FF.steps,
      big: Fmt.int0(t.steps),
      bigUnit: 'STEPS',
      stats: [
        ('KCAL', Fmt.int0(t.kcal)),
        (Fmt.distUnit, Fmt.dist(t.distanceM, places: 1)),
        if (s.on(Feature.streaks)) ('STREAK', '${AppState.I.streak}🔥') else ('ACTIVE', '${t.activeMin}m'),
      ],
      route: const [],
      date: Fmt.fullDate(DateTime.now()),
      progress: t.steps / s.stepGoal,
    ),
    'My day on Fit Feet 👣',
  );
}

Future<void> _preview(BuildContext context, Widget card, String text) {
  final key = GlobalKey();
  return showDialog(
    context: context,
    barrierColor: Colors.black87,
    builder: (ctx) {
      var busy = false;
      return StatefulBuilder(
        builder: (ctx, setState) => Dialog(
          backgroundColor: Colors.transparent,
          insetPadding: const EdgeInsets.all(20),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FittedBox(child: RepaintBoundary(key: key, child: card)),
              const SizedBox(height: 18),
              PunchButton(
                label: busy ? 'WAIT…' : 'SHARE',
                icon: FF.share,
                onTap: busy
                    ? null
                    : () async {
                        setState(() => busy = true);
                        await _capture(key, text);
                        if (ctx.mounted) Navigator.of(ctx).pop();
                      },
              ),
            ],
          ),
        ),
      );
    },
  );
}

Future<void> _capture(GlobalKey key, String text) async {
  try {
    final boundary = key.currentContext?.findRenderObject() as RenderRepaintBoundary?;
    if (boundary == null) return;
    final image = await boundary.toImage(pixelRatio: 3.4);
    final bytes = await image.toByteData(format: ui.ImageByteFormat.png);
    if (bytes == null) return;
    final dir = await getTemporaryDirectory();
    final file = File('${dir.path}/fitfeet_${DateTime.now().millisecondsSinceEpoch}.png');
    await file.writeAsBytes(bytes.buffer.asUint8List());
    await SharePlus.instance.share(ShareParams(files: [XFile(file.path)], text: text));
  } catch (e) {
    debugPrint('Share failed: $e');
  }
}

/// The shareable card. Always dark, always loud.
class _Card extends StatelessWidget {
  const _Card({
    required this.kicker,
    required this.icon,
    required this.big,
    required this.bigUnit,
    required this.stats,
    required this.route,
    required this.date,
    this.progress,
  });

  final String kicker;
  final String icon;
  final String big;
  final String bigUnit;
  final List<(String, String)> stats;
  final List<(double, double)> route;
  final String date;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    return Container(
      width: 320,
      height: 420,
      color: _black,
      child: Stack(
        children: [
          // Diagonal energy band.
          Positioned(
            right: -60,
            top: -40,
            child: Transform.rotate(
              angle: 0.5,
              child: Container(width: 90, height: 560, color: _volt.withValues(alpha: 0.08)),
            ),
          ),
          if (route.length >= 2)
            Positioned(
              left: 0,
              right: 0,
              top: 130,
              height: 180,
              child: CustomPaint(painter: RoutePainter(route, _volt, grid: Colors.white.withValues(alpha: 0.04))),
            )
          else if (progress != null)
            Positioned(
              right: 18,
              top: 150,
              child: EnergyRing(
                progress: progress!,
                color: _volt,
                size: 130,
                stroke: 12,
                child: Text(
                  '${(progress! * 100).round()}%',
                  style: FFText.punch(30, color: Colors.white),
                ),
              ),
            ),
          Padding(
            padding: const EdgeInsets.fromLTRB(22, 22, 22, 18),
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    Transform(
                      transform: Matrix4.skewX(-0.2),
                      child: Container(
                        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                        color: _volt,
                        child: Row(
                          children: [
                            FFIcon(icon, size: 16, color: _black),
                            const SizedBox(width: 6),
                            Text(kicker, style: FFText.label(14, color: _black)),
                          ],
                        ),
                      ),
                    ),
                  ],
                ),
                const SizedBox(height: 10),
                Text(big, style: FFText.punch(84, color: Colors.white)),
                Text(bigUnit, style: FFText.label(16, color: _volt, spacing: 3)),
                const Spacer(),
                Row(
                  children: [
                    for (final (label, value) in stats)
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(value, style: FFText.punch(28, color: Colors.white)),
                            Text(label, style: FFText.label(11, color: _grey)),
                          ],
                        ),
                      ),
                  ],
                ),
                const SizedBox(height: 14),
                Container(height: 1, color: Colors.white12),
                const SizedBox(height: 10),
                Row(
                  children: [
                    const FFIcon(FF.foot, size: 18, color: _volt),
                    const SizedBox(width: 6),
                    Text('FIT FEET', style: FFText.punch(18, color: Colors.white)),
                    const Spacer(),
                    Flexible(
                      child: Text(date,
                          style: FFText.label(10, color: _grey, spacing: 1),
                          overflow: TextOverflow.ellipsis),
                    ),
                  ],
                ),
                const SizedBox(height: 2),
                Container(height: 3, width: 40, color: _blaze),
              ],
            ),
          ),
        ],
      ),
    );
  }
}
