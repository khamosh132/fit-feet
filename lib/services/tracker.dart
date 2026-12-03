import 'dart:async';
import 'dart:math' as math;

import 'package:flutter/foundation.dart';
import 'package:geolocator/geolocator.dart';

import '../core/format.dart';
import '../core/settings.dart';
import '../data/db.dart';
import '../data/models.dart';
import 'heart_rate.dart';
import 'health_service.dart';
import 'native.dart';

enum TrackState { idle, active, paused }

/// Records a live workout: time, GPS route, pace, splits, heart rate and climb.
class Tracker extends ChangeNotifier {
  Tracker._();
  static final Tracker I = Tracker._();

  TrackState state = TrackState.idle;
  WorkoutType type = WorkoutType.run;
  DateTime? startedAt;
  Duration _banked = Duration.zero;
  DateTime? _resumedAt;

  final List<(double, double)> route = [];
  double distanceM = 0;
  double currentSpeed = 0;
  double? lastAccuracy;
  final List<int> splitsS = [];
  double _nextSplitAt = 0;
  int _lastSplitTotalS = 0;

  final List<(int, int)> hrSamples = [];
  int? hrNow;
  int hrMax = 0;
  bool usedStrap = false;

  /// Seconds spent in each heart-rate zone (index 0..5).
  final List<int> zoneSeconds = List.filled(6, 0);

  double elevGainM = 0;
  double? _baseAlt;
  double? _lastAlt;

  final List<GymSet> sets = [];

  final List<(DateTime, double)> _recent = [];
  Position? _lastPos;
  StreamSubscription<Position>? _gpsSub;
  StreamSubscription<double>? _pressSub;
  StreamSubscription<int>? _hrSub;
  Timer? _tick;

  bool get running => state != TrackState.idle;

  Duration get elapsed {
    if (_resumedAt == null) return _banked;
    return _banked + DateTime.now().difference(_resumedAt!);
  }

  double get avgSpeed => elapsed.inSeconds > 0 ? distanceM / elapsed.inSeconds : 0;
  int get floors => (elevGainM / 3).floor();

  int? get avgHr => hrSamples.isEmpty
      ? null
      : (hrSamples.fold<int>(0, (a, s) => a + s.$2) / hrSamples.length).round();

  int get zone => hrNow == null ? 0 : HrZone.of(hrNow!, Settings.I.maxHr);

  double get kcal => _kcalFor(type, avgSpeed, elapsed, Settings.I.weightKg);

  static double _kcalFor(WorkoutType t, double speed, Duration d, double kg) {
    final kmh = speed * 3.6;
    final met = switch (t) {
      WorkoutType.walk => kmh < 4 ? 3.0 : (kmh < 5.5 ? 3.8 : 4.8),
      WorkoutType.run => math.max(6.0, kmh * 1.0 + 0.3),
      WorkoutType.ride => kmh < 16 ? 6.0 : (kmh < 20 ? 8.0 : 10.0),
      WorkoutType.hike => 6.0,
      WorkoutType.gym => 5.0,
      WorkoutType.other => 4.5,
    };
    return met * kg * d.inSeconds / 3600;
  }

  /// Returns an error message, or null if the workout started.
  Future<String?> start(WorkoutType t) async {
    if (running) return null;
    final s = Settings.I;
    final gps = t.usesGps && s.on(Feature.gps);
    if (gps) {
      final err = await ensureLocation();
      if (err != null) return err;
    }
    _reset();
    type = t;
    startedAt = DateTime.now();
    _resumedAt = startedAt;
    state = TrackState.active;
    _nextSplitAt = Fmt.splitMeters;

    if (gps) {
      final settings = AndroidSettings(
        accuracy: LocationAccuracy.best,
        distanceFilter: 3,
        intervalDuration: const Duration(seconds: 1),
        foregroundNotificationConfig: ForegroundNotificationConfig(
          notificationTitle: 'Fit Feet: ${t.title} in progress',
          notificationText: 'Tracking your route. Keep pushing!',
          notificationChannelName: 'Workout tracking',
          notificationIcon: const AndroidResource(name: 'ic_stat_fitfeet', defType: 'drawable'),
          enableWakeLock: true,
          setOngoing: true,
        ),
      );
      _gpsSub = Geolocator.getPositionStream(locationSettings: settings).listen(_onPos, onError: (_) {});
    }

    if (s.on(Feature.floors) && t.usesGps && await Native.hasBarometer()) {
      _pressSub = Native.pressure().listen(_onPressure, onError: (_) {});
    }

    if (s.on(Feature.heartStrap)) {
      unawaited(HeartRate.I.connectSaved());
      _hrSub = HeartRate.I.bpmStream.listen((b) {
        hrNow = b;
        usedStrap = true;
      });
    }

    _tick = Timer.periodic(const Duration(seconds: 1), (_) => _onTick());
    notifyListeners();
    return null;
  }

  static Future<String?> ensureLocation() async {
    if (!await Geolocator.isLocationServiceEnabled()) {
      return 'Turn on Location (GPS) to track your route.';
    }
    var p = await Geolocator.checkPermission();
    if (p == LocationPermission.denied) p = await Geolocator.requestPermission();
    if (p == LocationPermission.denied || p == LocationPermission.deniedForever) {
      return 'Location permission is needed to track your route.';
    }
    return null;
  }

