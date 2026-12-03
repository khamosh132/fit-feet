import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/format.dart';
import '../../core/settings.dart';
import '../../services/app_state.dart';
import '../../services/health_service.dart';
import '../../services/reminders.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';
import 'strap_screen.dart';

class SettingsScreen extends StatelessWidget {
  const SettingsScreen({super.key});

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Settings.I,
      builder: (context, _) => const _SettingsBody(),
    );
  }
}

class _SettingsBody extends StatelessWidget {
  const _SettingsBody();

  Future<void> _toggleFeature(BuildContext context, Feature f, bool v) async {
    final s = Settings.I;
    s.setFeature(f, v);
    if (f == Feature.healthConnect && v && HealthService.I.status == HcStatus.notConnected) {
      await HealthService.I.connect();
    }
    if (f == Feature.water || f == Feature.weight) await Reminders.apply();
    if (f == Feature.widget && v) await AppState.I.pushWidget();
    AppState.I.refresh();
  }

  Future<void> _toggleReminder(BuildContext context, ReminderKind k, bool v) async {
    if (v) {
      final ok = await Reminders.askPermission();
      if (!ok && context.mounted) {
        ScaffoldMessenger.of(context).showSnackBar(
          const SnackBar(content: Text('Allow notifications for Fit Feet to get reminders.')),
        );
      }
    }
    Settings.I.setReminder(k, v);
    await Reminders.apply();
  }

  Future<void> _pickTime(BuildContext context, ReminderKind k) async {
    final t = await showTimePicker(context: context, initialTime: Settings.I.reminderTime(k));
    if (t == null) return;
    Settings.I.setReminderTime(k, t);
    await Reminders.apply();
  }

