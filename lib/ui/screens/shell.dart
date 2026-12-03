import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/settings.dart';
import '../../services/app_state.dart';
import '../../services/awards.dart';
import '../../services/tracker.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';
import 'awards_screen.dart';
import 'history_screen.dart';
import 'live_workout.dart';
import 'log_screen.dart';
import 'today_screen.dart';
import 'train_screen.dart';

class Shell extends StatefulWidget {
  const Shell({super.key});

  @override
  State<Shell> createState() => _ShellState();
}

class _ShellState extends State<Shell> with WidgetsBindingObserver {
  int _tab = 0;
  bool _showingAward = false;

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addObserver(this);
    AppState.I.addListener(_onState);
    AppState.I.start();
    _askMotionOnce();
  }

  /// The phone step counter needs one permission. Ask the first time Today opens.
  Future<void> _askMotionOnce() async {
    final s = Settings.I;
    if (s.askedMotion) return;
    s.askedMotion = true;
    final r = await Permission.activityRecognition.request();
    if (r.isGranted) AppState.I.refresh();
  }

  @override
  void dispose() {
    WidgetsBinding.instance.removeObserver(this);
    AppState.I.removeListener(_onState);
    super.dispose();
  }

  @override
  void didChangeAppLifecycleState(AppLifecycleState s) {
    if (s == AppLifecycleState.resumed) AppState.I.refresh();
  }

  void _onState() {
    if (_showingAward || AppState.I.newAwards.isEmpty || !mounted) return;
    final a = AppState.I.newAwards.removeAt(0);
    _showingAward = true;
    showAwardCelebration(context, a).then((_) {
      _showingAward = false;
      _onState();
    });
  }

  void _go(int i) {
    if (i == 2) {
      HapticFeedback.heavyImpact();
      if (Tracker.I.running) {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const LiveWorkout()));
      } else {
        Navigator.of(context).push(MaterialPageRoute(builder: (_) => const TrainScreen()));
      }
      return;
    }
    setState(() => _tab = i);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final badges = Settings.I.on(Feature.badges);
    final pages = [
      TodayScreen(onOpenTab: _go),
      const HistoryScreen(),
      const SizedBox.shrink(),
      const LogScreen(),
      badges ? const AwardsScreen() : const RecordsOff(),
    ];
    return Scaffold(
      body: Column(
        children: [
          Expanded(child: IndexedStack(index: _tab, children: pages)),
          ListenableBuilder(
            listenable: Tracker.I,
            builder: (context, _) => Tracker.I.running ? _LiveBanner(onTap: () => _go(2)) : const SizedBox.shrink(),
          ),
        ],
      ),
      bottomNavigationBar: _NavBar(index: _tab, onTap: _go, c: c),
    );
  }
}

class RecordsOff extends StatelessWidget {
  const RecordsOff({super.key});

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Center(
      child: Text('Badges are switched off in Settings.', style: FFText.body(15, color: c.muted)),
    );
  }
}

class _LiveBanner extends StatelessWidget {
  const _LiveBanner({required this.onTap});
  final VoidCallback onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final t = Tracker.I;
    return GestureDetector(
      onTap: onTap,
      child: Container(
        color: c.blaze,
        padding: const EdgeInsets.symmetric(horizontal: 18, vertical: 10),
        child: Row(
          children: [
            FFIcon(t.type.icon, size: 20, color: Colors.white),
            const SizedBox(width: 10),
            Text('${t.type.label} IN PROGRESS', style: FFText.label(14, color: Colors.white)),
            const Spacer(),
            Text(_clock(t.elapsed), style: FFText.punch(22, color: Colors.white)),
          ],
        ),
      ),
    );
  }

  static String _clock(Duration d) {
    String two(int v) => v.toString().padLeft(2, '0');
    return d.inHours > 0
        ? '${d.inHours}:${two(d.inMinutes % 60)}:${two(d.inSeconds % 60)}'
        : '${two(d.inMinutes)}:${two(d.inSeconds % 60)}';
  }
}

class _NavBar extends StatelessWidget {
  const _NavBar({required this.index, required this.onTap, required this.c});
  final int index;
  final ValueChanged<int> onTap;
  final FFColors c;

