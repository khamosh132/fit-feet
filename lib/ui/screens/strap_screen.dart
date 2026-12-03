import 'package:flutter/material.dart';

import '../../core/settings.dart';
import '../../services/heart_rate.dart';
import '../ff_icons.dart';
import '../theme.dart';
import '../widgets.dart';

/// Find and pair a Bluetooth heart-rate strap or armband.
class StrapScreen extends StatefulWidget {
  const StrapScreen({super.key});

  @override
  State<StrapScreen> createState() => _StrapScreenState();
}

class _StrapScreenState extends State<StrapScreen> {
  String? _error;

  @override
  void initState() {
    super.initState();
    if (Settings.I.strapAddress == null) _scan();
  }

  @override
  void dispose() {
    HeartRate.I.stopScan();
    super.dispose();
  }

  Future<void> _scan() async {
    final err = await HeartRate.I.scan();
    if (mounted) setState(() => _error = err);
  }

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Scaffold(
      appBar: AppBar(title: const Text('HEART-RATE STRAP')),
      body: ListenableBuilder(
        listenable: Listenable.merge([HeartRate.I, Settings.I]),
        builder: (context, _) {
          final hr = HeartRate.I;
          final s = Settings.I;
          final devices = hr.found.values.toList()..sort((a, b) => b.rssi.compareTo(a.rssi));
          return ListView(
            padding: const EdgeInsets.fromLTRB(16, 0, 16, 32),
            children: [
              SlashCard(
                cut: 26,
                child: Column(
                  children: [
                    const SizedBox(height: 6),
                    BeatingHeart(bpm: hr.liveBpm, size: 70),
                    const SizedBox(height: 10),
                    Text(hr.liveBpm?.toString() ?? '--', style: FFText.punch(80, color: c.text)),
                    Text('BPM', style: FFText.label(14, color: c.muted)),
                    const SizedBox(height: 8),
                    Text(
                      switch (hr.state) {
                        StrapState.connected => 'Connected to ${s.strapName ?? 'strap'}'
                            '${hr.battery != null ? ' · battery ${hr.battery}%' : ''}',
                        StrapState.connecting => 'Connecting…',
                        StrapState.reconnecting => 'Signal lost, reconnecting…',
                        StrapState.scanning => 'Looking for straps… wear it so it wakes up',
                        StrapState.off => s.strapAddress == null ? 'No strap paired' : '${s.strapName} not connected',
                      },
                      textAlign: TextAlign.center,
                      style: FFText.body(14, color: c.muted),
                    ),
                  ],
                ),
              ),
              if (_error != null) ...[
                const SizedBox(height: 10),
                SlashCard(color: c.red.withValues(alpha: 0.15), child: Text(_error!, style: FFText.body(14, color: c.red))),
              ],
              if (s.strapAddress != null) ...[
                const SizedBox(height: 12),
                Row(
                  children: [
                    Expanded(
                      child: PunchButton(
                        label: hr.state == StrapState.connected ? 'CONNECTED' : 'CONNECT',
                        height: 50,
                        fontSize: 20,
                        onTap: hr.state == StrapState.connected ? null : () => hr.connectSaved(),
                      ),
                    ),
                    const SizedBox(width: 10),
                    Expanded(
                      child: PunchButton(
                        label: 'FORGET',
                        height: 50,
                        fontSize: 20,
                        color: c.surface2,
                        textColor: c.text,
                        onTap: () => hr.forget(),
                      ),
                    ),
                  ],
                ),
              ],
              SectionLabel(
                'NEARBY STRAPS',
                trailing: hr.state == StrapState.scanning
                    ? SizedBox(width: 16, height: 16, child: CircularProgressIndicator(strokeWidth: 2, color: c.volt))
                    : TextButton(onPressed: _scan, child: Text('SCAN', style: FFText.label(14, color: c.voltText))),
              ),
              if (devices.isEmpty)
                Text(
                  'Put the strap on (most only switch on when they touch skin), then tap SCAN. '
                  'Works with Polar, Wahoo, Garmin HRM, Coospo, Magene and other Bluetooth heart-rate sensors.',
                  style: FFText.body(14, color: c.muted),
                ),
              for (final d in devices)
                Padding(
                  padding: const EdgeInsets.only(bottom: 8),
                  child: SlashCard(
                    onTap: () async {
                      await hr.connect(d.address, d.name);
                    },
                    child: Row(
                      children: [
                        FFIcon(FF.bluetooth, size: 24, color: c.voltText),
                        const SizedBox(width: 12),
                        Expanded(
                          child: Column(
                            crossAxisAlignment: CrossAxisAlignment.start,
                            children: [
                              Text(d.name, style: FFText.body(16, color: c.text, weight: FontWeight.w700)),
                              Text(d.address, style: FFText.body(12, color: c.muted)),
                            ],
                          ),
                        ),
                        _Signal(rssi: d.rssi),
                      ],
                    ),
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}

class _Signal extends StatelessWidget {
  const _Signal({required this.rssi});
  final int rssi;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final bars = rssi > -60 ? 4 : rssi > -70 ? 3 : rssi > -80 ? 2 : 1;
    return Row(
      crossAxisAlignment: CrossAxisAlignment.end,
      children: [
        for (var i = 1; i <= 4; i++)
          Container(
            width: 4,
            height: 6.0 + i * 4,
            margin: const EdgeInsets.only(left: 2),
            color: i <= bars ? c.volt : c.surface2,
          ),
      ],
    );
  }
}
