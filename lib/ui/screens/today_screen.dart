import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/settings.dart';
import '../../services/app_state.dart';
import '../../services/health_service.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';
import 'onboarding.dart';
import 'settings_screen.dart';
import 'share_card.dart';
import 'vitals_screen.dart';
import 'workout_detail.dart';

class TodayScreen extends StatelessWidget {
  const TodayScreen({super.key, required this.onOpenTab});
  final ValueChanged<int> onOpenTab;

  static String hype(double p) {
    if (p >= 1.5) return 'BEAST MODE. 🔥';
    if (p >= 1) return 'GOAL CRUSHED.';
    if (p >= 0.75) return 'SO CLOSE. FINISH IT.';
    if (p >= 0.5) return 'HALFWAY. DON\'T STOP NOW.';
    if (p >= 0.25) return 'WARMING UP. KEEP GOING.';
    return 'WAKE UP THOSE LEGS.';
  }

  static String greeting(String name) {
    final h = DateTime.now().hour;
    final who = name.isEmpty ? '' : ', ${name.split(' ').first.toUpperCase()}';
    if (h < 5) return 'STILL UP$who?';
    if (h < 12) return 'MORNING GRIND$who';
    if (h < 17) return 'KEEP PUSHING$who';
    return 'FINISH STRONG$who';
  }

  @override
  Widget build(BuildContext context) {
    return ListenableBuilder(
      listenable: Listenable.merge([AppState.I, Settings.I]),
      builder: (context, _) => _build(context),
    );
  }

