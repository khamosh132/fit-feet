import 'dart:math' as math;

import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

import 'ff_icons.dart';
import 'theme.dart';

/// Card with chopped corners: the basic building block of the Fit Feet look.
class SlashCard extends StatelessWidget {
  const SlashCard({
    super.key,
    required this.child,
    this.padding = const EdgeInsets.all(16),
    this.color,
    this.accent,
    this.onTap,
    this.cut = 16,
    this.border = false,
  });

  final Widget child;
  final EdgeInsets padding;
  final Color? color;

  /// A thin slanted stripe on the left in this colour.
  final Color? accent;
  final VoidCallback? onTap;
  final double cut;
  final bool border;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final shape = BeveledRectangleBorder(
      borderRadius: BorderRadius.only(
        topRight: Radius.circular(cut),
        bottomLeft: Radius.circular(cut),
        topLeft: const Radius.circular(3),
        bottomRight: const Radius.circular(3),
      ),
      side: border ? BorderSide(color: c.line, width: 1) : BorderSide.none,
    );
    Widget content = Padding(padding: padding, child: child);
    if (accent != null) {
      content = Stack(
        children: [
          Positioned(
            left: 0,
            top: 14,
            bottom: 14,
            child: Transform(
              transform: Matrix4.skewX(-0.25),
              child: Container(width: 4, color: accent),
            ),
          ),
          content,
        ],
      );
    }
    return Material(
      color: color ?? c.surface,
      shape: shape,
      clipBehavior: Clip.antiAlias,
      child: InkWell(
        onTap: onTap == null
            ? null
            : () {
                HapticFeedback.selectionClick();
                onTap!();
              },
        child: content,
      ),
    );
  }
}

/// The big slanted call-to-action button.
class PunchButton extends StatelessWidget {
  const PunchButton({
    super.key,
    required this.label,
    required this.onTap,
    this.icon,
    this.color,
    this.textColor,
    this.height = 58,
    this.expand = true,
    this.fontSize = 24,
  });

  final String label;
  final VoidCallback? onTap;
  final String? icon;
  final Color? color;
  final Color? textColor;
  final double height;
  final bool expand;
  final double fontSize;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final bg = onTap == null ? c.surface2 : (color ?? c.volt);
    final fg = onTap == null ? c.muted : (textColor ?? c.onVolt);
    final inner = Row(
      mainAxisSize: expand ? MainAxisSize.max : MainAxisSize.min,
      mainAxisAlignment: MainAxisAlignment.center,
      children: [
        if (icon != null) ...[
          FFIcon(icon!, size: fontSize * 0.95, color: fg),
          const SizedBox(width: 10),
        ],
        Text(label, style: FFText.punch(fontSize, color: fg)),
      ],
    );
    return GestureDetector(
      onTap: onTap == null
          ? null
          : () {
              HapticFeedback.mediumImpact();
              onTap!();
            },
      child: Transform(
        alignment: Alignment.center,
        transform: Matrix4.skewX(-0.18),
        child: Container(
          height: height,
          padding: const EdgeInsets.symmetric(horizontal: 22),
          decoration: BoxDecoration(
            color: bg,
            borderRadius: BorderRadius.circular(6),
            boxShadow: onTap == null
                ? null
                : [BoxShadow(color: bg.withValues(alpha: 0.35), blurRadius: 18, offset: const Offset(0, 6))],
          ),
          child: Transform(
            alignment: Alignment.center,
            transform: Matrix4.skewX(0.18),
            child: inner,
          ),
        ),
      ),
    );
  }
}

/// Small slanted pill used for chips and tabs.
class SlantChip extends StatelessWidget {
  const SlantChip({super.key, required this.label, required this.selected, required this.onTap, this.icon});

