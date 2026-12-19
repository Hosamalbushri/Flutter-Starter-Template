import 'package:flex_color_scheme/flex_color_scheme.dart';
import 'package:flutter/material.dart';

/// Application-level brand colors used to build a complete Material scheme.
///
/// Standard UI roles still come from [ColorScheme]. This small input model is
/// intentionally limited to brand identity, so applications can rebrand the
/// shared design system without defining a parallel set of component colors.
@immutable
class AppColorPalette {
  const AppColorPalette({
    required this.primary,
    this.secondary,
    this.tertiary,
  });

  /// A calm blue preset suitable for general-purpose applications.
  static const blue = AppColorPalette(
    primary: Color(0xFF1769AA),
    secondary: Color(0xFF50606E),
    tertiary: Color(0xFF6750A4),
  );

  /// An optional warm accent preset. Red is not required by the system.
  static const red = AppColorPalette(
    primary: Color(0xFFB4232C),
    secondary: Color(0xFF72575A),
    tertiary: Color(0xFF7A526A),
  );

  /// Preset seed colors for user-created collections.
  static const List<Color> collectionPresets = [
    Color(0xFF6366F1),
    Color(0xFFEC4899),
    Color(0xFF0EA5E9),
    Color(0xFF10B981),
    Color(0xFFF59E0B),
    Color(0xFFEF4444),
    Color(0xFF8B5CF6),
    Color(0xFF14B8A6),
  ];

  /// Darkens [seed] toward black by [amount] (0.0 to 1.0) for gradient stops.
  static Color darken(Color seed, [double amount = 0.28]) =>
      Color.lerp(seed, const Color(0xFF000000), amount) ?? seed;

  final Color primary;
  final Color? secondary;
  final Color? tertiary;

  /// Converts this brand input into FlexColorScheme's light seed model.
  FlexSchemeColor get lightColors => FlexSchemeColor.from(
    primary: primary,
    secondary: secondary,
    tertiary: tertiary,
    brightness: Brightness.light,
  );

  /// Converts this brand input into FlexColorScheme's dark seed model.
  FlexSchemeColor get darkColors => FlexSchemeColor.from(
    primary: primary,
    secondary: secondary,
    tertiary: tertiary,
    brightness: Brightness.dark,
  );
}
