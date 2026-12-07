import 'package:material_ui/material_ui.dart';
import 'package:shared_preferences/shared_preferences.dart';

class ThemeNotifier extends ChangeNotifier {
  static const String _key = 'theme_mode';

  /// Crea el notificador con el tema ya resuelto, sin esperar al primer frame.
  ThemeNotifier({ThemeMode initialMode = ThemeMode.light})
      : _themeMode = _normalize(initialMode);

  /// Restaura el tema guardado usando las preferencias ya cargadas al arrancar.
  factory ThemeNotifier.fromPreferences(SharedPreferences prefs) {
    final saved = prefs.getInt(_key);
    if (saved == null || saved < 0 || saved >= ThemeMode.values.length) {
      return ThemeNotifier();
    }
    return ThemeNotifier(initialMode: ThemeMode.values[saved]);
  }

  ThemeMode _themeMode;

  ThemeMode get themeMode => _themeMode;

  /// Mantiene solo dos estados: claro y oscuro.
  static ThemeMode _normalize(ThemeMode mode) =>
      mode == ThemeMode.system ? ThemeMode.light : mode;

  Future<void> setThemeMode(ThemeMode mode) async {
    final normalized = _normalize(mode);
    if (_themeMode == normalized) return;
    _themeMode = normalized;
    notifyListeners();
    final prefs = await SharedPreferences.getInstance();
    await prefs.setInt(_key, normalized.index);
  }

  Future<void> toggleTheme() async {
    if (_themeMode == ThemeMode.dark) {
      await setThemeMode(ThemeMode.light);
    } else {
      await setThemeMode(ThemeMode.dark);
    }
  }
}