  final String label;
  final bool selected;
  final VoidCallback onTap;
  final String? icon;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    final fg = selected ? c.onVolt : c.text;
    return GestureDetector(
      onTap: () {
        HapticFeedback.selectionClick();
        onTap();
      },
      child: Transform(
        transform: Matrix4.skewX(-0.2),
        alignment: Alignment.center,
        child: AnimatedContainer(
          duration: const Duration(milliseconds: 180),
          padding: const EdgeInsets.symmetric(horizontal: 14, vertical: 8),
          decoration: BoxDecoration(
            color: selected ? c.volt : c.surface2,
            borderRadius: BorderRadius.circular(4),
          ),
          child: Transform(
            transform: Matrix4.skewX(0.2),
            alignment: Alignment.center,
            child: Row(
              mainAxisSize: MainAxisSize.min,
              children: [
                if (icon != null) ...[FFIcon(icon!, size: 15, color: fg), const SizedBox(width: 6)],
                Text(label, style: FFText.label(14, color: fg)),
              ],
            ),
          ),
        ),
      ),
    );
  }
}

/// Animated number that counts up quickly when it changes.
class CountUp extends StatelessWidget {
  const CountUp({
    super.key,
    required this.value,
    required this.style,
    this.format,
    this.duration = const Duration(milliseconds: 900),
  });

  final double value;
  final TextStyle style;
  final String Function(double v)? format;
  final Duration duration;

  @override
  Widget build(BuildContext context) {
    return TweenAnimationBuilder<double>(
      tween: Tween(begin: 0, end: value),
      duration: duration,
      curve: Curves.easeOutExpo,
      builder: (context, v, _) => Text(format?.call(v) ?? v.round().toString(), style: style),
    );
  }
}

/// Segmented progress ring. Goes round a second time in orange when you beat the goal.
class EnergyRing extends StatelessWidget {
  const EnergyRing({
    super.key,
    required this.progress,
    required this.color,
    this.size = 220,
    this.stroke = 18,
    this.child,
    this.segments = 40,
  });

  final double progress;
  final Color color;
  final double size;
  final double stroke;
  final Widget? child;
  final int segments;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return SizedBox(
      width: size,
      height: size,
      child: TweenAnimationBuilder<double>(
        tween: Tween(begin: 0, end: progress.isFinite ? progress : 0),
        duration: const Duration(milliseconds: 1200),
        curve: Curves.easeOutCubic,
        builder: (context, p, ch) => CustomPaint(
          painter: _RingPainter(p, color, c.blaze, c.surface2, stroke, segments),
          child: Center(child: ch),
        ),
        child: child,
      ),
    );
  }
}

class _RingPainter extends CustomPainter {
  _RingPainter(this.p, this.color, this.over, this.track, this.stroke, this.segments);

  final double p;
  final Color color;
  final Color over;
  final Color track;
  final double stroke;
  final int segments;

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final r = (size.shortestSide - stroke) / 2;
    final rect = Rect.fromCircle(center: center, radius: r);
    final seg = 2 * math.pi / segments;
    final gap = segments > 1 ? seg * 0.22 : 0.0;
    final paint = Paint()
      ..style = PaintingStyle.stroke
      ..strokeWidth = stroke
      ..strokeCap = StrokeCap.butt;

    final first = p.clamp(0.0, 1.0);
    final second = (p - 1).clamp(0.0, 1.0);
    for (var i = 0; i < segments; i++) {
      final start = -math.pi / 2 + i * seg;
      final f = (i + 1) / segments;
      final lit = f <= first + 1e-9 || (i / segments) < first;
      final lit2 = (i / segments) < second;
      paint.color = lit2 ? over : (lit ? color : track);
      canvas.drawArc(rect, start + gap / 2, seg - gap, false, paint);
    }
    // Glowing tip at the end of the progress.
    if (first > 0) {
      final tipP = second > 0 ? second : first;
      final a = -math.pi / 2 + 2 * math.pi * tipP;
      final tip = center + Offset(math.cos(a), math.sin(a)) * r;
      final glow = Paint()
        ..color = (second > 0 ? over : color).withValues(alpha: 0.55)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 10);
      canvas.drawCircle(tip, stroke * 0.8, glow);
      canvas.drawCircle(tip, stroke * 0.42, Paint()..color = Colors.white);
    }
  }

  @override
  bool shouldRepaint(_RingPainter o) => o.p != p || o.color != color || o.track != track;
}