  Future<void> _editName(BuildContext context) async {
    final ctrl = TextEditingController(text: Settings.I.name);
    final v = await showDialog<String>(
      context: context,
      builder: (ctx) => AlertDialog(
        title: Text('YOUR NAME', style: FFText.punch(26, color: ctx.ff.text)),
        content: TextField(controller: ctrl, autofocus: true, textCapitalization: TextCapitalization.words),
        actions: [
          TextButton(onPressed: () => Navigator.pop(ctx), child: const Text('CANCEL')),
          TextButton(onPressed: () => Navigator.pop(ctx, ctrl.text), child: const Text('SAVE')),
        ],
      ),
    );
    ctrl.dispose();
    if (v != null) Settings.I.name = v;
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final s = Settings.I;
    final hc = HealthService.I;
    final hcText = switch (hc.status) {
      HcStatus.connected => 'Connected',
      HcStatus.notConnected => 'Not connected: tap to allow',
      HcStatus.needsInstall => 'Needs installing: tap to install',
      HcStatus.unavailable => 'Not available on this phone',
      HcStatus.unknown => 'Checking…',
    };

    return Scaffold(
      appBar: AppBar(title: const Text('SETTINGS')),
      body: ListView(
        padding: const EdgeInsets.fromLTRB(16, 0, 16, 40),
        children: [
          // ---- Look ----
          const SectionLabel('LOOK'),
          Row(
            children: [
              for (final (m, label, icon) in [
                (ThemeMode.system, 'AUTO', Icons.brightness_auto_rounded),
                (ThemeMode.light, 'LIGHT', Icons.light_mode_rounded),
                (ThemeMode.dark, 'DARK', Icons.dark_mode_rounded),
              ])
                Expanded(
                  child: Padding(
                    padding: const EdgeInsets.symmetric(horizontal: 4),
                    child: SlashCard(
                      color: s.themeMode == m ? c.volt : c.surface,
                      cut: 12,
                      padding: const EdgeInsets.symmetric(vertical: 14),
                      onTap: () => s.themeMode = m,
                      child: Column(
                        children: [
                          Icon(icon, color: s.themeMode == m ? c.onVolt : c.text),
                          const SizedBox(height: 6),
                          Text(label, style: FFText.label(14, color: s.themeMode == m ? c.onVolt : c.text)),
                        ],
                      ),
                    ),
                  ),
                ),
            ],
          ),

          // ---- Profile ----
          const SectionLabel('YOU'),
          SlashCard(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(
              children: [
                _Row(
                  title: 'Name',
                  value: s.name.isEmpty ? 'Add' : s.name,
                  onTap: () => _editName(context),
                ),
                _StepRow(
                  title: 'Age',
                  value: '${s.age}',
                  onMinus: () => s.age = s.age - 1,
                  onPlus: () => s.age = s.age + 1,
                  hint: 'Used for heart-rate zones',
                ),
                _StepRow(
                  title: 'Weight',
                  value: '${Fmt.weight(s.weightKg)} ${Fmt.weightUnit.toLowerCase()}',
                  onMinus: () => s.weightKg = s.weightKg - (s.metric ? 0.5 : 0.453592),
                  onPlus: () => s.weightKg = s.weightKg + (s.metric ? 0.5 : 0.453592),
                  hint: 'Used for calories',
                ),
                SwitchListTile(
                  value: s.metric,
                  onChanged: (v) => s.metric = v,
                  title: Text('Metric units', style: FFText.body(16, color: c.text, weight: FontWeight.w600)),
                  subtitle: Text(s.metric ? 'Kilometres and kilograms' : 'Miles and pounds',
                      style: FFText.body(13, color: c.muted)),
                ),
              ],
            ),
          ),

          // ---- Goals ----
          const SectionLabel('GOALS'),
          SlashCard(
            padding: const EdgeInsets.symmetric(vertical: 6, horizontal: 4),
            child: Column(
              children: [
                _StepRow(
                  title: 'Daily steps',
                  value: Fmt.int0(s.stepGoal),
                  onMinus: () => s.stepGoal = s.stepGoal - 500,
                  onPlus: () => s.stepGoal = s.stepGoal + 500,
                ),
                _StepRow(
                  title: 'Active calories',
                  value: '${s.kcalGoal} kcal',
                  onMinus: () => s.kcalGoal = s.kcalGoal - 50,
                  onPlus: () => s.kcalGoal = s.kcalGoal + 50,
                ),
                _StepRow(
                  title: 'Active minutes',
                  value: '${s.activeGoal} min',
                  onMinus: () => s.activeGoal = s.activeGoal - 5,
                  onPlus: () => s.activeGoal = s.activeGoal + 5,
                ),
                _StepRow(
                  title: 'Workouts per week',
                  value: '${s.weeklyWorkoutGoal}',
                  onMinus: () => s.weeklyWorkoutGoal = s.weeklyWorkoutGoal - 1,
                  onPlus: () => s.weeklyWorkoutGoal = s.weeklyWorkoutGoal + 1,
                ),
                if (s.on(Feature.water)) ...[
                  _StepRow(
                    title: 'Water',
                    value: Fmt.water(s.waterGoalMl),
                    onMinus: () => s.waterGoalMl = s.waterGoalMl - 250,
                    onPlus: () => s.waterGoalMl = s.waterGoalMl + 250,
                  ),
                  _StepRow(
                    title: 'Glass size',
                    value: '${s.glassMl} ml',
                    onMinus: () => s.glassMl = s.glassMl - 50,
                    onPlus: () => s.glassMl = s.glassMl + 50,
                  ),
                ],
                if (s.on(Feature.floors))
                  _StepRow(
                    title: 'Floors',
                    value: '${s.floorsGoal}',
                    onMinus: () => s.floorsGoal = s.floorsGoal - 1,
                    onPlus: () => s.floorsGoal = s.floorsGoal + 1,
                  ),
              ],
            ),
          ),

          // ---- Features ----
          const SectionLabel('FEATURES'),
          Text('Switch off anything you don\'t use. It disappears from the app.',
              style: FFText.body(13, color: c.muted)),
          const SizedBox(height: 8),
          SlashCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final f in Feature.values)
                  SwitchListTile(
                    value: s.on(f),
                    onChanged: (v) {
                      HapticFeedback.selectionClick();
                      _toggleFeature(context, f, v);
                    },
                    title: Text(f.title, style: FFText.body(16, color: c.text, weight: FontWeight.w600)),
                    subtitle: Text(f.subtitle, style: FFText.body(13, color: c.muted)),
                  ),
              ],
            ),
          ),

