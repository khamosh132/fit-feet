import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/settings.dart';
import '../../data/db.dart';
import '../../data/models.dart';
import '../../services/app_state.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';
import 'workout_detail.dart';

enum _Range { week, month, quarter }

enum _Metric {
  steps('STEPS', FF.steps),
  kcal('KCAL', FF.flame),
  distance('DISTANCE', FF.route),
  active('ACTIVE', FF.bolt),
  floors('FLOORS', FF.stairs);

  const _Metric(this.label, this.icon);
  final String label;
  final String icon;
}

class HistoryScreen extends StatefulWidget {
  const HistoryScreen({super.key});

  @override
  State<HistoryScreen> createState() => _HistoryScreenState();
}

class _HistoryScreenState extends State<HistoryScreen> {
  _Range _range = _Range.week;
  _Metric _metric = _Metric.steps;
  Map<String, DaySummary> _days = {};
  List<Workout> _workouts = [];
  WorkoutType? _filter;

  @override
  void initState() {
    super.initState();
    _load();
    AppState.I.addListener(_onState);
  }

  @override
  void dispose() {
    AppState.I.removeListener(_onState);
    super.dispose();
  }

  bool _wasSyncing = false;
  void _onState() {
    // Reload once a sync finishes.
    if (_wasSyncing && !AppState.I.syncing) _load();
    _wasSyncing = AppState.I.syncing;
  }

  Future<void> _load() async {
    final today = startOfDay(DateTime.now());
    final from = today.subtract(const Duration(days: 7 * 12));
    final days = await DB.I.days(from, today);
    final workouts = await DB.I.workouts(from: today.subtract(const Duration(days: 90)));
    if (!mounted) return;
    setState(() {
      _days = days;
      _workouts = workouts;
    });
  }

  double _value(DaySummary? d) {
    if (d == null) return 0;
    return switch (_metric) {
      _Metric.steps => d.steps.toDouble(),
      _Metric.kcal => d.kcal,
      _Metric.distance => Fmt.distValue(d.distanceM),
      _Metric.active => d.activeMin.toDouble(),
      _Metric.floors => d.floors.toDouble(),
    };
  }

  double? get _goal {
    final s = Settings.I;
    if (_range == _Range.quarter) return null;
    return switch (_metric) {
      _Metric.steps => s.stepGoal.toDouble(),
      _Metric.kcal => s.kcalGoal.toDouble(),
      _Metric.active => s.activeGoal.toDouble(),
      _Metric.floors => s.floorsGoal.toDouble(),
      _Metric.distance => null,
    };
  }

  (List<double>, List<String>) _series() {
    final today = startOfDay(DateTime.now());
    final values = <double>[];
    final labels = <String>[];
    if (_range == _Range.quarter) {
      final monday = today.subtract(Duration(days: today.weekday - 1));
      for (var w = 11; w >= 0; w--) {
        final start = monday.subtract(Duration(days: 7 * w));
        var sum = 0.0;
        for (var d = 0; d < 7; d++) {
          sum += _value(_days[dayKey(start.add(Duration(days: d)))]);
        }
        values.add(sum);
        labels.add('${start.day}/${start.month}');
      }
    } else {
      final n = _range == _Range.week ? 7 : 30;
      for (var i = n - 1; i >= 0; i--) {
        final d = today.subtract(Duration(days: i));
        values.add(_value(_days[dayKey(d)]));
        labels.add(_range == _Range.week ? Fmt.weekday(d).substring(0, 2) : '${d.day}');
      }
    }
    return (values, labels);
  }

  String _fmt(double v) => _metric == _Metric.distance ? Fmt.dec(v, 1) : Fmt.int0(v);

