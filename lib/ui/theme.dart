import 'package:flutter/material.dart';
import 'package:flutter/services.dart';

/// Fit Feet colours. Same energy in light and dark: black, volt lime, blaze orange.
@immutable
class FFColors extends ThemeExtension<FFColors> {
  const FFColors({
    required this.bg,
    required this.surface,
    required this.surface2,
    required this.line,
    required this.text,
    required this.muted,
    required this.volt,
    required this.voltText,
    required this.onVolt,
    required this.blaze,
    required this.red,
    required this.aqua,
    required this.violet,
    required this.isDark,
  });

  final Color bg;
  final Color surface;
  final Color surface2;
  final Color line;
  final Color text;
  final Color muted;

  /// Electric lime, for fills (always with black text on top).
  final Color volt;

  /// Lime that is readable as text on [bg] (darker in light mode).
  final Color voltText;
  final Color onVolt;
  final Color blaze;
  final Color red;
  final Color aqua;
  final Color violet;
  final bool isDark;

  static const dark = FFColors(
    bg: Color(0xFF0B0B0F),
    surface: Color(0xFF15151B),
    surface2: Color(0xFF1F1F27),
    line: Color(0xFF2B2B35),
    text: Color(0xFFFFFFFF),
    muted: Color(0xFF8C8C99),
    volt: Color(0xFFC6FF00),
    voltText: Color(0xFFC6FF00),
    onVolt: Color(0xFF0B0B0F),
    blaze: Color(0xFFFF4D1A),
    red: Color(0xFFFF2D55),
    aqua: Color(0xFF00E0FF),
    violet: Color(0xFFA066FF),
    isDark: true,
  );

  static const light = FFColors(
    bg: Color(0xFFF2F2EE),
    surface: Color(0xFFFFFFFF),
    surface2: Color(0xFFE8E8E2),
    line: Color(0xFFD9D9D2),
    text: Color(0xFF0B0B0F),
    muted: Color(0xFF6B6B76),
    volt: Color(0xFFC6FF00),
    voltText: Color(0xFF4A7A00),
    onVolt: Color(0xFF0B0B0F),
    blaze: Color(0xFFFF4D1A),
    red: Color(0xFFE8173F),
    aqua: Color(0xFF0098C7),
    violet: Color(0xFF7B3FF2),
    isDark: false,
  );

  @override
  FFColors copyWith() => this;

  @override
  FFColors lerp(ThemeExtension<FFColors>? other, double t) {
    if (other is! FFColors) return this;
    Color l(Color a, Color b) => Color.lerp(a, b, t)!;
    return FFColors(
      bg: l(bg, other.bg),
      surface: l(surface, other.surface),
      surface2: l(surface2, other.surface2),
      line: l(line, other.line),
      text: l(text, other.text),
      muted: l(muted, other.muted),
      volt: l(volt, other.volt),
      voltText: l(voltText, other.voltText),
      onVolt: l(onVolt, other.onVolt),
      blaze: l(blaze, other.blaze),
      red: l(red, other.red),
      aqua: l(aqua, other.aqua),
      violet: l(violet, other.violet),
      isDark: t < 0.5 ? isDark : other.isDark,
    );
  }
}

extension FFContext on BuildContext {
  FFColors get ff => Theme.of(this).extension<FFColors>() ?? FFColors.dark;
}

/// Text styles. "Punch" is the condensed slanted face for numbers and shouting.
abstract final class FFText {
  static TextStyle punch(double size, {Color? color, FontWeight weight = FontWeight.w900, double? height}) =>
      TextStyle(
        fontFamily: 'Punch',
        fontSize: size,
        fontWeight: weight,
        fontStyle: FontStyle.italic,
        color: color,
        height: height ?? 0.95,
        letterSpacing: -0.5,
      );

  static TextStyle label(double size, {Color? color, FontWeight weight = FontWeight.w700, double spacing = 1.4}) =>
      TextStyle(
        fontFamily: 'Punch',
        fontSize: size,
        fontWeight: weight,
        color: color,
        letterSpacing: spacing,
      );

  static TextStyle body(double size, {Color? color, FontWeight weight = FontWeight.w500, double? height}) =>
      TextStyle(fontFamily: 'Barlow', fontSize: size, fontWeight: weight, color: color, height: height);
}

ThemeData buildTheme(FFColors c) {
  final scheme = ColorScheme(
    brightness: c.isDark ? Brightness.dark : Brightness.light,
    primary: c.volt,
    onPrimary: c.onVolt,
    secondary: c.blaze,
    onSecondary: Colors.white,
    error: c.red,
    onError: Colors.white,
    surface: c.bg,
    onSurface: c.text,
    surfaceContainerHighest: c.surface2,
    outline: c.line,
  );
  final base = ThemeData(
    useMaterial3: true,
    colorScheme: scheme,
    fontFamily: 'Barlow',
    scaffoldBackgroundColor: c.bg,
    canvasColor: c.bg,
    splashFactory: InkSparkle.splashFactory,
    extensions: [c],
  );
  return base.copyWith(
    appBarTheme: AppBarTheme(
      backgroundColor: c.bg,
      foregroundColor: c.text,
      elevation: 0,
      scrolledUnderElevation: 0,
      centerTitle: false,
      titleTextStyle: FFText.punch(26, color: c.text),
      systemOverlayStyle: c.isDark ? SystemUiOverlayStyle.light : SystemUiOverlayStyle.dark,
    ),
    dividerTheme: DividerThemeData(color: c.line, thickness: 1, space: 1),
    switchTheme: SwitchThemeData(
      thumbColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.onVolt : c.muted),
      trackColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.volt : c.surface2),
      trackOutlineColor: WidgetStateProperty.resolveWith(
          (s) => s.contains(WidgetState.selected) ? c.volt : c.line),
    ),
    sliderTheme: SliderThemeData(
      activeTrackColor: c.volt,
      inactiveTrackColor: c.surface2,
      thumbColor: c.volt,
      overlayColor: c.volt.withValues(alpha: 0.2),
    ),
    inputDecorationTheme: InputDecorationTheme(
      filled: true,
      fillColor: c.surface2,
      border: OutlineInputBorder(borderRadius: BorderRadius.circular(10), borderSide: BorderSide.none),
      focusedBorder: OutlineInputBorder(
        borderRadius: BorderRadius.circular(10),
        borderSide: BorderSide(color: c.volt, width: 2),
      ),
      labelStyle: TextStyle(color: c.muted),
      hintStyle: TextStyle(color: c.muted),
    ),
    snackBarTheme: SnackBarThemeData(
      backgroundColor: c.text,
      contentTextStyle: FFText.body(14, color: c.bg, weight: FontWeight.w600),
      behavior: SnackBarBehavior.floating,
    ),
    bottomSheetTheme: BottomSheetThemeData(
      backgroundColor: c.surface,
      modalBackgroundColor: c.surface,
      shape: const RoundedRectangleBorder(borderRadius: BorderRadius.vertical(top: Radius.circular(24))),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.surface,
      shape: const BeveledRectangleBorder(borderRadius: BorderRadius.all(Radius.circular(14))),
    ),
    progressIndicatorTheme: ProgressIndicatorThemeData(color: c.volt),
    textSelectionTheme: TextSelectionThemeData(cursorColor: c.volt, selectionColor: c.volt.withValues(alpha: 0.35)),
  );
}