  Widget _build(BuildContext context) {
    final c = context.ff;
    final s = Settings.I;
    final a = AppState.I;
    final t = a.today;
    final stepP = t.steps / s.stepGoal;
    final hc = HealthService.I;
    final showHcBanner = s.on(Feature.healthConnect) && hc.status != HcStatus.connected && hc.status != HcStatus.unknown;

    final tiles = <Widget>[
      if (s.on(Feature.floors))
        StatTile(
          icon: FF.stairs,
          color: c.aqua,
          value: '${t.floors}',
          unit: 'FLOORS',
          label: 'CLIMBED',
          progress: t.floors / s.floorsGoal,
        ),
      if (s.on(Feature.water))
        StatTile(
          icon: FF.drop,
          color: c.aqua,
          value: t.waterMl >= 1000 ? Fmt.dec(t.waterMl / 1000, 1) : '${t.waterMl}',
          unit: t.waterMl >= 1000 ? 'L' : 'ML',
          label: 'WATER',
          progress: t.waterMl / s.waterGoalMl,
          footer: _AddGlass(onTap: () => a.addWater(s.glassMl), ml: s.glassMl),
        ),
      if (s.on(Feature.streaks))
        StatTile(
          icon: FF.flame,
          color: c.blaze,
          value: '${a.streak}',
          unit: a.streak == 1 ? 'DAY' : 'DAYS',
          label: 'STREAK',
          footer: Text('Best: ${a.bestStreak}', style: FFText.body(12, color: c.muted)),
        ),
      if (s.vital(VitalKind.heartRate))
        StatTile(
          icon: FF.heart,
          color: c.red,
          value: t.heart != null ? '${t.heart!.$4.value.round()}' : '--',
          unit: 'BPM',
          label: 'HEART',
          footer: Text(
            t.heart != null
                ? 'Low ${t.heart!.$1} · High ${t.heart!.$3}'
                : (t.restingHr != null ? 'Resting ${t.restingHr!.value.round()}' : 'No readings yet'),
            style: FFText.body(12, color: c.muted),
          ),
          onTap: s.on(Feature.vitals) ? () => _open(context, const VitalsScreen()) : null,
        ),
      if (s.on(Feature.sleep))
        StatTile(
          icon: FF.moon,
          color: c.violet,
          value: _sleepValue(t),
          label: 'SLEEP',
          footer: Text(
            t.sleep != null ? 'From your device' : (t.sleepLoggedMin != null ? 'Logged' : 'Log it in LOG'),
            style: FFText.body(12, color: c.muted),
          ),
          onTap: t.sleep == null ? () => onOpenTab(3) : () => _open(context, const VitalsScreen()),
        ),
      if (s.on(Feature.weight))
        StatTile(
          icon: FF.scale,
          color: c.voltText,
          value: t.weightKg != null ? Fmt.weight(t.weightKg!) : '--',
          unit: Fmt.weightUnit,
          label: 'WEIGHT',
          footer: Text(
            t.weightAt != null ? Fmt.ago(t.weightAt!) : 'Tap to log',
            style: FFText.body(12, color: c.muted),
          ),
          onTap: () => onOpenTab(3),
        ),
    ];

    return SafeArea(
      bottom: false,
      child: RefreshIndicator(
        color: c.onVolt,
        backgroundColor: c.volt,
        onRefresh: () => a.refresh(full: true),
        child: ListView(
          padding: const EdgeInsets.fromLTRB(16, 8, 16, 24),
          children: [
            Row(
              children: [
                Expanded(
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.start,
                    children: [
                      Text(Fmt.fullDate(DateTime.now()), style: FFText.label(13, color: c.muted, spacing: 2)),
                      const SizedBox(height: 2),
                      FittedBox(
                        fit: BoxFit.scaleDown,
                        alignment: Alignment.centerLeft,
                        child: Text(greeting(s.name), style: FFText.punch(34, color: c.text)),
                      ),
                    ],
                  ),
                ),
                _SyncButton(syncing: a.syncing, onTap: () => a.refresh(full: true)),
                IconButton(
                  onPressed: () => _open(context, const SettingsScreen()),
                  icon: Icon(Icons.tune_rounded, color: c.text),
                ),
              ],
            ),
            if (showHcBanner) ...[const SizedBox(height: 12), const _HcBanner()],
            if (!s.profileDone && !s.profileCardDismissed) ...[const SizedBox(height: 12), const _ProfileCard()],
            const SizedBox(height: 14),
            _Hero(steps: t.steps, goal: s.stepGoal, progress: stepP, source: t.stepsSource),
            const SizedBox(height: 12),
            Row(
              children: [
                Expanded(
                  child: _MiniRing(
                    icon: FF.flame,
                    color: c.blaze,
                    value: Fmt.int0(t.kcal),
                    unit: 'KCAL',
                    progress: t.kcal / s.kcalGoal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniRing(
                    icon: FF.bolt,
                    color: c.volt,
                    value: '${t.activeMin}',
                    unit: 'ACTIVE MIN',
                    progress: t.activeMin / s.activeGoal,
                  ),
                ),
                const SizedBox(width: 10),
                Expanded(
                  child: _MiniRing(
                    icon: FF.route,
                    color: c.aqua,
                    value: Fmt.dist(t.distanceM, places: 1),
                    unit: Fmt.distUnit,
                    progress: null,
                  ),
                ),
              ],
            ),
            if (tiles.isNotEmpty) ...[
              const SectionLabel('TODAY\'S NUMBERS'),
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
            if (s.on(Feature.vitals) && HealthService.I.ready)
              SlashCard(
                accent: c.red,
                onTap: () => _open(context, const VitalsScreen()),
                child: Row(
                  children: [
                    FFIcon(FF.pulse, color: c.red, size: 26),
                    const SizedBox(width: 12),
                    Expanded(
                      child: Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          Text('HEALTH DATA', style: FFText.label(15, color: c.text)),
                          Text('Blood oxygen, HRV, blood pressure, sleep stages and more',
                              style: FFText.body(13, color: c.muted)),
                        ],
                      ),
                    ),
                    Icon(Icons.chevron_right_rounded, color: c.muted),
                  ],
                ),
              ),
            const SectionLabel('THIS WEEK'),
            SlashCard(
              child: Row(
                children: [
                  Text('${a.workoutsThisWeek}', style: FFText.punch(46, color: c.voltText)),
                  Text(' / ${s.weeklyWorkoutGoal}', style: FFText.punch(28, color: c.muted)),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('WORKOUTS', style: FFText.label(14, color: c.text)),
                        const SizedBox(height: 6),
                        SlantBar(progress: a.workoutsThisWeek / s.weeklyWorkoutGoal, color: c.volt, height: 10),
                      ],
                    ),
                  ),
                ],
              ),
            ),
            if (a.lastWorkout != null) ...[
              const SectionLabel('LAST WORKOUT'),
              WorkoutCard(workout: a.lastWorkout!),
            ],
            const SizedBox(height: 16),
            PunchButton(
              label: 'SHARE MY DAY',
              icon: FF.share,
              color: c.text,
              textColor: c.bg,
              fontSize: 20,
              height: 52,
              onTap: () => shareToday(context),
            ),
            const SizedBox(height: 90),
          ],
        ),
      ),
    );
  }

  static String _sleepValue(Today t) {
    final m = t.sleep?.minutes ?? t.sleepLoggedMin;
    if (m == null) return '--';
    return '${m ~/ 60}h${(m % 60).toString().padLeft(2, '0')}';
  }

  static void _open(BuildContext context, Widget page) =>
      Navigator.of(context).push(MaterialPageRoute(builder: (_) => page));
}

