import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/settings.dart';
import '../../data/models.dart';
import '../../services/app_state.dart';
import '../../services/heart_rate.dart';
import '../../services/tracker.dart';
import '../ff_icons.dart';
import '../route_map.dart';
import '../theme.dart';
import '../widgets.dart';
import 'workout_detail.dart';

class LiveWorkout extends StatefulWidget {
  const LiveWorkout({super.key});

  @override
  State<LiveWorkout> createState() => _LiveWorkoutState();
}

class _LiveWorkoutState extends State<LiveWorkout> {
  bool _map = false;

  Color _zoneColor(FFColors c, int z) => switch (z) {
        1 => c.muted,
        2 => c.aqua,
        3 => c.volt,
        4 => c.blaze,
        5 => c.red,
        _ => c.surface2,
      };

  Future<void> _finish() async {
    HapticFeedback.heavyImpact();
    final w = await Tracker.I.finish();
    if (!mounted) return;
    AppState.I.workoutSaved();
    if (w == null) {
      Navigator.of(context).pop();
      ScaffoldMessenger.of(context).showSnackBar(
        const SnackBar(content: Text('Too short to save. Next time, go longer!')),
      );
      return;
    }
    Navigator.of(context).pushReplacement(
      MaterialPageRoute(builder: (_) => WorkoutDetail(workout: w, justFinished: true)),
    );
  }

  Future<void> _discard() async {
    final ok = await showDialog<bool>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('DISCARD?', style: FFText.punch(28, color: ctx.ff.text)),
        content: const Text('This workout will not be saved.'),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx, false), child: const Text('KEEP GOING')),
          TextButton(onPressed: () => Navigator.pop(ctx, true), child: Text('DISCARD', style: TextStyle(color: ctx.ff.red))),
        ],
      ),
    );
    if (ok != true) return;
    await Tracker.I.discard();
    if (mounted) Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Tracker.I,
      builder: (context, _) {
        final c = context.ff;
        final t = Tracker.I;
        if (!t.running) {
          return Scaffold(body: Center(child: Text('No workout running', style: FFText.body(16, color: c.muted))));
        }
        final zone = t.zone;
        final zc = _zoneColor(c, zone);
        final gps = t.type.usesGps && Settings.I.on(Feature.gps);
        final paused = t.state == TrackState.paused;

        return Scaffold(
          backgroundColor: c.bg,
          body: AnimatedContainer(
            duration: const Duration(milliseconds: 800),
            decoration: BoxDecoration(
              gradient: LinearGradient(
                begin: Alignment.topCenter,
                end: Alignment.bottomCenter,
                colors: [
                  zone >= 3 ? zc.withValues(alpha: 0.10 + zone * 0.05) : c.bg,
                  c.bg,
                ],
              ),
            ),
            child: SafeArea(
              child: Column(
                children: [
                  // Header
                  Padding(
                    padding: const EdgeInsets.fromLTRB(8, 4, 16, 0),
                    child: Row(
                      children: [
                        IconButton(
                          icon: Icon(Icons.keyboard_arrow_down_rounded, color: c.text, size: 30),
                          onPressed: () => Navigator.of(context).pop(),
                        ),
                        FFIcon(t.type.icon, size: 22, color: c.voltText),
                        const SizedBox(width: 8),
                        Text(paused ? 'PAUSED' : t.type.label, style: FFText.label(17, color: paused ? c.blaze : c.text)),
                        const Spacer(),
                        if (gps) _GpsDot(accuracy: t.lastAccuracy),
                        if (gps) ...[
                          const SizedBox(width: 8),
                          SlantChip(
                            label: _map ? 'STATS' : 'MAP',
                            selected: false,
                            onTap: () => setState(() => _map = !_map),
                          ),
                        ],
                      ],
                    ),
                  ),
                  // Big clock
                  Padding(
                    padding: const EdgeInsets.symmetric(vertical: 6),
                    child: FittedBox(
                      child: Text(
                        Fmt.clock(t.elapsed),
                        style: FFText.punch(104, color: paused ? c.muted : c.text),
                      ),
                    ),
                  ),
                  Expanded(
                    child: _map && gps
                        ? Padding(
                            padding: const EdgeInsets.symmetric(horizontal: 12),
                            child: ClipPath(
                              clipper: const ShapeBorderClipper(
                                shape: BeveledRectangleBorder(
                                  borderRadius: BorderRadius.only(
                                    topRight: Radius.circular(20),
                                    bottomLeft: Radius.circular(20),
                                  ),
                                ),
                              ),
                              child: RouteMap(route: t.route, follow: true),
                            ),
                          )
                        : t.type == WorkoutType.gym
                            ? _GymPanel(tracker: t)
                            : _Stats(tracker: t, gps: gps, zoneColor: zc),
                  ),
                  if (Settings.I.on(Feature.heartStrap)) _HrBar(zone: zone, color: zc, bpm: t.hrNow),
                  // Controls
                  Padding(
                    padding: const EdgeInsets.fromLTRB(16, 10, 16, 14),
                    child: paused
                        ? Row(
                            children: [
                              Expanded(
                                child: PunchButton(
                                  label: 'RESUME',
                                  icon: FF.play,
                                  onTap: () {
                                    HapticFeedback.mediumImpact();
                                    t.resume();
                                  },
                                ),
                              ),
                              const SizedBox(width: 12),
                              Expanded(child: _HoldToFinish(onDone: _finish)),
                            ],
                          )
                        : PunchButton(
                            label: 'PAUSE',
                            icon: FF.pause,
                            color: c.text,
                            textColor: c.bg,
                            onTap: () {
                              HapticFeedback.mediumImpact();
                              t.pause();
                            },
                          ),
                  ),
                  if (paused)
                    TextButton(
                      onPressed: _discard,
                      child: Text('DISCARD WORKOUT', style: FFText.label(13, color: c.muted)),
                    ),
                ],
              ),
            ),
          ),
        );
      },
    );
  }
}

