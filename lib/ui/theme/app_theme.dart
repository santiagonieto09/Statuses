import 'package:material_ui/material_ui.dart';

class AppColors {
  AppColors._();

  static const Color primary = Color(0xFF21C063);
  static const Color primaryDark = Color(0xFF128C4B);
  static const Color primaryLight = Color(0xFFD8F7E4);
  static const Color onPrimaryLight = Color(0xFFFFFFFF);
  static const Color lightBg = Color(0xFFF0F2F5);
  static const Color darkBg = Color(0xFF0B1014);
  static const Color darkPopupMenu = Color(0xFF1D2A35);
  static const Color secondaryText = Color(0xFF667781);
  static const Color surfaceDark = Color(0xFF0B1014);
  static const Color lightThemeSnackBarBackground = Color(0xFF171716);
  static const Color surfaceLight = Color(0xFFFFFFFF);
  static const Color dividerDark = Color(0xFF3F3F3C);
  static const Color dividerLight = Color(0xFFE9EDEF);
  static const Color pureWhite = Color(0xFFFFFFFF);

  // Paleta de modo oscuro
  static const Color darkAccent = primary;
  static const Color darkAccentSoft = Color(0x3321C063);
  static const Color darkOnAccent = Color(0xFF08210F);
  static const Color darkOnSurface = Color(0xFFEDEDE9);
  static const Color darkSecondaryText = Color(0xFFA6A6A0);
  static const Color darkSurfaceLowest = Color(0xFF141413);
  static const Color darkSurfaceLow = Color(0xFF1F1F1E);
  static const Color darkSurfaceMid = Color(0xFF2A2A29);
  static const Color darkSurfaceHigh = Color(0xFF3A3A38);
  static const Color darkOutline = Color(0xFF5A5A55);

  // Colores semánticos (mismos en ambos temas)
  static const Color success = primary;
  static const Color onSuccess = darkOnAccent;
  static const Color error = Color(0xFFBF1B1B);
  static const Color onError = pureWhite;
  static const Color warning = Color(0xFFFFA000);

  // Superposiciones sobre multimedia (siempre sobre fondo negro)
  static const Color mediaBackground = Color(0xFF000000);
  static const Color mediaSurface = Color(0xDD000000);
  static const Color mediaScrim = Color(0x8A000000);
  static const Color mediaText = Color(0xFFFFFFFF);
  static const Color mediaTextMuted = Color(0x8AFFFFFF);
  static const Color mediaTextSoft = Color(0xB3FFFFFF);

  // Placeholders y skeleton
  static const Color placeholderLight = Color(0xFFEEEEEE);
  static const Color surfaceMutedLight = Color(0xFFE4E6E8);
  static const Color outlineLight = Color(0xFFB9C0C4);
  static const Color textPrimaryLight = Color(0xFF171716);
  static const Color skeletonLightBase = Color(0xFFE0E0E0);
  static const Color skeletonLightHighlight = Color(0xFFEEEEEE);
  static const Color skeletonDarkBase = Color(0xFF303030);
  static const Color skeletonDarkHighlight = Color(0xFF424242);

  /// Acento único: el mismo verde en modo claro y oscuro.
  static Color accent(BuildContext context) => primary;

  /// Texto/icono sobre un botón de acento.
  static Color onAccent(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkOnAccent
          : pureWhite;

  /// Texto secundario legible en ambos temas.
  static Color mutedText(BuildContext context) =>
      Theme.of(context).brightness == Brightness.dark
          ? darkSecondaryText
          : secondaryText;
}

class AppDurations {
  AppDurations._();

  static const Duration fast = Duration(milliseconds: 200);
  static const Duration normal = Duration(milliseconds: 300);
  static const Duration slow = Duration(milliseconds: 500);
}

class AppShapes {
  AppShapes._();

  static const double cardRadius = 12.0;
  static const double buttonRadius = 24.0;
  static const double smallRadius = 8.0;
}