class _Hero extends StatelessWidget {
  const _Hero({required this.steps, required this.goal, required this.progress, this.source});
  final int steps;
  final int goal;
  final double progress;
  final String? source;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final pct = (progress * 100).round();
    return SlashCard(
      cut: 28,
      padding: const EdgeInsets.fromLTRB(16, 18, 16, 18),
      child: Column(
        children: [
          Row(
            children: [
              Transform(
                transform: Matrix4.skewX(-0.2),
                child: Container(
                  padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 4),
                  color: progress >= 1 ? c.blaze : c.volt,
                  child: Text(
                    progress >= 1 ? 'CRUSHED' : '$pct%',
                    style: FFText.label(13, color: progress >= 1 ? Colors.white : c.onVolt),
                  ),
                ),
              ),
              const SizedBox(width: 10),
              Expanded(
                child: Text(TodayScreen.hype(progress),
                    style: FFText.label(14, color: c.text), overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 14),
          Stack(
            alignment: Alignment.center,
            children: [
              EnergyRing(
                progress: progress,
                color: c.volt,
                size: 236,
                stroke: 20,
                child: Column(
                  mainAxisSize: MainAxisSize.min,
                  children: [
                    FFIcon(FF.steps, size: 30, color: c.voltText),
                    const SizedBox(height: 4),
                    CountUp(
                      value: steps.toDouble(),
                      format: (v) => Fmt.int0(v),
                      style: FFText.punch(58, color: c.text),
                    ),
                    Text('/ ${Fmt.int0(goal)} STEPS', style: FFText.label(13, color: c.muted)),
                  ],
                ),
              ),
              if (progress >= 1) Burst(colors: [c.volt, c.blaze, Colors.white], size: 280),
            ],
          ),
          if (source != null) ...[
            const SizedBox(height: 8),
            Text('Steps from $source', style: FFText.body(12, color: c.muted)),
          ],
        ],
      ),
    );
  }
}

class _MiniRing extends StatelessWidget {
  const _MiniRing({
    required this.icon,
    required this.color,
    required this.value,
    required this.unit,
    required this.progress,
  });