          // ---- Health Connect ----
          if (s.on(Feature.healthConnect)) ...[
            const SectionLabel('HEALTH CONNECT'),
            SlashCard(
              accent: hc.status == HcStatus.connected ? c.volt : c.blaze,
              onTap: () async {
                if (hc.status == HcStatus.needsInstall) {
                  await hc.install();
                } else if (hc.status != HcStatus.unavailable) {
                  await hc.connect();
                  AppState.I.refresh(full: true);
                }
              },
              child: Row(
                children: [
                  FFIcon(FF.pulse, size: 26, color: hc.status == HcStatus.connected ? c.voltText : c.blaze),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text(hcText, style: FFText.body(15, color: c.text, weight: FontWeight.w700)),
                        Text(
                          'Your watch or band app (Samsung Health, Fitbit, Mi Fitness and others) shares into Health Connect, and Fit Feet reads from there. Tap to review what is allowed.',
                          style: FFText.body(12.5, color: c.muted),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (s.on(Feature.vitals)) ...[
              const SizedBox(height: 10),
              SlashCard(
                padding: const EdgeInsets.symmetric(vertical: 4),
                child: Column(
                  children: [
                    for (final k in VitalKind.values)
                      SwitchListTile(
                        dense: true,
                        value: s.vital(k),
                        onChanged: (v) {
                          s.setVital(k, v);
                          AppState.I.refresh();
                        },
                        title: Text(k.title, style: FFText.body(15, color: c.text, weight: FontWeight.w600)),
                      ),
                  ],
                ),
              ),
            ],
          ],

          // ---- Strap ----
          if (s.on(Feature.heartStrap)) ...[
            const SectionLabel('HEART-RATE STRAP'),
            SlashCard(
              accent: c.red,
              onTap: () => Navigator.of(context).push(MaterialPageRoute(builder: (_) => const StrapScreen())),
              child: Row(
                children: [
                  FFIcon(FF.bluetooth, size: 26, color: c.red),
                  const SizedBox(width: 12),
                  Expanded(
                    child: Text(
                      s.strapName ?? 'Pair a strap',
                      style: FFText.body(16, color: c.text, weight: FontWeight.w700),
                    ),
                  ),
                  Icon(Icons.chevron_right_rounded, color: c.muted),
                ],
              ),
            ),
          ],

          // ---- Reminders ----
          const SectionLabel('REMINDERS'),
          SlashCard(
            padding: const EdgeInsets.symmetric(vertical: 4),
            child: Column(
              children: [
                for (final k in ReminderKind.values)
                  if (!(k == ReminderKind.water && !s.on(Feature.water)) &&
                      !(k == ReminderKind.weighIn && !s.on(Feature.weight)))
                    ListTile(
                      title: Text(k.title, style: FFText.body(16, color: c.text, weight: FontWeight.w600)),
                      subtitle: Text(
                        k == ReminderKind.water ? k.subtitle : '${k.subtitle} · ${s.reminderTime(k).format(context)}',
                        style: FFText.body(13, color: c.muted),
                      ),
                      onTap: k == ReminderKind.water ? null : () => _pickTime(context, k),
                      trailing: Switch(
                        value: s.reminder(k),
                        onChanged: (v) => _toggleReminder(context, k, v),
                      ),
                    ),
              ],
            ),
          ),

          // ---- About ----
          const SectionLabel('ABOUT'),
          SlashCard(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Row(
                  children: [
                    FFIcon(FF.foot, size: 30, color: c.voltText),
                    const SizedBox(width: 10),
                    Text('FIT FEET', style: FFText.punch(30, color: c.text)),
                    const Spacer(),
                    Text('v1.0', style: FFText.label(13, color: c.muted)),
                  ],
                ),
                const SizedBox(height: 8),
                Text('Made by UHK Studios.', style: FFText.body(14, color: c.text)),
                const SizedBox(height: 4),
                Text(
                  'Your data stays on this phone. No account, no cloud. Map tiles © OpenStreetMap contributors.',
                  style: FFText.body(13, color: c.muted),
                ),
              ],
            ),
          ),
        ],
      ),
    );
  }
}

class _Row extends StatelessWidget {
  const _Row({required this.title, required this.value, required this.onTap});
  final String title;
  final String value;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return ListTile(
      onTap: onTap,
      title: Text(title, style: FFText.body(16, color: c.text, weight: FontWeight.w600)),
      trailing: Text(value, style: FFText.punch(22, color: c.voltText)),
    );
  }
}

class _StepRow extends StatelessWidget {
  const _StepRow({required this.title, required this.value, required this.onMinus, required this.onPlus, this.hint});
  final String title;
  final String value;
  final VoidCallback onMinus;
  final VoidCallback onPlus;
  final String? hint;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Padding(
      padding: const EdgeInsets.symmetric(horizontal: 16, vertical: 6),
      child: Row(
        children: [
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(title, style: FFText.body(16, color: c.text, weight: FontWeight.w600)),
                if (hint != null) Text(hint!, style: FFText.body(12, color: c.muted)),
              ],
            ),
          ),
          _Round(icon: Icons.remove_rounded, onTap: onMinus),
          SizedBox(
            width: 96,
            child: Text(value, textAlign: TextAlign.center, style: FFText.punch(22, color: c.text)),
          ),
          _Round(icon: Icons.add_rounded, onTap: onPlus),
        ],
      ),
    );
  }
}

class _Round extends StatelessWidget {
  const _Round({required this.icon, required this.onTap});
  final IconData icon;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Material(
      color: c.surface2,
      shape: const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(8))),
      child: InkWell(
        onTap: () {
          HapticFeedback.selectionClick();
          onTap();
        },
        child: SizedBox(width: 36, height: 36, child: Icon(icon, size: 20, color: c.text)),
      ),
    );
  }
}
