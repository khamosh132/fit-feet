import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';

/// Phone sensors and the home-screen widget (Kotlin side: MainActivity.kt).
abstract final class Native {
  static const _ch = MethodChannel('fitfeet/native');
  static const _pressure = EventChannel('fitfeet/pressure');

  static Future<bool> hasStepCounter() async =>
      await _safe(() => _ch.invokeMethod<bool>('hasStepCounter')) ?? false;

  static Future<bool> hasBarometer() async => await _safe(() => _ch.invokeMethod<bool>('hasBarometer')) ?? false;

  /// Total steps since the phone was switched on, or null if unavailable.
  static Future<int?> readStepCounter() async {
    final v = await _safe(() => _ch.invokeMethod<num>('readStepCounter'));
    return v?.toInt();
  }

  /// Air pressure readings in hPa, about once a second.
  static Stream<double> pressure() =>
      _pressure.receiveBroadcastStream().map((e) => (e as num).toDouble());

  static Future<void> updateWidget(Map<String, Object?> data) async {
    await _safe(() => _ch.invokeMethod<bool>('updateWidget', data));
  }

  static Future<T?> _safe<T>(Future<T?> Function() f) async {
    try {
      return await f();
    } catch (e) {
      debugPrint('Native call failed: $e');
      return null;
    }
  }
}
