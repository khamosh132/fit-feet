import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/settings.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';

/// First launch: one quick screen. Pick a step goal or skip straight in.
/// Everything else (profile, permissions) is asked later, when it's needed.
class Onboarding extends StatelessWidget {
  const Onboarding({super.key});

  void _done() {
    HapticFeedback.heavyImpact();
    Settings.I.onboarded = true;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final s = Settings.I;
    return Scaffold(
      body: SafeArea(
        child: ListenableBuilder(
          listenable: s,
          builder: (context, _) => Column(
            children: [
              Align(
                alignment: Alignment.centerRight,
                child: TextButton(
                  onPressed: _done,
                  child: Text('SKIP', style: FFText.label(15, color: c.muted)),
                ),
              ),
              Expanded(
                child: ListView(
                  padding: const EdgeInsets.symmetric(horizontal: 24),
                  children: [
                    const SizedBox(height: 8),
                    Stack(
                      alignment: Alignment.center,
                      children: [
                        Burst(colors: [c.volt, c.blaze, c.text], size: 220),
                        Transform.rotate(
                          angle: -0.08,
                          child: Container(
                            width: 110,
                            height: 110,
                            decoration: ShapeDecoration(
                              color: c.volt,
                              shape: const BeveledRectangleBorder(
                                borderRadius: BorderRadius.all(Radius.circular(28)),
                              ),
                              shadows: [BoxShadow(color: c.volt.withValues(alpha: 0.5), blurRadius: 40)],
                            ),
                            child: Center(child: FFIcon(FF.foot, size: 70, color: c.onVolt)),
                          ),
                        ),
                      ],
                    ),
                    const SizedBox(height: 10),
                    Text('FIT\nFEET.', style: FFText.punch(100, color: c.text, height: 0.85)),
                    const SizedBox(height: 12),
                    Text(
                      'Steps, runs, rides, heart rate, sleep. Every rep counts. Let\'s make them count loud.',
                      style: FFText.body(17, color: c.muted, height: 1.35),
                    ),
                    const SizedBox(height: 26),
                    Text('DAILY STEP GOAL', style: FFText.label(14, color: c.muted)),
                    const SizedBox(height: 10),
                    Wrap(
                      spacing: 8,
                      runSpacing: 8,
                      children: [
                        for (final g in [6000, 8000, 10000, 12000, 15000, 20000])
                          SlantChip(
                            label: Fmt.int0(g),
                            selected: s.stepGoal == g,
                            onTap: () => s.stepGoal = g,
                          ),
                      ],
                    ),
                    const SizedBox(height: 8),
                    Text('You can change this any time in Settings.', style: FFText.body(13, color: c.muted)),
                  ],
                ),
              ),
              Padding(
                padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
                child: PunchButton(label: 'LET\'S GO', icon: FF.bolt, height: 64, fontSize: 28, onTap: _done),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Bottom sheet to fill in name, age, weight and units. Used by the
/// "Finish your profile" card on Today.
Future<void> showProfileSheet(BuildContext context) {
  return showModalBottomSheet(
    context: context,
    isScrollControlled: true,
    builder: (_) => const _ProfileSheet(),
  );
}

class _ProfileSheet extends StatefulWidget {
  const _ProfileSheet();

  @override
  State<_ProfileSheet> createState() => _ProfileSheetState();
}

class _ProfileSheetState extends State<_ProfileSheet> {
  final _name = TextEditingController(text: Settings.I.name);

  @override
  void dispose() {
    _name.dispose();
    super.dispose();
  }

  void _save() {
    final s = Settings.I;
    s.name = _name.text;
    s.profileDone = true;
    HapticFeedback.mediumImpact();
    Navigator.of(context).pop();
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final s = Settings.I;
    return Padding(
      padding: EdgeInsets.only(bottom: MediaQuery.of(context).viewInsets.bottom),
      child: ListenableBuilder(
        listenable: s,
        builder: (context, _) => ListView(
          shrinkWrap: true,
          padding: const EdgeInsets.fromLTRB(20, 22, 20, 24),
          children: [
            Text('YOUR PROFILE', style: FFText.punch(36, color: c.text)),
            Text('Makes calories and heart-rate zones accurate.', style: FFText.body(14, color: c.muted)),
            const SizedBox(height: 16),
            TextField(
              controller: _name,
              textCapitalization: TextCapitalization.words,
              style: FFText.body(18, color: c.text, weight: FontWeight.w600),
              decoration: const InputDecoration(labelText: 'Your name (optional)'),
            ),
            const SizedBox(height: 14),
            _Pick(
              label: 'AGE',
              value: '${s.age}',
              onMinus: () => s.age = s.age - 1,
              onPlus: () => s.age = s.age + 1,
            ),
            _Pick(
              label: 'WEIGHT',
              value: '${Fmt.weight(s.weightKg)} ${Fmt.weightUnit}',
              onMinus: () => s.weightKg = s.weightKg - (s.metric ? 1 : 0.453592),
              onPlus: () => s.weightKg = s.weightKg + (s.metric ? 1 : 0.453592),
            ),
            Row(
              children: [
                SlantChip(label: 'KM · KG', selected: s.metric, onTap: () => s.metric = true),
                const SizedBox(width: 8),
                SlantChip(label: 'MI · LB', selected: !s.metric, onTap: () => s.metric = false),
              ],
            ),
            const SizedBox(height: 20),
            PunchButton(label: 'SAVE', height: 56, fontSize: 24, onTap: _save),
          ],
        ),
      ),
    );
  }
}

class _Pick extends StatelessWidget {
  const _Pick({required this.label, required this.value, required this.onMinus, required this.onPlus});
  final String label;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Padding(
      padding: const EdgeInsets.only(bottom: 12),
      child: SlashCard(
        color: c.surface2,
        padding: const EdgeInsets.symmetric(horizontal: 12, vertical: 8),
        child: Row(
          children: [
            Text(label, style: FFText.label(14, color: c.muted)),
            const Spacer(),
            IconButton(onPressed: onMinus, icon: Icon(Icons.remove_rounded, color: c.text)),
            SizedBox(
              width: 110,
              child: Text(value, textAlign: TextAlign.center, style: FFText.punch(30, color: c.text)),
            ),
            IconButton(onPressed: onPlus, icon: Icon(Icons.add_rounded, color: c.text)),
          ],
        ),
      ),
    );
  }
}