  String get _unit => switch (_metric) {
        _Metric.steps => 'STEPS',
        _Metric.kcal => 'KCAL',
        _Metric.distance => Fmt.distUnit,
        _Metric.active => 'MIN',
        _Metric.floors => 'FLOORS',
      };

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final s = Settings.I;
    final metrics = _Metric.values.where((m) => m != _Metric.floors || s.on(Feature.floors)).toList();
    final (values, labels) = _series();
    final total = values.fold<double>(0, (a, b) => a + b);
    final nonZero = values.where((v) => v > 0).length;
    final avg = nonZero == 0 ? 0.0 : total / nonZero;
    final best = values.isEmpty ? 0.0 : values.reduce((a, b) => a > b ? a : b);
    final goalHits = _goal == null ? null : values.where((v) => v >= _goal!).length;
    final shown = _filter == null ? _workouts : _workouts.where((w) => w.type == _filter).toList();
    final metricColor = switch (_metric) {
      _Metric.steps => c.volt,
      _Metric.kcal => c.blaze,
      _Metric.distance => c.aqua,
      _Metric.active => c.volt,
      _Metric.floors => c.aqua,
    };

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: c.onVolt,
        backgroundColor: c.volt,
        onRefresh: () async {
          await AppState.I.refresh(full: true);
          await _load();
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            Text('HISTORY', style: FFText.punch(42, color: c.text)),
            Text('Every step counts. Here\'s the proof.', style: FFText.body(14, color: c.muted)),
            const SizedBox(height: 14),
            Row(
              children: [
                for (final (r, l) in [(_Range.week, '7 DAYS'), (_Range.month, '30 DAYS'), (_Range.quarter, '12 WEEKS')])
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SlantChip(label: l, selected: _range == r, onTap: () => setState(() => _range = r)),
                  ),
              ],
            ),
            const SizedBox(height: 10),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  for (final m in metrics)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SlantChip(
                        label: m.label,
                        icon: m.icon,
                        selected: _metric == m,
                        onTap: () => setState(() => _metric = m),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 14),
            SlashCard(
              cut: 24,
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Row(
                    crossAxisAlignment: CrossAxisAlignment.baseline,
                    textBaseline: TextBaseline.alphabetic,
                    children: [
                      Text(_fmt(total), style: FFText.punch(46, color: c.text)),
                      const SizedBox(width: 6),
                      Text('$_unit TOTAL', style: FFText.label(13, color: c.muted)),
                    ],
                  ),
                  const SizedBox(height: 14),
                  BarChart(values: values, labels: labels, color: metricColor, goal: _goal),
                  const SizedBox(height: 14),
                  Row(
                    children: [
                      _Mini(label: 'AVERAGE', value: _fmt(avg)),
                      _Mini(label: 'BEST', value: _fmt(best)),
                      if (goalHits != null) _Mini(label: 'GOAL HIT', value: '$goalHits×'),
                    ],
                  ),
                ],
              ),
            ),
            SectionLabel(
              'WORKOUTS',
              trailing: Text('${shown.length} IN 90 DAYS', style: FFText.label(11, color: c.muted)),
            ),
            SingleChildScrollView(
              scrollDirection: Axis.horizontal,
              child: Row(
                children: [
                  Padding(
                    padding: const EdgeInsets.only(right: 8),
                    child: SlantChip(label: 'ALL', selected: _filter == null, onTap: () => setState(() => _filter = null)),
                  ),
                  for (final t in WorkoutType.values)
                    Padding(
                      padding: const EdgeInsets.only(right: 8),
                      child: SlantChip(
                        label: t.label,
                        icon: t.icon,
                        selected: _filter == t,
                        onTap: () => setState(() => _filter = t),
                      ),
                    ),
                ],
              ),
            ),
            const SizedBox(height: 10),
            if (shown.isEmpty)
              SlashCard(
                child: Column(
                  children: [
                    FFIcon(FF.run, size: 40, color: c.muted),
                    const SizedBox(height: 8),
                    Text('NO WORKOUTS YET', style: FFText.label(15, color: c.text)),
                    Text('Hit GO and change that.', style: FFText.body(13, color: c.muted)),
                  ],
                ),
              )
            else
              for (final w in shown)
                Padding(padding: const EdgeInsets.only(bottom: 8), child: WorkoutCard(workout: w)),
          ],
        ),
      ),
    );
  }
}

class _Mini extends StatelessWidget {
  const _Mini({required this.label, required this.value});
  final String label;
  final String value;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: FFText.punch(24, color: c.text)),
          Text(label, style: FFText.label(10.5, color: c.muted)),
        ],
      ),
    );
  }
}