/// Uppercase section label with a slash in front.
class SectionLabel extends StatelessWidget {
  const SectionLabel(this.text, {super.key, this.trailing});
  final String text;
  final Widget? trailing;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Padding(
      padding: const EdgeInsets.fromLTRB(4, 22, 4, 10),
      child: Row(
        children: [
          Transform(
            transform: Matrix4.skewX(-0.35),
            child: Container(width: 5, height: 16, color: c.volt),
          ),
          const SizedBox(width: 10),
          Expanded(child: Text(text, style: FFText.label(15, color: c.text, spacing: 2))),
          if (trailing != null) trailing!,
        ],
      ),
    );
  }
}

/// Small metric tile: icon, big number, unit, label.
class StatTile extends StatelessWidget {
  const StatTile({
    super.key,
    required this.icon,
    required this.color,
    required this.value,
    required this.label,
    this.unit,
    this.progress,
    this.onTap,
    this.footer,
  });

  final String icon;
  final Color color;
  final String value;
  final String label;
  final String? unit;
  final double? progress;
  final VoidCallback? onTap;
  final Widget? footer;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return SlashCard(
      onTap: onTap,
      padding: const EdgeInsets.fromLTRB(14, 14, 14, 12),
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        mainAxisSize: MainAxisSize.min,
        children: [
          Row(
            children: [
              FFIcon(icon, size: 20, color: color),
              const SizedBox(width: 8),
              Expanded(
                child: Text(label, style: FFText.label(12, color: c.muted), overflow: TextOverflow.ellipsis),
              ),
            ],
          ),
          const SizedBox(height: 10),
          FittedBox(
            fit: BoxFit.scaleDown,
            alignment: Alignment.centerLeft,
            child: Row(
              crossAxisAlignment: CrossAxisAlignment.baseline,
              textBaseline: TextBaseline.alphabetic,
              children: [
                Text(value, style: FFText.punch(34, color: c.text)),
                if (unit != null) ...[
                  const SizedBox(width: 4),
                  Text(unit!, style: FFText.label(12, color: c.muted)),
                ],
              ],
            ),
          ),
          if (progress != null) ...[
            const SizedBox(height: 10),
            SlantBar(progress: progress!, color: color),
          ],
          if (footer != null) ...[const SizedBox(height: 8), footer!],
        ],
      ),
    );
  }
}

