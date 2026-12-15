import 'package:material_ui/material_ui.dart';
import 'package:statuses/ui/theme/app_theme.dart';

/// Tipos de notificación con estilo global consistente.
enum AppSnackBarType { info, success, error }

/// Construye y muestra notificaciones usando los colores y estilos globales.
class AppSnackBar {
  AppSnackBar._();

  static const Duration duration = Duration(seconds: 3);

  static void show(
    BuildContext context,
    String message, {
    AppSnackBarType type = AppSnackBarType.info,
  }) {
    final messenger = ScaffoldMessenger.maybeOf(context);
    if (messenger == null) return;
    messenger
      ..hideCurrentSnackBar()
      ..showSnackBar(_build(context, message, type));
  }

  static void showSuccess(BuildContext context, String message) {
    show(context, message, type: AppSnackBarType.success);
  }

  static void showError(BuildContext context, String message) {
    show(context, message, type: AppSnackBarType.error);
  }

  static void showInfo(BuildContext context, String message) {
    show(context, message, type: AppSnackBarType.info);
  }

  static SnackBar _build(
    BuildContext context,
    String message,
    AppSnackBarType type,
  ) {
    final theme = Theme.of(context);
    final baseTextStyle = theme.snackBarTheme.contentTextStyle;
    final (Color? background, Color foreground, IconData icon) = switch (type) {
      AppSnackBarType.success => (
          AppColors.success,
          AppColors.onSuccess,
          Icons.check_circle_rounded,
        ),
      AppSnackBarType.error => (
          AppColors.error,
          AppColors.onError,
          Icons.error_rounded,
        ),
      AppSnackBarType.info => (
          null,
          baseTextStyle?.color ?? theme.colorScheme.onInverseSurface,
          Icons.info_outline_rounded,
        ),
    };

    return SnackBar(
      content: Row(
        children: [
          Icon(icon, color: foreground, size: 18),
          const SizedBox(width: 8),
          Expanded(
            child: Text(
              message,
              style: baseTextStyle?.copyWith(color: foreground) ??
                  TextStyle(color: foreground),
            ),
          ),
        ],
      ),
      backgroundColor: background,
      duration: duration,
    );
  }
}
