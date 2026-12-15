import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:statuses/app.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/ui/theme/dark_theme.dart';
import 'package:statuses/ui/theme/light_theme.dart';

void main() {
  group('DarkTheme', () {
    final theme = DarkTheme.theme;

    test('usa #0B1014 como fondo principal y superficies base', () {
      expect(AppColors.darkBg.toARGB32(), 0xFF0B1014);
      expect(AppColors.surfaceDark.toARGB32(), 0xFF0B1014);
      expect(theme.scaffoldBackgroundColor, AppColors.darkBg);
      expect(theme.colorScheme.surface, AppColors.darkBg);
      expect(theme.appBarTheme.backgroundColor, AppColors.surfaceDark);
      expect(theme.navigationBarTheme.backgroundColor, AppColors.surfaceDark);
      expect(theme.cardTheme.color, AppColors.surfaceDark);
    });

    test('títulos en blanco y botones verdes', () {
      expect(AppColors.darkAccent.toARGB32(), 0xFF21C063);
      expect(theme.appBarTheme.foregroundColor, AppColors.pureWhite);
      expect(theme.colorScheme.primary, AppColors.darkAccent);
      expect(theme.badgeTheme.backgroundColor, AppColors.darkAccent);
      expect(
        theme.filledButtonTheme.style?.backgroundColor
            ?.resolve(<WidgetState>{}),
        AppColors.darkAccent,
      );
    });

    test('los elementos seleccionados usan el verde translúcido', () {
      final indicator = theme.navigationBarTheme.indicatorColor!;

      expect(indicator, AppColors.darkAccentSoft);
      expect(indicator.a, lessThan(1.0));
      expect(indicator.withValues(alpha: 1.0).toARGB32(),
          AppColors.darkAccent.toARGB32());
    });

    test('los indicadores de progreso usan los colores globales', () {
      expect(theme.progressIndicatorTheme.color, AppColors.primary);
      expect(
        theme.progressIndicatorTheme.linearTrackColor,
        AppColors.darkAccentSoft,
      );
    });
  });

  group('LightTheme', () {
    final theme = LightTheme.theme;

    test('usa el mismo verde que el modo oscuro', () {
      expect(AppColors.primary.toARGB32(), 0xFF21C063);
      expect(theme.colorScheme.primary, AppColors.primary);
      expect(theme.badgeTheme.backgroundColor, AppColors.primary);
      expect(
        theme.filledButtonTheme.style?.backgroundColor
            ?.resolve(<WidgetState>{}),
        AppColors.primary,
      );
      expect(theme.navigationBarTheme.indicatorColor,
          AppColors.primary.withValues(alpha: 0.18));
    });

    test('los títulos de la barra superior son blancos', () {
      expect(theme.appBarTheme.foregroundColor, Colors.white);
      expect(theme.cardTheme.color, AppColors.surfaceLight);
      expect(theme.scaffoldBackgroundColor, AppColors.lightBg);
      expect(
        theme.snackBarTheme.backgroundColor,
        AppColors.lightThemeSnackBarBackground,
      );
      expect(
        AppColors.lightThemeSnackBarBackground.toARGB32(),
        0xFF171716,
      );
    });

    test('los indicadores de progreso usan los colores globales', () {
      expect(theme.progressIndicatorTheme.color, AppColors.primary);
      expect(
        theme.progressIndicatorTheme.linearTrackColor,
        AppColors.primaryLight,
      );
    });
  });

  group('Colores semánticos', () {
    test('éxito y error salen de la paleta central', () {
      expect(AppColors.success, AppColors.primary);
      expect(AppColors.onSuccess, AppColors.darkOnAccent);
      expect(AppColors.error.toARGB32(), 0xFFBF1B1B);
      expect(AppColors.onError, AppColors.pureWhite);
      expect(LightTheme.theme.colorScheme.error, AppColors.error);
      expect(DarkTheme.theme.colorScheme.error, AppColors.error);
      expect(LightTheme.theme.colorScheme.onError, AppColors.onError);
      expect(DarkTheme.theme.colorScheme.onError, AppColors.onError);
      expect(AppColors.warning.toARGB32(), 0xFFFFA000);
    });
  });

  group('Cambio de tema', () {
    test('los ThemeData se construyen una sola vez', () {
      expect(identical(LightTheme.theme, LightTheme.theme), isTrue);
      expect(identical(DarkTheme.theme, DarkTheme.theme), isTrue);
    });

    test('el cambio de tema es instantáneo', () {
      expect(StatusesApp.themeAnimationDuration, Duration.zero);
    });
  });
}