  @override
  Widget build(BuildContext context) {
    final items = [
      (FF.bolt, 'TODAY'),
      (FF.chart, 'HISTORY'),
      (FF.play, 'GO'),
      (FF.plus, 'LOG'),
      (FF.trophy, 'AWARDS'),
    ];
    return Container(
      decoration: BoxDecoration(
        color: c.surface,
        border: Border(top: BorderSide(color: c.line)),
      ),
      child: SafeArea(
        top: false,
        child: SizedBox(
          height: 68,
          child: Row(
            children: [
              for (var i = 0; i < items.length; i++)
                Expanded(
                  child: i == 2
                      ? Center(
                          child: GestureDetector(
                            onTap: () => onTap(2),
                            child: Transform(
                              alignment: Alignment.center,
                              transform: Matrix4.skewX(-0.18),
                              child: Container(
                                width: 64,
                                height: 48,
                                decoration: BoxDecoration(
                                  color: c.volt,
                                  borderRadius: BorderRadius.circular(6),
                                  boxShadow: [
                                    BoxShadow(color: c.volt.withValues(alpha: 0.45), blurRadius: 16),
                                  ],
                                ),
                                child: Transform(
                                  alignment: Alignment.center,
                                  transform: Matrix4.skewX(0.18),
                                  child: Center(child: Text('GO', style: FFText.punch(26, color: c.onVolt))),
                                ),
                              ),
                            ),
                          ),
                        )
                      : InkWell(
                          onTap: () => onTap(i),
                          child: Column(
                            mainAxisAlignment: MainAxisAlignment.center,
                            children: [
                              FFIcon(items[i].$1, size: 22, color: index == i ? c.voltText : c.muted),
                              const SizedBox(height: 4),
                              Text(
                                items[i].$2,
                                style: FFText.label(10.5, color: index == i ? c.text : c.muted, spacing: 1.2),
                              ),
                              const SizedBox(height: 3),
                              AnimatedContainer(
                                duration: const Duration(milliseconds: 200),
                                width: index == i ? 18 : 0,
                                height: 3,
                                color: c.volt,
                              ),
                            ],
                          ),
                        ),
                ),
            ],
          ),
        ),
      ),
    );
  }
}

/// Full-screen "you earned it" moment.
Future<void> showAwardCelebration(BuildContext context, Award a) {
  HapticFeedback.heavyImpact();
  return showGeneralDialog(
    context: context,
    barrierDismissible: true,
    barrierLabel: 'award',
    barrierColor: Colors.black.withValues(alpha: 0.82),
    transitionDuration: const Duration(milliseconds: 350),
    pageBuilder: (context, _, _) {
      final c = context.ff;
      final color = tierColor(c, a.tier);
      return Center(
        child: Material(
          color: Colors.transparent,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              Stack(
                alignment: Alignment.center,
                children: [
                  Burst(colors: [color, c.volt, c.blaze, Colors.white], size: 300),
                  Transform.rotate(
                    angle: -0.12,
                    child: Container(
                      width: 130,
                      height: 130,
                      decoration: ShapeDecoration(
                        color: color,
                        shape: const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(34))),
                        shadows: [BoxShadow(color: color.withValues(alpha: 0.6), blurRadius: 40)],
                      ),
                      child: Center(child: FFIcon(a.icon, size: 66, color: Colors.black)),
                    ),
                  ),
                ],
              ),
              Text('BADGE UNLOCKED', style: FFText.label(14, color: color, spacing: 3)),
              const SizedBox(height: 6),
              Text(a.title, style: FFText.punch(46, color: Colors.white)),
              const SizedBox(height: 6),
              Text(a.desc, style: FFText.body(16, color: Colors.white70)),
              const SizedBox(height: 28),
              PunchButton(
                label: 'LET\'S GO',
                expand: false,
                onTap: () => Navigator.of(context).pop(),
              ),
            ],
          ),
        ),
      );
    },
    transitionBuilder: (context, anim, _, child) => ScaleTransition(
      scale: CurvedAnimation(parent: anim, curve: Curves.easeOutBack),
      child: FadeTransition(opacity: anim, child: child),
    ),
  );
}

Color tierColor(FFColors c, int tier) => switch (tier) {
      3 => c.violet,
      2 => c.volt,
      _ => c.blaze,
    };
