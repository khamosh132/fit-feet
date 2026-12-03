import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/settings.dart';
import '../../data/db.dart';
import '../../data/models.dart';
import '../../services/app_state.dart';
import '../../services/tracker.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';
import 'live_workout.dart';

class LogScreen extends StatefulWidget {
  const LogScreen({super.key});

  @override
  State<LogScreen> createState() => _LogScreenState();
}

class _LogScreenState extends State<LogScreen> {
  List<LogEntry> _recent = [];
  List<LogEntry> _weights = [];
  final _weight = TextEditingController();
  final _fat = TextEditingController();
  TimeOfDay _bed = const TimeOfDay(hour: 23, minute: 0);
  TimeOfDay _wake = const TimeOfDay(hour: 7, minute: 0);

  @override
  void initState() {
    super.initState();
    _load();
    AppState.I.addListener(_load);
  }

  @override
  void dispose() {
    AppState.I.removeListener(_load);
    _weight.dispose();
    _fat.dispose();
    super.dispose();
  }

  Future<void> _load() async {
    final recent = await DB.I.logs(limit: 25);
    final weights = await DB.I.logs(kind: LogKind.weight, limit: 30);
    if (!mounted) return;
    setState(() {
      _recent = recent;
      _weights = weights.reversed.toList();
    });
  }

