import 'package:flutter/material.dart';

import '../../core/format.dart';
import '../../core/settings.dart';
import '../../services/app_state.dart';
import '../../services/awards.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';
import 'shell.dart';

class AwardsScreen extends StatefulWidget {
  const AwardsScreen({super.key});

  @override
  State<AwardsScreen> createState() => _AwardsScreenState();
}

class _AwardsScreenState extends State<AwardsScreen> {
  List<(String, String, String, DateTime?, String)> _records = [];

  @override
  void initState() {
    super.initState();
    _load();
    AppState.I.addListener(_load);
  }

  @override
  void dispose() {
    AppState.I.removeListener(_load);
    super.dispose();
  }

  Future<void> _load() async {
    if (AppState.I.syncing) return;
    final r = await Awards.records();
    if (mounted) setState(() => _records = r);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final a = AppState.I;
    final earned = Awards.earned();
    final got = Awards.all.where((x) => earned.containsKey(x.id)).length;
    return SafeArea(
      bottom: false,
      child: ListView(
        padding: const EdgeInsets.fromLTRB(16, 8, 16, 100),
        children: [
          Text('AWARDS', style: FFText.punch(42, color: c.text)),
          Text('Earned, never given.', style: FFText.body(14, color: c.muted)),
          const SizedBox(height: 14),
          if (Settings.I.on(Feature.streaks))
            SlashCard(
              color: c.blaze,
              cut: 26,
              child: Row(
                children: [
                  FFIcon(FF.flame, size: 54, color: Colors.white),
                  const SizedBox(width: 14),
                  Expanded(
                    child: Column(
                      crossAxisAlignment: CrossAxisAlignment.start,
                      children: [
                        Text('${a.streak} DAY STREAK', style: FFText.punch(34, color: Colors.white)),
                        Text(
                          a.streak == 0
                              ? 'Hit ${Fmt.int0(Settings.I.stepGoal)} steps today to start one.'
                              : 'Longest ever: ${a.bestStreak} days. Don\'t break the chain.',
                          style: FFText.body(13.5, color: Colors.white.withValues(alpha: 0.9)),
                        ),
                      ],
                    ),
                  ),
                ],
              ),
            ),
          SectionLabel(
            'BADGES',
            trailing: Text('$got / ${Awards.all.length}', style: FFText.label(13, color: c.voltText)),
          ),
          GridView.count(
            crossAxisCount: 3,
            shrinkWrap: true,
            physics: const NeverScrollableScrollPhysics(),
            mainAxisSpacing: 10,
            crossAxisSpacing: 10,
            childAspectRatio: 0.78,
            children: [
              for (final x in Awards.all)
                _Badge(award: x, at: Awards.earnedAt(x.id)),
            ],
          ),
          const SectionLabel('PERSONAL RECORDS'),
          if (_records.isEmpty)
            SlashCard(
              child: Text('Records show up after your first workouts and days.',
                  style: FFText.body(14, color: c.muted)),
            )
          else
            for (final (label, value, unit, day, icon) in _records)
              Padding(
                padding: const EdgeInsets.only(bottom: 8),
                child: SlashCard(
                  accent: c.volt,
                  child: Row(
                    children: [
                      FFIcon(icon, size: 28, color: c.voltText),
                      const SizedBox(width: 14),
                      Expanded(
                        child: Column(
                          crossAxisAlignment: CrossAxisAlignment.start,
                          children: [
                            Text(label, style: FFText.label(13, color: c.muted)),
                            if (day != null)
                              Text(Fmt.dayMonth(day), style: FFText.body(12, color: c.muted)),
                          ],
                        ),
                      ),
                      Column(
                        crossAxisAlignment: CrossAxisAlignment.end,
                        children: [
                          Text(value, style: FFText.punch(30, color: c.text)),
                          Text(unit, style: FFText.label(10, color: c.muted)),
                        ],
                      ),
                    ],
                  ),
                ),
              ),
        ],
      ),
    );
  }
}

class _Badge extends StatelessWidget {
  const _Badge({required this.award, required this.at});
  final Award award;
  final DateTime? at;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final got = at != null;
    final color = tierColor(c, award.tier);
    return SlashCard(
      padding: const EdgeInsets.fromLTRB(8, 12, 8, 8),
      color: got ? c.surface : c.surface.withValues(alpha: 0.5),
      onTap: () => showModalBottomSheet(
        context: context,
        builder: (_) => Padding(
          padding: const EdgeInsets.fromLTRB(24, 24, 24, 40),
          child: Column(
            mainAxisSize: MainAxisSize.min,
            children: [
              FFIcon(award.icon, size: 60, color: got ? color : c.muted),
              const SizedBox(height: 10),
              Text(award.title, style: FFText.punch(36, color: c.text)),
              Text(award.desc, style: FFText.body(15, color: c.muted)),
              const SizedBox(height: 8),
              Text(got ? 'EARNED ${Fmt.dayMonth(at!)} ${at!.year}' : 'LOCKED',
                  style: FFText.label(13, color: got ? color : c.muted)),
            ],
          ),
        ),
      ),
      child: Column(
        children: [
          Expanded(
            child: Center(
              child: Transform.rotate(
                angle: -0.1,
                child: Container(
                  width: 58,
                  height: 58,
                  decoration: ShapeDecoration(
                    color: got ? color : c.surface2,
                    shape: const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(16))),
                    shadows: got ? [BoxShadow(color: color.withValues(alpha: 0.4), blurRadius: 14)] : null,
                  ),
                  child: Center(
                    child: got
                        ? FFIcon(award.icon, size: 30, color: Colors.black)
                        : Icon(Icons.lock_rounded, size: 22, color: c.muted),
                  ),
                ),
              ),
            ),
          ),
          Text(
            award.title,
            textAlign: TextAlign.center,
            maxLines: 2,
            style: FFText.label(11.5, color: got ? c.text : c.muted, spacing: 0.6),
          ),
        ],
      ),
    );
  }
}
