import 'package:flutter/material.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../../core/format.dart';
import '../../core/settings.dart';
import '../../services/health_service.dart';
import '../../services/reminders.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';

/// First launch: who you are, your goal, and what Fit Feet may use.
class Onboarding extends StatefulWidget {
  const Onboarding({super.key});

  @override
  State<Onboarding> createState() => _OnboardingState();
}

class _OnboardingState extends State<Onboarding> {
  final _page = PageController();
  int _i = 0;
  final _name = TextEditingController(text: Settings.I.name);
  bool _hcDone = false;
  bool _motionDone = false;
  bool _notifDone = false;

  @override
  void initState() {
    super.initState();
    HealthService.I.checkStatus().then((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    _page.dispose();
    _name.dispose();
    super.dispose();
  }

  void _next() {
    FocusScope.of(context).unfocus();
    if (_i == 1) Settings.I.name = _name.text;
    if (_i < 2) {
      _page.nextPage(duration: const Duration(milliseconds: 380), curve: Curves.easeOutCubic);
    } else {
      HapticFeedback.heavyImpact();
      Settings.I.onboarded = true;
    }
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Scaffold(
      body: SafeArea(
        child: Column(
          children: [
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 14, 20, 0),
              child: Row(
                children: [
                  for (var k = 0; k < 3; k++)
                    Expanded(
                      child: Padding(
                        padding: const EdgeInsets.symmetric(horizontal: 3),
                        child: Transform(
                          transform: Matrix4.skewX(-0.5),
                          child: AnimatedContainer(
                            duration: const Duration(milliseconds: 300),
                            height: 6,
                            color: k <= _i ? c.volt : c.surface2,
                          ),
                        ),
                      ),
                    ),
                ],
              ),
            ),
            Expanded(
              child: PageView(
                controller: _page,
                physics: const NeverScrollableScrollPhysics(),
                onPageChanged: (i) => setState(() => _i = i),
                children: [_welcome(c), _you(c), _connect(c)],
              ),
            ),
            Padding(
              padding: const EdgeInsets.fromLTRB(20, 8, 20, 16),
              child: PunchButton(
                label: _i == 0 ? 'LET\'S GO' : (_i == 1 ? 'NEXT' : 'START CRUSHING IT'),
                icon: _i == 2 ? FF.bolt : null,
                height: 64,
                fontSize: 28,
                onTap: _next,
              ),
            ),
          ],
        ),
      ),
    );
  }