  final String icon;
  final Color color;
  final String value;
  final String unit;
  final double? progress;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return SlashCard(
      padding: const EdgeInsets.symmetric(vertical: 14, horizontal: 6),
      cut: 12,
      child: Column(
        children: [
          EnergyRing(
            progress: progress ?? 0,
            color: color,
            size: 70,
            stroke: 7,
            segments: progress == null ? 1 : 20,
            child: FFIcon(icon, size: 24, color: color),
          ),
          const SizedBox(height: 8),
          FittedBox(fit: BoxFit.scaleDown, child: Text(value, style: FFText.punch(26, color: c.text))),
          Text(unit, style: FFText.label(10.5, color: c.muted), maxLines: 1),
        ],
      ),
    );
  }
}

class _AddGlass extends StatelessWidget {
  const _AddGlass({required this.onTap, required this.ml});
  final VoidCallback onTap;
  final int ml;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return GestureDetector(
      onTap: onTap,
      child: Transform(
        transform: Matrix4.skewX(-0.2),
        child: Container(
          padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 5),
          color: c.aqua.withValues(alpha: 0.16),
          child: Text('+ $ml ML', style: FFText.label(12, color: c.aqua)),
        ),
      ),
    );
  }
}

class _SyncButton extends StatefulWidget {
  const _SyncButton({required this.syncing, required this.onTap});
  final bool syncing;
  final VoidCallback onTap;

  @override
  State<_SyncButton> createState() => _SyncButtonState();
}

class _SyncButtonState extends State<_SyncButton> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: const Duration(seconds: 1));

  @override
  void didUpdateWidget(_SyncButton old) {
    super.didUpdateWidget(old);
    if (widget.syncing && !_c.isAnimating) {
      _c.repeat();
    } else if (!widget.syncing) {
      _c.stop();
      _c.value = 0;
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IconButton(
      onPressed: widget.syncing ? null : widget.onTap,
      icon: RotationTransition(
        turns: _c,
        child: Icon(Icons.sync_rounded, color: context.ff.text),
      ),
    );
  }
}

class _HcBanner extends StatelessWidget {
  const _HcBanner();

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final hc = HealthService.I;
    final needsInstall = hc.status == HcStatus.needsInstall;
    final unavailable = hc.status == HcStatus.unavailable;
    return SlashCard(
      color: c.volt,
      onTap: unavailable
          ? null
          : () async {
              if (needsInstall) {
                await hc.install();
              } else {
                await hc.connect();
                await AppState.I.refresh(full: true);
              }
            },
      child: Row(
        children: [
          FFIcon(FF.pulse, size: 30, color: c.onVolt),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text(
                  unavailable ? 'HEALTH CONNECT NOT AVAILABLE' : 'CONNECT YOUR WATCH & BAND',
                  style: FFText.label(15, color: c.onVolt),
                ),
                Text(
                  unavailable
                      ? 'This phone can\'t use Health Connect. Phone steps still work.'
                      : needsInstall
                          ? 'Install Health Connect to pull in data from your devices.'
                          : 'Allow Health Connect to bring in steps, heart rate, sleep and more.',
                  style: FFText.body(13, color: c.onVolt.withValues(alpha: 0.8)),
                ),
              ],
            ),
          ),
          if (!unavailable) Icon(Icons.arrow_forward_rounded, color: c.onVolt),
        ],
      ),
    );
  }
}

class _ProfileCard extends StatelessWidget {
  const _ProfileCard();

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return SlashCard(
      accent: c.blaze,
      onTap: () => showProfileSheet(context),
      padding: const EdgeInsets.fromLTRB(16, 12, 4, 12),
      child: Row(
        children: [
          FFIcon(FF.target, size: 28, color: c.blaze),
          const SizedBox(width: 12),
          Expanded(
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                Text('FINISH YOUR PROFILE', style: FFText.label(15, color: c.text)),
                Text('Add your weight and age for accurate calories and heart zones.',
                    style: FFText.body(13, color: c.muted)),
              ],
            ),
          ),
          IconButton(
            tooltip: 'Not now',
            onPressed: () => Settings.I.profileCardDismissed = true,
            icon: Icon(Icons.close_rounded, color: c.muted, size: 20),
          ),
        ],
      ),
    );
  }
}
