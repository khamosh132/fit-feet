import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import '../../core/settings.dart';
import '../../data/models.dart';
import '../../services/heart_rate.dart';
import '../../services/tracker.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';
import 'live_workout.dart';
import 'strap_screen.dart';

class TrainScreen extends StatefulWidget {
  const TrainScreen({super.key});

  @override
  State<TrainScreen> createState() => _TrainScreenState();
}

class _TrainScreenState extends State<TrainScreen> {
  WorkoutType _type =
      WorkoutType.values[(Settings.I.prefs.getInt('lastType') ?? 0).clamp(0, WorkoutType.values.length - 1).toInt()];

  @override
  void initState() {
    super.initState();
    if (Settings.I.on(Feature.heartStrap)) HeartRate.I.connectSaved();
  }

  Future<void> _start() async {
    Settings.I.prefs.setInt('lastType', _type.index);
    final go = await Navigator.of(context).push<bool>(
      PageRouteBuilder(
        opaque: false,
        pageBuilder: (_, _, _) => const _Countdown(),
        transitionsBuilder: (_, a, _, child) => FadeTransition(opacity: a, child: child),
      ),
    );
    if (go != true || !mounted) return;
    final err = await Tracker.I.start(_type);
    if (!mounted) return;
    if (err != null) {
      ScaffoldMessenger.of(context).showSnackBar(SnackBar(content: Text(err)));
      return;
    }
    Navigator.of(context).pushReplacement(MaterialPageRoute(builder: (_) => const LiveWorkout()));
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final s = Settings.I;
    final types = WorkoutType.values.where((t) => t != WorkoutType.gym || s.on(Feature.gym)).toList();
    return Scaffold(
      appBar: AppBar(title: const Text('CHOOSE YOUR FIGHT')),
      body: SafeArea(
        child: Column(
          children: [
            Expanded(
              child: GridView.count(
                crossAxisCount: 2,
                padding: const EdgeInsets.all(16),
                mainAxisSpacing: 12,
                crossAxisSpacing: 12,
                childAspectRatio: 1.15,
                children: [
                  for (final t in types)
                    _TypeCard(
                      type: t,
                      selected: _type == t,
                      gpsOff: t.usesGps && !s.on(Feature.gps),
                      onTap: () {
                        HapticFeedback.selectionClick();
                        setState(() => _type = t);
                      },
                    ),
                ],
              ),
            ),
            if (s.on(Feature.heartStrap))
              Padding(
                padding: const EdgeInsets.symmetric(horizontal: 16),
                child: ListenableBuilder(
                  listenable: HeartRate.I,
                  builder: (context, _) {
                    final hr = HeartRate.I;
                    final has = s.strapAddress != null;
                    final txt = switch (hr.state) {
                      StrapState.connected => '${s.strapName ?? 'Strap'} connected',
                      StrapState.connecting || StrapState.reconnecting => 'Connecting to ${s.strapName ?? 'strap'}…',
                      _ => has ? '${s.strapName} not connected' : 'No heart-rate strap paired',
                    };
                    return SlashCard(
                      onTap: () => Navigator.of(context)
                          .push(MaterialPageRoute(builder: (_) => const StrapScreen())),
                      child: Row(
                        children: [
                          BeatingHeart(bpm: hr.liveBpm, size: 26),
                          const SizedBox(width: 12),
                          Expanded(child: Text(txt, style: FFText.body(15, color: c.text, weight: FontWeight.w600))),
                          if (hr.liveBpm != null)
                            Text('${hr.liveBpm}', style: FFText.punch(28, color: c.red))
                          else
                            Text(has ? 'RETRY' : 'PAIR', style: FFText.label(14, color: c.voltText)),
                        ],
                      ),
                    );
                  },
                ),
              ),
            Padding(
              padding: const EdgeInsets.fromLTRB(16, 16, 16, 12),
              child: PunchButton(
                label: 'START ${_type.label}',
                icon: FF.play,
                height: 66,
                fontSize: 30,
                onTap: _start,
              ),
            ),
          ],
        ),
      ),
    );
  }
}

class _TypeCard extends StatelessWidget {
  const _TypeCard({required this.type, required this.selected, required this.gpsOff, required this.onTap});
  final WorkoutType type;
  final bool selected;
  final bool gpsOff;
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final fg = selected ? c.onVolt : c.text;
    return AnimatedScale(
      scale: selected ? 1.0 : 0.96,
      duration: const Duration(milliseconds: 160),
      child: SlashCard(
        color: selected ? c.volt : c.surface,
        cut: 22,
        onTap: onTap,
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            FFIcon(type.icon, size: 44, color: selected ? c.onVolt : c.voltText),
            const Spacer(),
            Text(type.label, style: FFText.punch(34, color: fg)),
            Text(
              type.usesGps ? (gpsOff ? 'Timer only (GPS off)' : 'GPS + route') : 'Timer + log',
              style: FFText.body(12, color: selected ? c.onVolt.withValues(alpha: 0.7) : c.muted),
            ),
          ],
        ),
      ),
    );
  }
}

/// 3, 2, 1, GO!
class _Countdown extends StatefulWidget {
  const _Countdown();

  @override
  State<_Countdown> createState() => _CountdownState();
}

class _CountdownState extends State<_Countdown> {
  int _n = 3;

  @override
  void initState() {
    super.initState();
    _run();
  }

  Future<void> _run() async {
    for (var i = 3; i >= 0; i--) {
      if (!mounted) return;
      setState(() => _n = i);
      if (i == 0) {
        HapticFeedback.heavyImpact();
      } else {
        HapticFeedback.mediumImpact();
      }
      await Future<void>.delayed(Duration(milliseconds: i == 0 ? 550 : 850));
    }
    if (mounted) Navigator.of(context).pop(true);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return GestureDetector(
      onTap: () => Navigator.of(context).pop(false),
      child: Container(
        color: (_n == 0 ? c.volt : Colors.black).withValues(alpha: 0.94),
        alignment: Alignment.center,
        child: AnimatedSwitcher(
          duration: const Duration(milliseconds: 260),
          transitionBuilder: (child, a) => ScaleTransition(
            scale: Tween(begin: 2.2, end: 1.0).animate(CurvedAnimation(parent: a, curve: Curves.easeOutBack)),
            child: FadeTransition(opacity: a, child: child),
          ),
          child: Text(
            _n == 0 ? 'GO!' : '$_n',
            key: ValueKey(_n),
            style: FFText.punch(_n == 0 ? 150 : 190, color: _n == 0 ? c.onVolt : c.volt),
          ),
        ),
      ),
    );
  }
}
