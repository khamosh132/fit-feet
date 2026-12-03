import 'settings.dart';

/// Number and unit formatting, following the km/miles and kg/lb setting.
abstract final class Fmt {
  static String int0(num v) {
    final s = v.round().abs().toString();
    final b = StringBuffer();
    for (var i = 0; i < s.length; i++) {
      if (i > 0 && (s.length - i) % 3 == 0) b.write(',');
      b.write(s[i]);
    }
    return (v < 0 ? '-' : '') + b.toString();
  }

  static String dec(num v, [int places = 1]) => v.toStringAsFixed(places);

  static bool get metric => Settings.I.metric;

  // Distance
  static double distValue(double meters) => metric ? meters / 1000 : meters / 1609.344;
  static String get distUnit => metric ? 'KM' : 'MI';
  static String dist(double meters, {int places = 2}) => dec(distValue(meters), places);
  static double get splitMeters => metric ? 1000 : 1609.344;

  // Pace (time per km / mile), from meters per second.
  static String pace(double metersPerSecond) {
    if (metersPerSecond < 0.3) return "--'--\"";
    final secPerUnit = splitMeters / metersPerSecond;
    if (secPerUnit > 60 * 60) return "--'--\"";
    final m = secPerUnit ~/ 60;
    final s = (secPerUnit % 60).round();
    return "$m'${s.toString().padLeft(2, '0')}\"";
  }

  static String get paceUnit => metric ? '/KM' : '/MI';

  static String speed(double metersPerSecond) =>
      dec(metric ? metersPerSecond * 3.6 : metersPerSecond * 2.236936, 1);
  static String get speedUnit => metric ? 'KM/H' : 'MPH';

  // Weight
  static double weightValue(double kg) => metric ? kg : kg * 2.20462;
  static double weightToKg(double v) => metric ? v : v / 2.20462;
  static String get weightUnit => metric ? 'KG' : 'LB';
  static String weight(double kg) => dec(weightValue(kg), 1);

  // Elevation
  static String elev(double meters) => metric ? '${meters.round()} M' : '${(meters * 3.28084).round()} FT';

  // Water
  static String water(int ml) => ml >= 1000 ? '${dec(ml / 1000, 1)} L' : '$ml ML';

  // Time
  static String clock(Duration d) {
    final h = d.inHours;
    final m = d.inMinutes % 60;
    final s = d.inSeconds % 60;
    String two(int v) => v.toString().padLeft(2, '0');
    return h > 0 ? '$h:${two(m)}:${two(s)}' : '${two(m)}:${two(s)}';
  }

  static String hm(int minutes) {
    if (minutes < 60) return '${minutes}m';
    return '${minutes ~/ 60}h ${(minutes % 60).toString().padLeft(2, '0')}m';
  }

  static const _months = ['JAN', 'FEB', 'MAR', 'APR', 'MAY', 'JUN', 'JUL', 'AUG', 'SEP', 'OCT', 'NOV', 'DEC'];
  static const _days = ['MON', 'TUE', 'WED', 'THU', 'FRI', 'SAT', 'SUN'];

  static String weekday(DateTime d) => _days[d.weekday - 1];
  static String dayMonth(DateTime d) => '${d.day} ${_months[d.month - 1]}';
  static String fullDate(DateTime d) => '${weekday(d)}, ${dayMonth(d)} ${d.year}';
  static String time(DateTime d) {
    final h = d.hour % 12 == 0 ? 12 : d.hour % 12;
    return '$h:${d.minute.toString().padLeft(2, '0')} ${d.hour < 12 ? 'AM' : 'PM'}';
  }

  static String ago(DateTime d) {
    final diff = DateTime.now().difference(d);
    if (diff.inMinutes < 1) return 'just now';
    if (diff.inMinutes < 60) return '${diff.inMinutes} min ago';
    if (diff.inHours < 24) return '${diff.inHours} h ago';
    if (diff.inDays == 1) return 'yesterday';
    return '${diff.inDays} days ago';
  }
}

/// Date key like 2026-12-03, used for daily records.
String dayKey(DateTime d) =>
    '${d.year}-${d.month.toString().padLeft(2, '0')}-${d.day.toString().padLeft(2, '0')}';

DateTime startOfDay(DateTime d) => DateTime(d.year, d.month, d.day);

DateTime parseDayKey(String k) {
  final p = k.split('-');
  return DateTime(int.parse(p[0]), int.parse(p[1]), int.parse(p[2]));
}