  Widget _welcome(FFColors c) {
    return Padding(
      padding: const EdgeInsets.all(24),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisAlignment: MainAxisAlignment.center,
        children: [
          Stack(
            alignment: Alignment.center,
            children: [
              Burst(colors: [c.volt, c.blaze, c.text], size: 220),
              Transform.rotate(
                angle: -0.08,
                child: Container(
                  width: 120,
                  height: 120,
                  decoration: ShapeDecoration(
                    color: c.volt,
                    shape: const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(30))),
                    shadows: [BoxShadow(color: c.volt.withValues(alpha: 0.5), blurRadius: 40)],
                  ),
                  child: Center(child: FFIcon(FF.foot, size: 76, color: c.onVolt)),
                ),
              ),
            ],
          ),
          const SizedBox(height: 18),
          Text('FIT\nFEET.', style: FFText.punch(110, color: c.text, height: 0.85)),
          const SizedBox(height: 14),
          Text(
            'Steps, runs, rides, heart rate, sleep. Every rep counts. Let\'s make them count loud.',
            style: FFText.body(18, color: c.muted, height: 1.35),
          ),
        ],
      ),
    );
  }

  Widget _you(FFColors c) {
    final s = Settings.I;
    return ListenableBuilder(
      listenable: s,
      builder: (context, _) => ListView(
        padding: const EdgeInsets.all(24),
        children: [
          Text('WHO\'S\nTRAINING?', style: FFText.punch(58, color: c.text, height: 0.9)),
          const SizedBox(height: 20),
          TextField(
            controller: _name,
            textCapitalization: TextCapitalization.words,
            style: FFText.body(18, color: c.text, weight: FontWeight.w600),
            decoration: const InputDecoration(labelText: 'Your name'),
          ),
          const SizedBox(height: 18),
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
          const SizedBox(height: 24),
          Text('DAILY STEP GOAL', style: FFText.label(14, color: c.muted)),
          const SizedBox(height: 10),
          Wrap(
            spacing: 8,
            runSpacing: 8,
            children: [
              for (final g in [6000, 8000, 10000, 12000, 15000, 20000])
                SlantChip(label: Fmt.int0(g), selected: s.stepGoal == g, onTap: () => s.stepGoal = g),
            ],
          ),
        ],
      ),
    );
  }

  Widget _connect(FFColors c) {
    final hc = HealthService.I;
    final hcAvailable = hc.status != HcStatus.unavailable;
    return ListView(
      padding: const EdgeInsets.all(24),
      children: [
        Text('POWER\nIT UP.', style: FFText.punch(58, color: c.text, height: 0.9)),
        const SizedBox(height: 8),
        Text('Allow what you want. You can change any of it later in Settings.',
            style: FFText.body(15, color: c.muted)),
        const SizedBox(height: 18),
        _Perm(
          icon: FF.pulse,
          color: c.red,
          title: 'WATCH & BAND DATA',
          text: hcAvailable
              ? 'Health Connect brings in steps, heart rate, sleep and more from Samsung, Fitbit, Xiaomi and other devices.'
              : 'Health Connect isn\'t available on this phone. Phone steps and GPS still work.',
          done: _hcDone || hc.status == HcStatus.connected,
          onTap: !hcAvailable
              ? null
              : () async {
                  if (hc.status == HcStatus.needsInstall) {
                    await hc.install();
                    await hc.checkStatus();
                  } else {
                    await hc.connect();
                  }
                  if (mounted) setState(() => _hcDone = hc.status == HcStatus.connected);
                },
        ),
        _Perm(
          icon: FF.steps,
          color: c.volt,
          title: 'PHONE STEP COUNTER',
          text: 'Counts steps with your phone\'s own sensor, even without a watch.',
          done: _motionDone,
          onTap: () async {
            final r = await Permission.activityRecognition.request();
            if (mounted) setState(() => _motionDone = r.isGranted);
          },
        ),
        _Perm(
          icon: FF.timer,
          color: c.blaze,
          title: 'REMINDERS',
          text: 'Water, step checks and workout calls. All off until you pick them in Settings.',
          done: _notifDone,
          onTap: () async {
            final ok = await Reminders.askPermission();
            if (mounted) setState(() => _notifDone = ok);
          },
        ),
      ],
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

class _Perm extends StatelessWidget {
  const _Perm({
    required this.icon,
    required this.color,
    required this.title,
    required this.text,
    required this.done,
    required this.onTap,
  });

  final String icon;
  final Color color;
  final String title;
  final String text;
  final bool done;
  final VoidCallback? onTap;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Padding(
      padding: const EdgeInsets.only(bottom: 10),
      child: SlashCard(
        accent: color,
        onTap: done ? null : onTap,
        child: Row(
          children: [
            FFIcon(icon, size: 30, color: color),
            const SizedBox(width: 14),
            Expanded(
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: FFText.label(15, color: c.text)),
                  const SizedBox(height: 2),
                  Text(text, style: FFText.body(13, color: c.muted)),
                ],
              ),
            ),
            const SizedBox(width: 8),
            done
                ? Icon(Icons.check_circle_rounded, color: c.voltText, size: 28)
                : Text(onTap == null ? '' : 'ALLOW', style: FFText.label(13, color: c.voltText)),
          ],
        ),
      ),
    );
  }
}