class _Stats extends StatelessWidget {
  const _Stats({required this.tracker, required this.gps, required this.zoneColor});
  final Tracker tracker;
  final bool gps;
  final Color zoneColor;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final t = tracker;
    final cells = <(String, String, String, Color)>[
      if (gps) (Fmt.dist(t.distanceM), Fmt.distUnit, 'DISTANCE', c.voltText),
      if (gps)
        t.type == WorkoutType.ride
            ? (Fmt.speed(t.currentSpeed), Fmt.speedUnit, 'SPEED', c.text)
            : (Fmt.pace(t.currentSpeed), Fmt.paceUnit, 'PACE', c.text),
      if (gps)
        t.type == WorkoutType.ride
            ? (Fmt.speed(t.avgSpeed), Fmt.speedUnit, 'AVG SPEED', c.text)
            : (Fmt.pace(t.avgSpeed), Fmt.paceUnit, 'AVG PACE', c.text),
      (Fmt.int0(t.kcal), 'KCAL', 'BURNED', c.blaze),
      if (Settings.I.on(Feature.heartStrap)) (t.hrNow?.toString() ?? '--', 'BPM', 'HEART RATE', c.red),
      if (gps && Settings.I.on(Feature.floors)) ('${t.floors}', 'FLOORS', 'CLIMB ${Fmt.elev(t.elevGainM)}', c.aqua),
    ];
    return LayoutBuilder(
      builder: (context, box) {
        final rows = (cells.length / 2).ceil();
        final h = ((box.maxHeight - 10 * (rows - 1)) / rows).clamp(70.0, 150.0);
        return SingleChildScrollView(
          padding: const EdgeInsets.symmetric(horizontal: 12),
          child: Column(
            children: [
              for (var i = 0; i < cells.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: SizedBox(
                    height: h,
                    child: Row(
                      children: [
                        Expanded(child: _Cell(cell: cells[i], big: i == 0)),
                        const SizedBox(width: 10),
                        Expanded(child: i + 1 < cells.length ? _Cell(cell: cells[i + 1]) : const SizedBox()),
                      ],
                    ),
                  ),
                ),
            ],
          ),
        );
      },
    );
  }
}