  void _toast(String msg) {
    ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(msg), duration: const Duration(seconds: 2)));
  }

  Future<void> _water(int ml) async {
    HapticFeedback.mediumImpact();
    await AppState.I.addWater(ml);
    _toast('+$ml ml. Stay sharp. 💧');
  }

  Future<void> _customWater() async {
    final ctrl = TextEditingController();
    final ml = await showDialog<int>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('HOW MUCH?', style: FFText.punch(26, color: ctx.ff.text)),
        content: TextField(
          controller: ctrl,
          autofocus: true,
          keyboardType: TextInputType.number,
          decoration: const InputDecoration(suffixText: 'ml'),
        ),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
          TextButton(onPressed: () => Navigator.pop(ctx, int.tryParse(ctrl.text)), child: const Text('ADD')),
        ],
      ),
    );
    ctrl.dispose();
    if (ml != null && ml > 0 && ml < 5000) await _water(ml);
  }

  Future<void> _saveWeight() async {
    final v = double.tryParse(_weight.text.replaceAll(',', '.'));
    if (v == null || v <= 0) {
      _toast('Enter your weight first.');
      return;
    }
    final kg = Fmt.weightToKg(v);
    if (kg < 25 || kg > 300) {
      _toast('That weight looks off. Check the number.');
      return;
    }
    final fat = double.tryParse(_fat.text.replaceAll(',', '.'));
    await AppState.I.addWeight(kg, bodyFat: fat != null && fat > 2 && fat < 70 ? fat : null);
    HapticFeedback.mediumImpact();
    _weight.clear();
    _fat.clear();
    if (mounted) FocusScope.of(context).unfocus();
    _toast('Weight logged. Keep showing up.');
  }

  Future<void> _saveSleep() async {
    final now = DateTime.now();
    var wake = DateTime(now.year, now.month, now.day, _wake.hour, _wake.minute);
    if (wake.isAfter(now)) wake = wake.subtract(const Duration(days: 1));
    var bed = DateTime(wake.year, wake.month, wake.day, _bed.hour, _bed.minute);
    if (!bed.isBefore(wake)) bed = bed.subtract(const Duration(days: 1));
    await AppState.I.addSleep(bed, wake);
    HapticFeedback.mediumImpact();
    _toast('Sleep logged: ${Fmt.hm(wake.difference(bed).inMinutes)}');
  }

  Future<void> _startGym() async {
    if (Tracker.I.running) {
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LiveWorkout()));
      return;
    }
    final err = await Tracker.I.start(WorkoutType.gym);
    if (!mounted) return;
    if (err != null) {
      _toast(err);
      return;
    }
    Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LiveWorkout()));
  }

  Future<void> _pickTime(bool bed) async {
    final t = await showTimePicker(context: context, initialTime: bed ? _bed : _wake);
    if (t == null) return;
    setState(() {
      if (bed) {
        _bed = t;
      } else {
        _wake = t;
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final s = Settings.I;
    final t = AppState.I.today;
    return SafeArea(
      bottom: false,
      child: GestureDetector(
        onTap: () => FocusScope.of(context).unfocus(),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
          children: [
            Text('LOG IT', style: FFText.punch(42, color: c.text)),
            Text('What gets logged gets crushed.', style: FFText.body(14, color: c.muted)),
            if (s.on(Feature.water)) ...[
              const SectionLabel('WATER'),
              SlashCard(
                accent: c.aqua,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      crossAxisAlignment: CrossAxisAlignment.baseline,
                      textBaseline: TextBaseline.alphabetic,
                      children: [
                        Text(Fmt.water(t.waterMl), style: FFText.punch(44, color: c.text)),
                        const SizedBox(width: 8),
                        Text('/ ${Fmt.water(s.waterGoalMl)}', style: FFText.label(14, color: c.muted)),
                      ],
                    ),
                    const SizedBox(height: 8),
                    SlantBar(progress: t.waterMl / s.waterGoalMl, color: c.aqua, height: 10),
                    const SizedBox(height: 14),
                    Row(
                      children: [
                        Expanded(child: _QuickBtn(label: '+${s.glassMl}', sub: 'GLASS', color: c.aqua, onTap: () => _water(s.glassMl))),
                        const SizedBox(width: 8),
                        Expanded(child: _QuickBtn(label: '+500', sub: 'BOTTLE', color: c.aqua, onTap: () => _water(500))),
                        const SizedBox(width: 8),
                        Expanded(child: _QuickBtn(label: '...', sub: 'CUSTOM', color: c.aqua, onTap: _customWater)),
                      ],
                    ),
                  ],
                ),
              ),
            ],
            if (s.on(Feature.weight)) ...[
              const SectionLabel('WEIGHT'),
              SlashCard(
                accent: c.volt,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    Row(
                      children: [
                        Expanded(
                          child: TextField(
                            controller: _weight,
                            keyboardType: const TextInputType.numberWithOptions(decimal: true),
                            style: FFText.punch(28, color: c.text),
                            decoration: InputDecoration(
                              labelText: 'Weight',
                              suffixText: Fmt.weightUnit,
                              hintText: t.weightKg != null ? Fmt.weight(t.weightKg!) : null,
                            ),
                          ),
                        ),
                        if (s.vital(VitalKind.bodyFat)) ...[
                          const SizedBox(width: 10),
                          SizedBox(
                            width: 110,
                            child: TextField(
                              controller: _fat,
                              keyboardType: const TextInputType.numberWithOptions(decimal: true),
                              style: FFText.punch(28, color: c.text),
                              decoration: const InputDecoration(labelText: 'Body fat', suffixText: '%'),
                            ),
                          ),
                        ],
                      ],
                    ),
                    const SizedBox(height: 12),
                    PunchButton(label: 'SAVE WEIGHT', icon: FF.scale, height: 50, fontSize: 20, onTap: _saveWeight),
                    if (_weights.length >= 2) ...[
                      const SizedBox(height: 16),
                      Text('TREND', style: FFText.label(12, color: c.muted)),
                      const SizedBox(height: 6),
                      LineChart(
                        height: 110,
                        color: c.volt,
                        points: [
                          for (var i = 0; i < _weights.length; i++)
                            (i / (_weights.length - 1), Fmt.weightValue(_weights[i].value)),
                        ],
                      ),
                    ],
                  ],
                ),
              ),
            ],
            if (s.on(Feature.sleep)) ...[
              const SectionLabel('SLEEP'),
              SlashCard(
                accent: c.violet,
                child: Column(
                  children: [
                    Row(
                      children: [
                        Expanded(child: _TimeBox(label: 'BED', time: _bed, onTap: () => _pickTime(true))),
                        Padding(
                          padding: const EdgeInsets.symmetric(horizontal: 10),
                          child: FFIcon(FF.moon, size: 26, color: c.violet),
                        ),
                        Expanded(child: _TimeBox(label: 'WAKE', time: _wake, onTap: () => _pickTime(false))),
                      ],
                    ),
                    const SizedBox(height: 12),
                    PunchButton(
                      label: 'SAVE SLEEP',
                      height: 50,
                      fontSize: 20,
                      color: c.violet,
                      textColor: Colors.white,
                      onTap: _saveSleep,
                    ),
                  ],
                ),
              ),
            ],
            if (s.on(Feature.gym)) ...[
              const SectionLabel('GYM'),
              SlashCard(
                accent: c.blaze,
                onTap: _startGym,
                child: Row(
                  children: [
                    FFIcon(FF.dumbbell, size: 36, color: c.blaze),
                    const SizedBox(width: 14),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('START GYM SESSION', style: FFText.label(16, color: c.text)),
                          Text('Timer runs while you log sets, reps and weight.',
                              style: FFText.body(13, color: c.muted)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.muted),
                  ],
                ),
              ),
            ],
            if (_recent.isNotEmpty) ...[
              const SectionLabel('RECENT'),
              for (final e in _recent) _LogRow(entry: e, onDelete: () async {
                if (e.id != null) await DB.I.deleteLog(e.id!);
                await AppState.I.refresh();
                await _load();
              }),
            ],
          ],
        ),
      ),
    );
  }
}

