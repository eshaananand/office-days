import 'package:flutter/material.dart';

/// The HTML app's palette, exposed as a theme extension so widgets can ask
/// for `accent`, `soft`, `muted` and friends by name.
@immutable
class OfficeColors extends ThemeExtension<OfficeColors> {
  const OfficeColors({
    required this.bg,
    required this.card,
    required this.text,
    required this.muted,
    required this.accent,
    required this.ink,
    required this.soft,
  });

  final Color bg, card, text, muted, accent, ink, soft;

  static const light = OfficeColors(
    bg: Color(0xFFF3F5F7),
    card: Color(0xFFFFFFFF),
    text: Color(0xFF111827),
    muted: Color(0xFF6B7280),
    accent: Color(0xFF0F766E),
    ink: Color(0xFFFFFFFF),
    soft: Color(0xFFD8F0EC),
  );

  static const dark = OfficeColors(
    bg: Color(0xFF0B0F14),
    card: Color(0xFF151B23),
    text: Color(0xFFF3F4F6),
    muted: Color(0xFF9CA3AF),
    accent: Color(0xFF2DD4BF),
    ink: Color(0xFF052E2B),
    soft: Color(0xFF123A36),
  );

  @override
  OfficeColors copyWith({
    Color? bg, Color? card, Color? text, Color? muted,
    Color? accent, Color? ink, Color? soft,
  }) => OfficeColors(
        bg: bg ?? this.bg,
        card: card ?? this.card,
        text: text ?? this.text,
        muted: muted ?? this.muted,
        accent: accent ?? this.accent,
        ink: ink ?? this.ink,
        soft: soft ?? this.soft,
      );

  @override
  OfficeColors lerp(OfficeColors? other, double t) {
    if (other == null) return this;
    return OfficeColors(
      bg: Color.lerp(bg, other.bg, t)!,
      card: Color.lerp(card, other.card, t)!,
      text: Color.lerp(text, other.text, t)!,
      muted: Color.lerp(muted, other.muted, t)!,
      accent: Color.lerp(accent, other.accent, t)!,
      ink: Color.lerp(ink, other.ink, t)!,
      soft: Color.lerp(soft, other.soft, t)!,
    );
  }
}

extension OfficeColorsX on BuildContext {
  OfficeColors get colors => Theme.of(this).extension<OfficeColors>()!;
}

ThemeData buildTheme(Brightness brightness) {
  final c = brightness == Brightness.dark ? OfficeColors.dark : OfficeColors.light;
  final scheme = ColorScheme.fromSeed(
    seedColor: c.accent,
    brightness: brightness,
    primary: c.accent,
    onPrimary: c.ink,
    surface: c.bg,
    onSurface: c.text,
  );
  return ThemeData(
    useMaterial3: true,
    brightness: brightness,
    colorScheme: scheme,
    scaffoldBackgroundColor: c.bg,
    splashFactory: InkSparkle.splashFactory,
    extensions: [c],
    textTheme: Typography.material2021(platform: TargetPlatform.iOS)
        .black
        .apply(bodyColor: c.text, displayColor: c.text),
    navigationBarTheme: NavigationBarThemeData(
      backgroundColor: c.card,
      indicatorColor: c.soft,
      height: 64,
      labelTextStyle: WidgetStateProperty.resolveWith((states) => TextStyle(
            fontSize: 13,
            fontWeight: FontWeight.w600,
            color: states.contains(WidgetState.selected) ? c.accent : c.muted,
          )),
      iconTheme: WidgetStateProperty.resolveWith((states) => IconThemeData(
            color: states.contains(WidgetState.selected) ? c.accent : c.muted,
          )),
    ),
    snackBarTheme: SnackBarThemeData(
      behavior: SnackBarBehavior.floating,
      backgroundColor: c.text,
      contentTextStyle: TextStyle(color: c.bg, fontWeight: FontWeight.w600, fontSize: 15),
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(12)),
    ),
    dialogTheme: DialogThemeData(
      backgroundColor: c.card,
      shape: RoundedRectangleBorder(borderRadius: BorderRadius.circular(18)),
    ),
  );
}