class _Cell extends StatelessWidget {
  const _Cell({required this.cell, this.big = false});
  final (String, String, String, Color) cell;
  final bool big;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final (value, unit, label, color) = cell;
    return SlashCard(
      color: c.surface.withValues(alpha: 0.85),
      padding: const EdgeInsets.fromLTRB(14, 10, 14, 10),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(label, style: FFText.label(12, color: c.muted)),
          Expanded(
            child: FittedBox(
              fit: BoxFit.scaleDown,
              alignment: Alignment.bottomLeft,
              child: Row(
                crossAxisAlignment: CrossAxisAlignment.baseline,
                textBaseline: TextBaseline.alphabetic,
                children: [
                  Text(value, style: FFText.punch(64, color: color)),
                  const SizedBox(width: 4),
                  Text(unit, style: FFText.label(14, color: c.muted)),
                ],
              ),
            ),
          ),
        ],
      ),
    );
  }
}

class _HrBar extends StatelessWidget {
  const _HrBar({required this.zone, required this.color, required this.bpm});
  final int zone;
  final Color color;
  final int? bpm;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Padding(
      padding: const EdgeInsets.fromLTRB(16, 6, 16, 0),
      child: Row(
        children: [
          BeatingHeart(bpm: bpm, size: 24),
          const SizedBox(width: 10),
          for (var z = 1; z <= 5; z++)
            Expanded(
              child: Padding(
                padding: const EdgeInsets.symmetric(horizontal: 2),
                child: Transform(
                  transform: Matrix4.skewX(-0.4),
                  child: AnimatedContainer(
                    duration: const Duration(milliseconds: 300),
                    height: z == zone ? 14 : 8,
                    color: z <= zone ? color : c.surface2,
                  ),
                ),
              ),
            ),
          const SizedBox(width: 10),
          SizedBox(
            width: 96,
            child: Text(
              bpm == null ? 'NO STRAP' : (zone == 0 ? 'RESTING' : 'Z$zone ${HrZone.zones[zone - 1].name}'),
              style: FFText.label(11.5, color: bpm == null ? c.muted : color),
              textAlign: TextAlign.right,
              overflow: TextOverflow.ellipsis,
            ),
          ),
        ],
      ),
    );
  }
}

class _GpsDot extends StatelessWidget {
  const _GpsDot({required this.accuracy});
  final double? accuracy;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final a = accuracy;
    final (color, txt) = a == null
        ? (c.muted, 'GPS…')
        : a <= 10
            ? (c.volt, 'GPS')
            : a <= 25
                ? (c.blaze, 'GPS')
                : (c.red, 'WEAK');
    return Row(
      children: [
        Container(width: 8, height: 8, decoration: BoxDecoration(color: color, shape: BoxShape.circle)),
        const SizedBox(width: 5),
        Text(txt, style: FFText.label(12, color: color)),
      ],
    );
  }
}

/// Finishing needs a long press, so it can't happen by accident in a pocket.
class _HoldToFinish extends StatefulWidget {
  const _HoldToFinish({required this.onDone});
  final VoidCallback onDone;

  @override
  State<_HoldToFinish> createState() => _HoldToFinishState();
}