/// Slanted horizontal progress bar.
class SlantBar extends StatelessWidget {
  const SlantBar({super.key, required this.progress, required this.color, this.height = 8});
  final double progress;
  final Color color;
  final double height;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return Transform(
      transform: Matrix4.skewX(-0.4),
      child: ClipRRect(
        borderRadius: BorderRadius.circular(2),
        child: SizedBox(
          height: height,
          child: Stack(
            children: [
              Container(color: c.surface2),
              TweenAnimationBuilder<double>(
                tween: Tween(begin: 0, end: progress.clamp(0.0, 1.0)),
                duration: const Duration(milliseconds: 900),
                curve: Curves.easeOutCubic,
                builder: (context, v, _) => FractionallySizedBox(
                  widthFactor: v,
                  child: Container(color: progress >= 1 ? c.blaze : color),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }
}

/// A heart that beats at the given bpm.
class BeatingHeart extends StatefulWidget {
  const BeatingHeart({super.key, required this.bpm, this.size = 28, this.color});
  final int? bpm;
  final double size;
  final Color? color;

  @override
  State<BeatingHeart> createState() => _BeatingHeartState();
}

class _BeatingHeartState extends State<BeatingHeart> with SingleTickerProviderStateMixin {
  late final AnimationController _c = AnimationController(vsync: this, duration: _period);

  Duration get _period {
    final b = (widget.bpm ?? 60).clamp(30, 220);
    return Duration(milliseconds: (60000 / b).round());
  }

  @override
  void initState() {
    super.initState();
    if (widget.bpm != null) _c.repeat();
  }

  @override
  void didUpdateWidget(BeatingHeart old) {
    super.didUpdateWidget(old);
    _c.duration = _period;
    if (widget.bpm == null) {
      _c.stop();
    } else if (!_c.isAnimating) {
      _c.repeat();
    }
  }

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final color = widget.color ?? context.ff.red;
    return AnimatedBuilder(
      animation: _c,
      builder: (context, child) {
        final t = _c.value;
        // Quick double thump.
        final s = t < 0.12
            ? 1 + t / 0.12 * 0.22
            : t < 0.24
                ? 1.22 - (t - 0.12) / 0.12 * 0.16
                : t < 0.34
                    ? 1.06 + (t - 0.24) / 0.1 * 0.1
                    : t < 0.5
                        ? 1.16 - (t - 0.34) / 0.16 * 0.16
                        : 1.0;
        return Transform.scale(scale: widget.bpm == null ? 1 : s, child: child);
      },
      child: FFIcon(FF.heart, size: widget.size, color: color),
    );
  }
}

/// Simple bar chart with an optional goal line.
class BarChart extends StatelessWidget {
  const BarChart({
    super.key,
    required this.values,
    required this.labels,
    required this.color,
    this.goal,
    this.height = 180,
    this.highlightLast = true,
  });

  final List<double> values;
  final List<String> labels;
  final Color color;
  final double? goal;
  final double height;
  final bool highlightLast;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return SizedBox(
      height: height,
      child: TweenAnimationBuilder<double>(
        key: ValueKey(Object.hashAll(values)),
        tween: Tween(begin: 0, end: 1),
        duration: const Duration(milliseconds: 700),
        curve: Curves.easeOutCubic,
        builder: (context, t, _) => CustomPaint(
          size: Size.infinite,
          painter: _BarPainter(values, labels, color, c.blaze, c.surface2, c.muted, c.text, goal, t, highlightLast),
        ),
      ),
    );
  }
}

class _BarPainter extends CustomPainter {
  _BarPainter(this.values, this.labels, this.color, this.hot, this.track, this.muted, this.text, this.goal, this.t,
      this.highlightLast);

  final List<double> values;
  final List<String> labels;
  final Color color, hot, track, muted, text;
  final double? goal;
  final double t;
  final bool highlightLast;

  @override
  void paint(Canvas canvas, Size size) {
    if (values.isEmpty) return;
    const labelH = 18.0;
    final chartH = size.height - labelH;
    final maxV = math.max(values.reduce(math.max), goal ?? 0) * 1.12;
    if (maxV <= 0) return;
    final n = values.length;
    final slot = size.width / n;
    final barW = math.max(2.0, slot * (n > 14 ? 0.62 : 0.56));
    final showEvery = n > 14 ? (n / 7).ceil() : 1;

    for (var i = 0; i < n; i++) {
      final x = slot * i + (slot - barW) / 2;
      final h = chartH * (values[i] / maxV) * t;
      final hitGoal = goal != null && values[i] >= goal!;
      final isLast = highlightLast && i == n - 1;
      final paint = Paint()
        ..color = values[i] <= 0 ? track : (hitGoal ? hot : (isLast ? color : color.withValues(alpha: 0.75)));
      // Slanted top on each bar.
      final top = chartH - math.max(h, values[i] > 0 ? 3.0 : 2.0);
      final path = Path()
        ..moveTo(x, chartH)
        ..lineTo(x, top + 3)
        ..lineTo(x + barW, top)
        ..lineTo(x + barW, chartH)
        ..close();
      canvas.drawPath(path, paint);

      if (i % showEvery == 0 || i == n - 1) {
        final tp = TextPainter(
          text: TextSpan(
            text: labels[i],
            style: TextStyle(fontFamily: 'Punch', fontSize: 10.5, fontWeight: FontWeight.w700, color: isLast ? text : muted),
          ),
          textDirection: TextDirection.ltr,
        )..layout();
        tp.paint(canvas, Offset(slot * i + slot / 2 - tp.width / 2, chartH + 4));
      }
    }

    if (goal != null && goal! > 0) {
      final y = chartH - chartH * goal! / maxV;
      final dash = Paint()
        ..color = hot
        ..strokeWidth = 1.5;
      for (double x = 0; x < size.width; x += 9) {
        canvas.drawLine(Offset(x, y), Offset(math.min(x + 5, size.width), y), dash);
      }
    }
  }

  @override
  bool shouldRepaint(_BarPainter o) => o.t != t || o.values != values || o.color != color;
}

/// Simple line chart (weight trend, heart rate).
class LineChart extends StatelessWidget {
  const LineChart({super.key, required this.points, required this.color, this.height = 160, this.fill = true});

  /// (x 0..1, y value)
  final List<(double, double)> points;
  final Color color;
  final double height;
  final bool fill;

  @override
  Widget build(BuildContext context) {
    final c = context.ff;
    return SizedBox(
      height: height,
      child: CustomPaint(size: Size.infinite, painter: _LinePainter(points, color, c.muted, fill)),
    );
  }
}

class _LinePainter extends CustomPainter {
  _LinePainter(this.points, this.color, this.muted, this.fill);
  final List<(double, double)> points;
  final Color color;
  final Color muted;
  final bool fill;

  @override
  void paint(Canvas canvas, Size size) {
    if (points.length < 2) return;
    final ys = points.map((p) => p.$2);
    var lo = ys.reduce(math.min), hi = ys.reduce(math.max);
    if (hi - lo < 1e-6) {
      lo -= 1;
      hi += 1;
    }
    final pad = (hi - lo) * 0.15;
    lo -= pad;
    hi += pad;
    Offset at((double, double) p) =>
        Offset(p.$1 * size.width, size.height - (p.$2 - lo) / (hi - lo) * size.height);
    final path = Path()..moveTo(at(points.first).dx, at(points.first).dy);
    for (final p in points.skip(1)) {
      final o = at(p);
      path.lineTo(o.dx, o.dy);
    }
    if (fill) {
      final area = Path.from(path)
        ..lineTo(at(points.last).dx, size.height)
        ..lineTo(at(points.first).dx, size.height)
        ..close();
      canvas.drawPath(
        area,
        Paint()
          ..shader = LinearGradient(
            begin: Alignment.topCenter,
            end: Alignment.bottomCenter,
            colors: [color.withValues(alpha: 0.35), color.withValues(alpha: 0)],
          ).createShader(Offset.zero & size),
      );
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 3
        ..strokeJoin = StrokeJoin.round
        ..strokeCap = StrokeCap.round,
    );
    final last = at(points.last);
    canvas.drawCircle(last, 5, Paint()..color = color);
  }

  @override
  bool shouldRepaint(_LinePainter o) => o.points != points || o.color != color;
}

/// Draws a route as a glowing neon line (no map needed).
class RoutePainter extends CustomPainter {
  RoutePainter(this.route, this.color, {this.grid});
  final List<(double, double)> route;
  final Color color;
  final Color? grid;

  @override
  void paint(Canvas canvas, Size size) {
    if (grid != null) {
      final g = Paint()
        ..color = grid!
        ..strokeWidth = 1;
      for (double x = 0; x <= size.width; x += 22) {
        canvas.drawLine(Offset(x, 0), Offset(x, size.height), g);
      }
      for (double y = 0; y <= size.height; y += 22) {
        canvas.drawLine(Offset(0, y), Offset(size.width, y), g);
      }
    }
    if (route.length < 2) return;
    var minLat = route.first.$1, maxLat = minLat, minLng = route.first.$2, maxLng = minLng;
    for (final p in route) {
      minLat = math.min(minLat, p.$1);
      maxLat = math.max(maxLat, p.$1);
      minLng = math.min(minLng, p.$2);
      maxLng = math.max(maxLng, p.$2);
    }
    final midLat = (minLat + maxLat) / 2;
    final kx = math.cos(midLat * math.pi / 180);
    final w = math.max((maxLng - minLng) * kx, 1e-6);
    final h = math.max(maxLat - minLat, 1e-6);
    final scale = math.min(size.width * 0.84 / w, size.height * 0.84 / h);
    final ox = (size.width - w * scale) / 2;
    final oy = (size.height - h * scale) / 2;
    Offset at((double, double) p) => Offset(ox + (p.$2 - minLng) * kx * scale, oy + (maxLat - p.$1) * scale);

    final path = Path()..moveTo(at(route.first).dx, at(route.first).dy);
    for (final p in route.skip(1)) {
      final o = at(p);
      path.lineTo(o.dx, o.dy);
    }
    canvas.drawPath(
      path,
      Paint()
        ..color = color.withValues(alpha: 0.45)
        ..style = PaintingStyle.stroke
        ..strokeWidth = 12
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 8),
    );
    canvas.drawPath(
      path,
      Paint()
        ..color = color
        ..style = PaintingStyle.stroke
        ..strokeWidth = 4.5
        ..strokeCap = StrokeCap.round
        ..strokeJoin = StrokeJoin.round,
    );
    canvas.drawCircle(at(route.first), 7, Paint()..color = Colors.white);
    canvas.drawCircle(at(route.first), 4, Paint()..color = color);
    canvas.drawCircle(at(route.last), 8, Paint()..color = const Color(0xFFFF4D1A));
  }

  @override
  bool shouldRepaint(RoutePainter o) => o.route.length != route.length || o.color != color;
}

/// Confetti-like burst of slanted shards, for goals and badges.
class Burst extends StatefulWidget {
  const Burst({super.key, required this.colors, this.size = 260});
  final List<Color> colors;
  final double size;

  @override
  State<Burst> createState() => _BurstState();
}

class _BurstState extends State<Burst> with SingleTickerProviderStateMixin {
  late final AnimationController _c =
      AnimationController(vsync: this, duration: const Duration(milliseconds: 1400))..forward();
  final _rnd = math.Random();
  late final List<(double, double, double, int)> _shards = List.generate(
    34,
    (i) => (
      _rnd.nextDouble() * 2 * math.pi,
      0.55 + _rnd.nextDouble() * 0.45,
      _rnd.nextDouble() * math.pi,
      _rnd.nextInt(1000),
    ),
  );

  @override
  void dispose() {
    _c.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    return IgnorePointer(
      child: SizedBox(
        width: widget.size,
        height: widget.size,
        child: AnimatedBuilder(
          animation: _c,
          builder: (context, _) =>
              CustomPaint(painter: _BurstPainter(_c.value, _shards, widget.colors)),
        ),
      ),
    );
  }
}

class _BurstPainter extends CustomPainter {
  _BurstPainter(this.t, this.shards, this.colors);
  final double t;
  final List<(double, double, double, int)> shards;
  final List<Color> colors;

  @override
  void paint(Canvas canvas, Size size) {
    final c = size.center(Offset.zero);
    final e = Curves.easeOutCubic.transform(t);
    final fade = (1 - t).clamp(0.0, 1.0);
    for (final (angle, dist, rot, seed) in shards) {
      final r = size.width / 2 * dist * e;
      final p = c + Offset(math.cos(angle), math.sin(angle)) * r;
      canvas.save();
      canvas.translate(p.dx, p.dy);
      canvas.rotate(rot + t * 4);
      final paint = Paint()..color = colors[seed % colors.length].withValues(alpha: fade);
      canvas.drawPath(
        Path()
          ..moveTo(-6, -2)
          ..lineTo(5, -4)
          ..lineTo(6, 2)
          ..lineTo(-5, 4)
          ..close(),
        paint,
      );
      canvas.restore();
    }
  }

  @override
  bool shouldRepaint(_BurstPainter o) => o.t != t;
}