  void _reset() {
    route.clear();
    distanceM = 0;
    currentSpeed = 0;
    splitsS.clear();
    _lastSplitTotalS = 0;
    hrSamples.clear();
    hrNow = null;
    hrMax = 0;
    usedStrap = false;
    for (var i = 0; i < zoneSeconds.length; i++) {
      zoneSeconds[i] = 0;
    }
    elevGainM = 0;
    _baseAlt = null;
    _lastAlt = null;
    sets.clear();
    _recent.clear();
    _lastPos = null;
    _banked = Duration.zero;
  }

  void _onTick() {
    if (state != TrackState.active) return;
    final live = HeartRate.I.liveBpm;
    if (live != null) {
      hrNow = live;
      final t = elapsed.inSeconds;
      if (hrSamples.isEmpty || t - hrSamples.last.$1 >= 5) hrSamples.add((t, live));
      hrMax = math.max(hrMax, live);
      zoneSeconds[zone]++;
    } else {
      hrNow = null;
    }
    // Speed falls to zero if no GPS movement for a while.
    if (_recent.isNotEmpty && DateTime.now().difference(_recent.last.$1).inSeconds > 8) currentSpeed = 0;
    notifyListeners();
  }

  void _onPos(Position p) {
    if (state != TrackState.active) return;
    lastAccuracy = p.accuracy;
    if (p.accuracy > 30) return; // too fuzzy to trust
    final prev = _lastPos;
    if (prev != null) {
      final d = Geolocator.distanceBetween(prev.latitude, prev.longitude, p.latitude, p.longitude);
      final dt = p.timestamp.difference(prev.timestamp).inMilliseconds / 1000;
      final maxSpeed = type == WorkoutType.ride ? 25.0 : 12.0;
      if (dt > 0 && d / dt > maxSpeed) return; // GPS jump
      if (d < 2) return; // standing still, avoid drifting distance
      distanceM += d;
      _recent.add((DateTime.now(), distanceM));
      _recent.removeWhere((e) => DateTime.now().difference(e.$1).inSeconds > 20);
      if (_recent.length >= 2) {
        final span = _recent.last.$1.difference(_recent.first.$1).inMilliseconds / 1000;
        if (span > 0) currentSpeed = (_recent.last.$2 - _recent.first.$2) / span;
      }
      while (distanceM >= _nextSplitAt) {
        final total = elapsed.inSeconds;
        splitsS.add(total - _lastSplitTotalS);
        _lastSplitTotalS = total;
        _nextSplitAt += Fmt.splitMeters;
      }
    }
    _lastPos = p;
    route.add((p.latitude, p.longitude));
    if (_pressSub == null && p.altitudeAccuracy > 0 && p.altitudeAccuracy < 10) {
      _addAltitude(p.altitude);
    }
    notifyListeners();
  }

  void _onPressure(double hPa) {
    if (state != TrackState.active) return;
    final alt = 44330 * (1 - math.pow(hPa / 1013.25, 1 / 5.255).toDouble());
    _addAltitude(alt);
  }

  // Counts climbing only, with a small dead band so sensor noise is ignored.
  void _addAltitude(double alt) {
    if (_baseAlt == null) {
      _baseAlt = alt;
      _lastAlt = alt;
      return;
    }
    final smooth = _lastAlt! * 0.8 + alt * 0.2;
    _lastAlt = smooth;
    if (smooth - _baseAlt! > 1.0) {
      elevGainM += smooth - _baseAlt!;
      _baseAlt = smooth;
    } else if (smooth < _baseAlt!) {
      _baseAlt = smooth;
    }
  }

  void pause() {
    if (state != TrackState.active) return;
    _banked = elapsed;
    _resumedAt = null;
    state = TrackState.paused;
    _lastPos = null; // don't join the route across the pause
    _recent.clear();
    currentSpeed = 0;
    notifyListeners();
  }

  void resume() {
    if (state != TrackState.paused) return;
    _resumedAt = DateTime.now();
    state = TrackState.active;
    notifyListeners();
  }

  void addSet(GymSet s) {
    sets.add(s);
    notifyListeners();
  }

  void removeSet(int i) {
    if (i >= 0 && i < sets.length) sets.removeAt(i);
    notifyListeners();
  }

  Future<void> _stopStreams() async {
    _tick?.cancel();
    _tick = null;
    await _gpsSub?.cancel();
    _gpsSub = null;
    await _pressSub?.cancel();
    _pressSub = null;
    await _hrSub?.cancel();
    _hrSub = null;
  }

  /// Ends and saves the workout. Returns null if it was too short to keep.
  Future<Workout?> finish() async {
    if (!running) return null;
    final dur = elapsed;
    await _stopStreams();
    final start = startedAt ?? DateTime.now().subtract(dur);
    final w = Workout(
      type: type,
      start: start,
      end: DateTime.now(),
      durationS: dur.inSeconds,
      distanceM: distanceM,
      kcal: kcal,
      avgHr: avgHr,
      maxHr: hrMax > 0 ? hrMax : null,
      elevGainM: elevGainM,
      route: List.of(route),
      splitsS: List.of(splitsS),
      hr: List.of(hrSamples),
      sets: List.of(sets),
      usedStrap: usedStrap,
    );
    state = TrackState.idle;
    _resumedAt = null;
    notifyListeners();
    if (dur.inSeconds < 20 && sets.isEmpty) return null;
    await DB.I.saveWorkout(w);
    unawaited(HealthService.I.writeWorkout(w));
    return w;
  }

  Future<void> discard() async {
    await _stopStreams();
    state = TrackState.idle;
    _resumedAt = null;
    _reset();
    notifyListeners();
  }
}