class _HoldToFinishState extends State<_HoldToFinish> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(milliseconds: 900))
    ..addStatusListener((s) {
      if (s == AnimationStatus.completed) widget.onDone();
    });

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return GestureDetector(
      onTapDown: (_) {
        HapticFeedback.selectionClick();
        _c.forward();
      },
      onTapUp: (_) => _c.status == AnimationStatus.completed ? null : _c.reverse(),
      onTapCancel: () => _c.status == AnimationStatus.completed ? null : _c.reverse(),
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.skewX(-0.18),
        child: ClipRRect(
          borderRadius: BorderRadius.circular(6),
          child: SizedBox(
            height: 58,
            child: Stack(
              fit: StackFit.expand,
              children: [
                Container(color: c.red.withValues(alpha: 0.25)),
                AnimatedBuilder(
                  animation: _c,
                  builder: (context, _) => FractionallySizedBox(
                    alignment: Alignment.centerLeft,
                    widthFactor: _c.value,
                    child: Container(color: c.red),
                  ),
                ),
                Transform(
                  alignment: Alignment.center,
                  transform: Matrix4.skewX(0.18),
                  child: Center(
                    child: Column(
                      mainAxisSize: MainAxisSize.min,
                      children: [
                        Text('FINISH', style: FFText.punch(24, color: Colors.white)),
                        Text('HOLD', style: FFText.label(10, color: Colors.white70)),
                      ],
                    ),
                  ),
                ),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

class _GymPanel extends StatefulWidget {
  const _GymPanel({required this.tracker});
  final Tracker tracker;

  @override
  State<_GymPanel> createState() => _GymPanelState();
}

class _GymPanelState extends State<_GymPanel> {
  final _ex = TextEditingController(text: Settings.I.prefs.getString('lastExercise') ?? '');
  int _reps = 10;
  double _kg = 20;

  static const _common = ['Bench press', 'Squat', 'Deadlift', 'Shoulder press', 'Pull-ups', 'Rows', 'Curls', 'Lunges'];

  @override
  void dispose() {
    _ex.dispose();
    super.dispose();
  }

  void _add() {
    final name = _ex.text.trim().isEmpty ? 'Exercise' : _ex.text.trim();
    Settings.I.prefs.setString('lastExercise', name);
    widget.tracker.addSet(GymSet(name, _reps, Fmt.weightToKg(_kg)));
    HapticFeedback.mediumImpact();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final sets = widget.tracker.sets;
    return ListView(
      padding: const EdgeInsets.symmetric(horizontal: 12),
      children: [
        SlashCard(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              TextField(
                controller: _ex,
                textCapitalization: TextCapitalization.sentences,
                decoration: const InputDecoration(labelText: 'Exercise'),
              ),
              const SizedBox(height: 8),
              Wrap(
                spacing: 6,
                runSpacing: 6,
                children: [
                  for (final e in _common)
                    SlantChip(label: e.toUpperCase(), selected: _ex.text == e, onTap: () => setState(() => _ex.text = e)),
                ],
              ),
              const SizedBox(height: 12),
              Row(
                children: [
                  Expanded(child: _Stepper(label: 'REPS', value: '$_reps', onMinus: () => setState(() => _reps = (_reps - 1).clamp(1, 200).toInt()), onPlus: () => setState(() => _reps++))),
                  const SizedBox(width: 10),
                  Expanded(
                    child: _Stepper(
                      label: Fmt.weightUnit,
                      value: Fmt.dec(_kg, _kg % 1 == 0 ? 0 : 1),
                      onMinus: () => setState(() => _kg = (_kg - 2.5).clamp(0.0, 1000.0)),
                      onPlus: () => setState(() => _kg += 2.5),
                    ),
                  ),
                ],
              ),
              const SizedBox(height: 12),
              PunchButton(label: 'ADD SET', icon: FF.plus, height: 50, fontSize: 20, onTap: _add),
            ],
          ),
        ),
        const SizedBox(height: 10),
        for (var i = sets.length - 1; i >= 0; i--)
          Padding(
            padding: const EdgeInsets.only(bottom: 6),
            child: SlashCard(
              padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 10),
              child: Row(
                children: [
                  Text('${i + 1}', style: FFText.punch(26, color: c.voltText)),
                  const SizedBox(width: 12),
                  Expanded(child: Text(sets[i].exercise, style: FFText.body(15, color: c.text, weight: FontWeight.w600))),
                  Text('${sets[i].reps} × ${Fmt.weight(sets[i].kg)} ${Fmt.weightUnit}', style: FFText.label(14, color: c.text)),
                  IconButton(
                    onPressed: () => widget.tracker.removeSet(i),
                    icon: Icon(Icons.close_rounded, color: c.muted, size: 18),
                  ),
                ],
              ),
            ),
          ),
      ],
    );
  }
}

class _Stepper extends StatelessWidget {
  const _Stepper({required this.label, required this.value, required this.onMinus, required this.onPlus});
  final String label;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Container(
      padding: const EdgeInsets.symmetric(vertical: 6),
      decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(8)),
      child: Row(
        children: [
          IconButton(onPressed: onMinus, icon: Icon(Icons.remove_rounded, color: c.text)),
          Expanded(
            child: Column(
              children: [
                Text(value, style: FFText.punch(30, color: c.text)),
                Text(label, style: FFText.label(10, color: c.muted)),
              ],
            ),
          ),
          IconButton(onPressed: onPlus, icon: Icon(Icons.add_rounded, color: c.text)),
        ],
      ),
    );
  }
}
