import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:permission_handler/permission_handler.dart';

import '../core/settings.dart';

class StrapDevice {
  StrapDevice(this.name, this.address, this.rssi);
  final String name;
  final String address;
  int rssi;
}

enum StrapState { off, scanning, connecting, connected, reconnecting }

/// Live heart rate from a Bluetooth strap (Kotlin side: HeartRateStrap.kt).
class HeartRate extends ChangeNotifier {
  HeartRate._() {
    _events.receiveBroadcastStream().listen(_onEvent, onError: (_) {});
  }

  static final HeartRate I = HeartRate._();

  static const _ch = MethodChannel('fitfeet/native');
  static const _events = EventChannel('fitfeet/heartrate');

  StrapState state = StrapState.off;
  int? bpm;
  int? battery;
  DateTime? lastBeat;
  final Map<String, StrapDevice> found = {};
  final _bpmCtrl = StreamController<int>.broadcast();

  Stream<int> get bpmStream => _bpmCtrl.stream;

  bool get connected => state == StrapState.connected && bpm != null;

  /// Heart rate is only "live" if a reading came in the last 5 seconds.
  int? get liveBpm =>
      lastBeat != null && DateTime.now().difference(lastBeat!).inSeconds < 5 ? bpm : null;

  void _onEvent(dynamic e) {
    if (e is! Map) return;
    switch (e['type']) {
      case 'device':
        final a = e['address'] as String;
        found[a] = StrapDevice(e['name'] as String? ?? 'Heart-rate sensor', a, (e['rssi'] as num?)?.toInt() ?? -100);
      case 'scanStopped':
      case 'scanError':
        if (state == StrapState.scanning) state = StrapState.off;
      case 'state':
        state = switch (e['state']) {
          'connecting' => StrapState.connecting,
          'connected' => StrapState.connected,
          'reconnecting' => StrapState.reconnecting,
          _ => StrapState.off,
        };
        if (state == StrapState.off) bpm = null;
      case 'hr':
        bpm = (e['bpm'] as num).toInt();
        lastBeat = DateTime.now();
        state = StrapState.connected;
        _bpmCtrl.add(bpm!);
      case 'battery':
        battery = (e['level'] as num).toInt();
    }
    notifyListeners();
  }

  Future<bool> _permissions() async {
    final res = await [
      Permission.bluetoothScan,
      Permission.bluetoothConnect,
      Permission.locationWhenInUse,
    ].request();
    final scan = res[Permission.bluetoothScan]?.isGranted ?? false;
    final connect = res[Permission.bluetoothConnect]?.isGranted ?? false;
    return scan && connect;
  }

  Future<bool> isEnabled() async {
    try {
      return await _ch.invokeMethod<bool>('hrIsEnabled') ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Returns an error message, or null when scanning started.
  Future<String?> scan() async {
    if (!await _permissions()) return 'Bluetooth permission is needed to find your strap.';
    if (!await isEnabled()) return 'Turn on Bluetooth first.';
    found.clear();
    try {
      final ok = await _ch.invokeMethod<bool>('hrStartScan') ?? false;
      if (!ok) return 'Could not start scanning.';
    } catch (_) {
      return 'Bluetooth is not available on this phone.';
    }
    state = StrapState.scanning;
    notifyListeners();
    return null;
  }

  Future<void> stopScan() async {
    try {
      await _ch.invokeMethod('hrStopScan');
    } catch (_) {}
    if (state == StrapState.scanning) state = StrapState.off;
    notifyListeners();
  }

  Future<bool> connect(String address, String name) async {
    if (!await _permissions()) return false;
    Settings.I.saveStrap(address, name);
    try {
      return await _ch.invokeMethod<bool>('hrConnect', {'address': address}) ?? false;
    } catch (_) {
      return false;
    }
  }

  /// Connects to the saved strap if there is one and it is not connected yet.
  Future<void> connectSaved() async {
    final a = Settings.I.strapAddress;
    if (a == null || state == StrapState.connected || state == StrapState.connecting) return;
    if (!await isEnabled()) return;
    await connect(a, Settings.I.strapName ?? 'Heart-rate strap');
  }

  Future<void> disconnect() async {
    try {
      await _ch.invokeMethod('hrDisconnect');
    } catch (_) {}
    state = StrapState.off;
    bpm = null;
    notifyListeners();
  }

  Future<void> forget() async {
    await disconnect();
    Settings.I.saveStrap(null, null);
  }
}

/// Heart-rate zones as a share of max heart rate.
class HrZone {
  const HrZone(this.n, this.name, this.from);
  final int n;
  final String name;
  final double from;

  static const zones = [
    HrZone(1, 'WARM UP', 0.5),
    HrZone(2, 'EASY', 0.6),
    HrZone(3, 'AEROBIC', 0.7),
    HrZone(4, 'THRESHOLD', 0.8),
    HrZone(5, 'MAX EFFORT', 0.9),
  ];

  /// 0 = below zone 1.
  static int of(int bpm, int maxHr) {
    final f = bpm / maxHr;
    var z = 0;
    for (final zone in zones) {
      if (f >= zone.from) z = zone.n;
    }
    return z;
  }
}
