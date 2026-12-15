import 'package:flutter/services.dart';
import 'package:material_ui/material_ui.dart';
import 'package:statuses/ui/theme/app_theme.dart';

class DarkTheme {
  DarkTheme._();

  static final ThemeData theme = _buildTheme();

  static ThemeData _buildTheme() {
    final colorScheme = ColorScheme.fromSeed(
      seedColor: AppColors.darkAccent,
      brightness: Brightness.dark,
    ).copyWith(
      primary: AppColors.darkAccent,
      onPrimary: AppColors.darkOnAccent,
      primaryContainer: AppColors.darkAccentSoft,
      onPrimaryContainer: AppColors.darkAccent,
      secondary: AppColors.darkAccent,
      onSecondary: AppColors.darkOnAccent,
      surface: AppColors.darkBg,
      onSurface: AppColors.darkOnSurface,
      onSurfaceVariant: AppColors.darkSecondaryText,
      surfaceContainerLowest: AppColors.darkSurfaceLowest,
      surfaceContainerLow: AppColors.surfaceDark,
      surfaceContainer: AppColors.darkSurfaceLow,
      surfaceContainerHigh: AppColors.darkSurfaceMid,
      surfaceContainerHighest: AppColors.darkSurfaceHigh,
      outline: AppColors.darkOutline,
      error: AppColors.error,
      onError: AppColors.onError,
    );

    return ThemeData(
      useMaterial3: true,
      colorScheme: colorScheme,
      scaffoldBackgroundColor: AppColors.darkBg,
      appBarTheme: const AppBarTheme(
        backgroundColor: AppColors.surfaceDark,
        foregroundColor: AppColors.pureWhite,
        systemOverlayStyle: SystemUiOverlayStyle.light,
        elevation: 0,
        centerTitle: true,
      ),
      navigationBarTheme: NavigationBarThemeData(
        backgroundColor: AppColors.surfaceDark,
        indicatorColor: AppColors.darkAccentSoft,
        labelBehavior: NavigationDestinationLabelBehavior.onlyShowSelected,
        height: 65,
        iconTheme: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return IconThemeData(
            color:
                selected ? AppColors.darkAccent : AppColors.darkSecondaryText,
          );
        }),
        labelTextStyle: WidgetStateProperty.resolveWith((states) {
          final selected = states.contains(WidgetState.selected);
          return TextStyle(
            color:
                selected ? AppColors.darkAccent : AppColors.darkSecondaryText,
            fontSize: 12,
            fontWeight: selected ? FontWeight.w600 : FontWeight.w500,
          );
        }),
      ),
      bottomNavigationBarTheme: const BottomNavigationBarThemeData(
        backgroundColor: AppColors.surfaceDark,
        selectedItemColor: AppColors.darkAccent,
        unselectedItemColor: AppColors.darkSecondaryText,
        elevation: 8,
        type: BottomNavigationBarType.fixed,
      ),
      cardTheme: CardThemeData(
        color: AppColors.surfaceDark,
        elevation: 1,
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShapes.cardRadius),
        ),
      ),
      floatingActionButtonTheme: const FloatingActionButtonThemeData(
        backgroundColor: AppColors.darkAccent,
        foregroundColor: AppColors.darkOnAccent,
      ),
      badgeTheme: const BadgeThemeData(
        backgroundColor: AppColors.darkAccent,
        textColor: AppColors.darkOnAccent,
      ),
      filledButtonTheme: FilledButtonThemeData(
        style: FilledButton.styleFrom(
          backgroundColor: AppColors.darkAccent,
          foregroundColor: AppColors.darkOnAccent,
        ),
      ),
      dividerTheme: const DividerThemeData(
        color: AppColors.dividerDark,
        thickness: 0.5,
      ),
      snackBarTheme: SnackBarThemeData(
        backgroundColor: AppColors.darkSurfaceHigh,
        contentTextStyle: const TextStyle(color: AppColors.darkOnSurface),
        shape: RoundedRectangleBorder(
          borderRadius: BorderRadius.circular(AppShapes.smallRadius),
        ),
        behavior: SnackBarBehavior.floating,
      ),
      progressIndicatorTheme: const ProgressIndicatorThemeData(
        color: AppColors.primary,
        linearTrackColor: AppColors.darkAccentSoft,
      ),
      searchBarTheme: SearchBarThemeData(
        elevation: const WidgetStatePropertyAll(0),
        backgroundColor: const WidgetStatePropertyAll(AppColors.darkSurfaceLow),
        surfaceTintColor: const WidgetStatePropertyAll(Colors.transparent),
        shadowColor: const WidgetStatePropertyAll(Colors.transparent),
        side: WidgetStateProperty.resolveWith((states) {
          return BorderSide(
            color: states.contains(WidgetState.focused)
                ? AppColors.darkAccent
                : AppColors.darkOutline,
          );
        }),
        shape: const WidgetStatePropertyAll(
          RoundedRectangleBorder(
            borderRadius: BorderRadius.all(
              Radius.circular(AppShapes.buttonRadius),
            ),
          ),
        ),
        padding: const WidgetStatePropertyAll(
          EdgeInsets.symmetric(horizontal: 8),
        ),
        constraints: const BoxConstraints(minHeight: 48),
        textStyle: const WidgetStatePropertyAll(
          TextStyle(color: AppColors.darkOnSurface, fontSize: 16),
        ),
        hintStyle: const WidgetStatePropertyAll(
          TextStyle(color: AppColors.darkSecondaryText, fontSize: 16),
        ),
        textCapitalization: TextCapitalization.none,
      ),
    );
  }
}