class _QuickBtn extends StatelessWidget {
  const _QuickBtn({required this.label, required this.sub, required this.color, required this.onTap});
  final String label;
  final String sub;
  final Color color;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return SlashCard(
      color: color.withValues(alpha: 0.14),
      cut: 10,
      padding: const EdgeInsets.symmetric(vertical: 10),
      onTap: onTap,
      child: Center(
        child: Column(
          children: [
            Text(label, style: FFText.punch(24, color: color)),
            Text(sub, style: FFText.label(10, color: c.muted)),
          ],
        ),
      ),
    );
  }
}

class _TimeBox extends StatelessWidget {
  const _TimeBox({required this.label, required this.time, required this.onTap});
  final String label;
  final TimeOfDay time;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        padding: const EdgeInsets.symmetric(vertical: 10),
        decoration: BoxDecoration(color: c.surface2, borderRadius: BorderRadius.circular(8)),
        child: Column(
          children: [
            Text(label, style: FFText.label(11, color: c.muted)),
            Text(time.format(context), style: FFText.punch(28, color: c.text)),
          ],
        ),
      ),
    );
  }
}

class _LogRow extends StatelessWidget {
  const _LogRow({required this.entry, required this.onDelete});
  final LogEntry entry;
  final VoidCallback onDelete;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final e = entry;
    final (icon, color, text) = switch (e.kind) {
      LogKind.water => (FF.drop, c.aqua, '${e.value.round()} ml water'),
      LogKind.weight => (FF.scale, c.voltText, '${Fmt.weight(e.value)} ${Fmt.weightUnit.toLowerCase()}'),
      LogKind.bodyFat => (FF.scale, c.voltText, '${Fmt.dec(e.value, 1)}% body fat'),
      LogKind.sleep => (FF.moon, c.violet, '${Fmt.hm(e.value.round())} sleep'),
    };
    return Dismissible(
      key: ValueKey('log${e.id}'),
      direction: DismissDirection.endToStart,
      background: Container(
        alignment: Alignment.centerRight,
        padding: const EdgeInsets.only(right: 20),
        color: c.red,
        child: const Icon(Icons.delete_outline_rounded, color: Colors.white),
      ),
      onDismissed: (_) => onDelete(),
      child: Padding(
        padding: const EdgeInsets.symmetric(vertical: 8, horizontal: 4),
        child: Row(
          children: [
            FFIcon(icon, size: 20, color: color),
            const SizedBox(width: 12),
            Expanded(child: Text(text, style: FFText.body(15, color: c.text, weight: FontWeight.w600))),
            Text('${Fmt.dayMonth(e.time)} ${Fmt.time(e.time)}', style: FFText.body(12.5, color: c.muted)),
          ],
        ),
      ),
    );
  }
}
