import 'package:flutter/material.dart';
import 'package:health/health.dart';

import '../../core/format.dart';
import '../../core/settings.dart';
import '../../services/app_state.dart';
import '../../services/health_service.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';

/// Everything your devices measure, in one place.
class VitalsScreen extends StatefulWidget {
  const VitalsScreen({super.key});

  @override
  State<VitalsScreen> createState() => _VitalsScreenState();
}

class _VitalsScreenState extends State<VitalsScreen> {
  List<Reading> _hr = [];

  @override
  void initState() {
    super.initState();
    _loadHr();
  }

  Future<void> _loadHr() async {
    if (!Settings.I.vital(VitalKind.heartRate)) return;
    final now = DateTime.now();
    final r = await HealthService.I.series(HealthDataType.HEART_RATE, startOfDay(now), now);
    if (mounted) setState(() => _hr = r);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final s = Settings.I;
    final t = AppState.I.today;
    String ago(Reading? r) => r == null ? 'No data yet' : Fmt.ago(r.time);

    final tiles = <Widget>[
      if (s.vital(VitalKind.restingHr))
        StatTile(
          icon: FF.heart,
          color: c.red,
          label: 'RESTING HR',
          value: t.restingHr?.value.round().toString() ?? '--',
          unit: 'BPM',
          footer: _Foot(ago(t.restingHr)),
        ),
      if (s.vital(VitalKind.hrv))
        StatTile(
          icon: FF.pulse,
          color: c.violet,
          label: 'HRV',
          value: t.hrv?.value.round().toString() ?? '--',
          unit: 'MS',
          footer: _Foot(ago(t.hrv)),
        ),
      if (s.vital(VitalKind.spo2))
        StatTile(
          icon: FF.o2,
          color: c.aqua,
          label: 'BLOOD OXYGEN',
          value: t.spo2 == null ? '--' : Fmt.dec(t.spo2!.value <= 1 ? t.spo2!.value * 100 : t.spo2!.value, 0),
          unit: '%',
          footer: _Foot(ago(t.spo2)),
        ),
      if (s.vital(VitalKind.respiratory))
        StatTile(
          icon: FF.lungs,
          color: c.aqua,
          label: 'BREATHING',
          value: t.respiratory == null ? '--' : Fmt.dec(t.respiratory!.value, 1),
          unit: '/MIN',
          footer: _Foot(ago(t.respiratory)),
        ),
      if (s.vital(VitalKind.skinTemp))
        StatTile(
          icon: FF.thermo,
          color: c.blaze,
          label: 'SKIN TEMP',
          value: t.skinTemp == null
              ? '--'
              : '${t.skinTemp!.value >= 0 ? '+' : ''}${Fmt.dec(t.skinTemp!.value, 1)}',
          unit: '°C',
          footer: _Foot(t.skinTemp == null ? 'No data yet' : 'vs your normal · ${ago(t.skinTemp)}'),
        ),
      if (s.vital(VitalKind.bloodPressure))
        StatTile(
          icon: FF.gauge,
          color: c.red,
          label: 'BLOOD PRESSURE',
          value: t.bloodPressure == null
              ? '--'
              : '${t.bloodPressure!.value.round()}/${t.bloodPressure!.value2?.round() ?? '--'}',
          unit: 'MMHG',
          footer: _Foot(ago(t.bloodPressure)),
        ),
      if (s.vital(VitalKind.glucose))
        StatTile(
          icon: FF.blood,
          color: c.red,
          label: 'BLOOD SUGAR',
          value: t.glucose?.value.round().toString() ?? '--',
          unit: 'MG/DL',
          footer: _Foot(ago(t.glucose)),
        ),
      if (s.vital(VitalKind.bodyFat) && s.on(Feature.weight))
        StatTile(
          icon: FF.scale,
          color: c.voltText,
          label: 'BODY FAT',
          value: t.bodyFat == null ? '--' : Fmt.dec(t.bodyFat!, 1),
          unit: '%',
        ),
    ];

    final sleep = t.sleep;
    final stageTotal = sleep == null ? 0 : sleep.stages.values.fold<int>(0, (a, b) => a + b);

    return Scaffold(
      appBar: AppBar(title: const Text('HEALTH DATA')),
      body: RefreshIndicator(
        color: c.onVolt,
        backgroundColor: c.volt,
        onRefresh: () async {
          await AppState.I.refresh();
          await _loadHr();
          if (mounted) setState(() {});
        },
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
          children: [
            if (!HealthService.I.ready)
              SlashCard(
                color: c.blaze.withValues(alpha: 0.15),
                child: Text(
                  'Connect Health Connect in Settings to see data from your watch or band.',
                  style: FFText.body(14, color: c.text),
                ),
              ),
            if (s.vital(VitalKind.heartRate)) ...[
              const SectionLabel('HEART RATE TODAY'),
              SlashCard(
                child: _hr.length < 3
                    ? Text('Not enough readings yet today.', style: FFText.body(14, color: c.muted))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          if (t.heart != null)
                            Row(
                              children: [
                                _Big('${t.heart!.$1}', 'LOW', c.aqua),
                                _Big('${t.heart!.$2}', 'AVERAGE', c.text),
                                _Big('${t.heart!.$3}', 'HIGH', c.red),
                              ],
                            ),
                          const SizedBox(height: 12),
                          LineChart(
                            color: c.red,
                            points: () {
                              final start = startOfDay(DateTime.now());
                              return [
                                for (final r in _hr)
                                  (r.time.difference(start).inMinutes / (24 * 60), r.value),
                              ];
                            }(),
                          ),
                        ],
                      ),
              ),
            ],
            if (s.on(Feature.sleep) && s.vital(VitalKind.sleepStages)) ...[
              const SectionLabel('LAST NIGHT'),
              SlashCard(
                accent: c.violet,
                child: sleep == null
                    ? Text('No sleep data from your devices yet.', style: FFText.body(14, color: c.muted))
                    : Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text(Fmt.hm(sleep.minutes), style: FFText.punch(46, color: c.text)),
                          Text('${Fmt.time(sleep.start)} → ${Fmt.time(sleep.end)}',
                              style: FFText.body(13, color: c.muted)),
                          if (stageTotal > 0) ...[
                            const SizedBox(height: 14),
                            ClipRRect(
                              borderRadius: BorderRadius.circular(4),
                              child: SizedBox(
                                height: 18,
                                child: Row(
                                  children: [
                                    for (final (k, col) in [
                                      ('deep', c.violet),
                                      ('light', c.aqua),
                                      ('rem', c.volt),
                                      ('awake', c.blaze),
                                    ])
                                      if ((sleep.stages[k] ?? 0) > 0)
                                        Expanded(flex: sleep.stages[k]!, child: Container(color: col)),
                                  ],
                                ),
                              ),
                            ),
                            const SizedBox(height: 10),
                            Wrap(
                              spacing: 16,
                              runSpacing: 6,
                              children: [
                                for (final (k, label, col) in [
                                  ('deep', 'DEEP', c.violet),
                                  ('light', 'LIGHT', c.aqua),
                                  ('rem', 'REM', c.volt),
                                  ('awake', 'AWAKE', c.blaze),
                                ])
                                  Row(
                                    mainAxisSize: MainAxisSize.min,
                                    children: [
                                      Container(width: 10, height: 10, color: col),
                                      const SizedBox(width: 6),
                                      Text('$label ${Fmt.hm(sleep.stages[k] ?? 0)}',
                                          style: FFText.label(12, color: c.text)),
                                    ],
                                  ),
                              ],
                            ),
                          ],
                        ],
                      ),
              ),
            ],
            if (tiles.isNotEmpty) ...[
              const SectionLabel('VITALS'),
              for (var i = 0; i < tiles.length; i += 2)
                Padding(
                  padding: const EdgeInsets.only(bottom: 10),
                  child: IntrinsicHeight(
                    child: Row(
                      crossAxisAlignment: CrossAxisAlignment.stretch,
                      children: [
                        Expanded(child: tiles[i]),
                        const SizedBox(width: 10),
                        Expanded(child: i + 1 < tiles.length ? tiles[i + 1] : const SizedBox()),
                      ],
                    ),
                  ),
                ),
            ],
            const SizedBox(height: 8),
            Text(
              'Fit Feet shows what your devices record. It is not a medical device and does not diagnose anything.',
              style: FFText.body(12, color: c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

class _Foot extends StatelessWidget {
  const _Foot(this.text);
  final String text;

  @override
  Widget build(BuildContext context) => Text(text, style: FFText.body(12, color: context.ff.muted));
}

class _Big extends StatelessWidget {
  const _Big(this.value, this.label, this.color);
  final String value;
  final String label;
  final Color color;

  @override
  Widget build(BuildContext context) {
    return Expanded(
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          Text(value, style: FFText.punch(34, color: color)),
          Text(label, style: FFText.label(11, color: context.ff.muted)),
        ],
      ),
    );
  }
}
