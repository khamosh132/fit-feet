import 'dart:math' as math;

import 'package:flutter/material.dart';

import 'ff_icon_data.dart';

/// Names of the custom Fit Feet icons (drawn in design/icons.py).
abstract final class FF {
  static const foot = 'foot';
  static const steps = 'steps';
  static const flame = 'flame';
  static const bolt = 'bolt';
  static const heart = 'heart';
  static const pulse = 'pulse';
  static const drop = 'drop';
  static const moon = 'moon';
  static const scale = 'scale';
  static const stairs = 'stairs';
  static const route = 'route';
  static const trophy = 'trophy';
  static const timer = 'timer';
  static const run = 'run';
  static const walk = 'walk';
  static const bike = 'bike';
  static const mountain = 'mountain';
  static const dumbbell = 'dumbbell';
  static const lungs = 'lungs';
  static const thermo = 'thermo';
  static const gauge = 'gauge';
  static const blood = 'blood';
  static const o2 = 'o2';
  static const chart = 'chart';
  static const crown = 'crown';
  static const bluetooth = 'bluetooth';
  static const plus = 'plus';
  static const play = 'play';
  static const pause = 'pause';
  static const stop = 'stop';
  static const share = 'share';
  static const target = 'target';
}

/// A chunky, slightly slanted icon from the Fit Feet set.
class FFIcon extends StatelessWidget {
  const FFIcon(this.name, {super.key, this.size = 24, this.color, this.slant = true});

  final String name;
  final double size;
  final Color? color;
  final bool slant;

  @override
  Widget build(BuildContext context) {
    final c = color ?? IconTheme.of(context).color ?? Colors.white;
    return SizedBox(
      width: size,
      height: size,
      child: CustomPaint(painter: _FFIconPainter(name, c, slant)),
    );
  }
}

class _FFIconPainter extends CustomPainter {
  _FFIconPainter(this.name, this.color, this.slant);

  final String name;
  final Color color;
  final bool slant;

  static final Map<String, List<(String, Path, double)>> _cache = {};

  static List<(String, Path, double)> _layers(String name) {
    return _cache.putIfAbsent(name, () {
      final data = ffIconData[name] ?? const [];
      return [
        for (final (kind, d, w) in data) (kind, parseSvgPath(d, evenOdd: kind == 'e'), w),
      ];
    });
  }

  @override
  void paint(Canvas canvas, Size size) {
    final s = size.width / 24;
    canvas.save();
    canvas.scale(s, s);
    if (slant) {
      // A slight forward lean: everything in this app is moving.
      canvas.translate(1.4, 0);
      canvas.transform((Matrix4.identity()..setEntry(0, 1, -0.14)).storage);
    }
    for (final (kind, path, width) in _layers(name)) {
      final paint = Paint()
        ..color = color
        ..isAntiAlias = true;
      if (kind == 's') {
        paint
          ..style = PaintingStyle.stroke
          ..strokeWidth = width
          ..strokeCap = StrokeCap.round
          ..strokeJoin = StrokeJoin.round;
      } else {
        paint.style = PaintingStyle.fill;
      }
      canvas.drawPath(path, paint);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_FFIconPainter old) =>
      old.name != name || old.color != color || old.slant != slant;
}

/// A small SVG path-data parser (M L H V C Q A Z, absolute and relative).
Path parseSvgPath(String d, {bool evenOdd = false}) {
  final path = Path();
  if (evenOdd) path.fillType = PathFillType.evenOdd;
  final tokens = RegExp(r'[MmLlHhVvCcQqAaZz]|-?\d*\.?\d+(?:[eE][-+]?\d+)?')
      .allMatches(d)
      .map((m) => m.group(0)!)
      .toList();
  var i = 0;
  var cmd = 'M';
  double x = 0, y = 0, sx = 0, sy = 0;

  bool isCmd(String t) => RegExp(r'^[A-Za-z]$').hasMatch(t);
  double n() => double.parse(tokens[i++]);

  while (i < tokens.length) {
    if (isCmd(tokens[i])) {
      cmd = tokens[i++];
    }
    final rel = cmd == cmd.toLowerCase();
    switch (cmd.toUpperCase()) {
      case 'M':
        var nx = n(), ny = n();
        if (rel) {
          nx += x;
          ny += y;
        }
        path.moveTo(nx, ny);
        x = sx = nx;
        y = sy = ny;
        cmd = rel ? 'l' : 'L';
      case 'L':
        var nx = n(), ny = n();
        if (rel) {
          nx += x;
          ny += y;
        }
        path.lineTo(nx, ny);
        x = nx;
        y = ny;
      case 'H':
        var nx = n();
        if (rel) nx += x;
        path.lineTo(nx, y);
        x = nx;
      case 'V':
        var ny = n();
        if (rel) ny += y;
        path.lineTo(x, ny);
        y = ny;
      case 'C':
        var x1 = n(), y1 = n(), x2 = n(), y2 = n(), nx = n(), ny = n();
        if (rel) {
          x1 += x;
          y1 += y;
          x2 += x;
          y2 += y;
          nx += x;
          ny += y;
        }
        path.cubicTo(x1, y1, x2, y2, nx, ny);
        x = nx;
        y = ny;
      case 'Q':
        var x1 = n(), y1 = n(), nx = n(), ny = n();
        if (rel) {
          x1 += x;
          y1 += y;
          nx += x;
          ny += y;
        }
        path.quadraticBezierTo(x1, y1, nx, ny);
        x = nx;
        y = ny;
      case 'A':
        final rx = n(), ry = n(), rot = n(), large = n(), sweep = n();
        var nx = n(), ny = n();
        if (rel) {
          nx += x;
          ny += y;
        }
        path.arcToPoint(
          Offset(nx, ny),
          radius: Radius.elliptical(rx, ry),
          rotation: rot,
          largeArc: large != 0,
          clockwise: sweep != 0,
        );
        x = nx;
        y = ny;
      case 'Z':
        path.close();
        x = sx;
        y = sy;
        if (i < tokens.length && !isCmd(tokens[i])) i++;
      default:
        i++;
    }
  }
  return path;
}

/// Degrees to radians.
double rad(double deg) => deg * math.pi / 180;
