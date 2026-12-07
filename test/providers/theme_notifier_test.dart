import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/providers/theme_notifier.dart';

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  test('arranca en claro por defecto', () {
    expect(ThemeNotifier().themeMode, ThemeMode.light);
  });

  test('normaliza ThemeMode.system a claro', () {
    expect(
      ThemeNotifier(initialMode: ThemeMode.system).themeMode,
      ThemeMode.light,
    );
  });

  test('restaura el tema oscuro desde preferencias', () async {
    SharedPreferences.setMockInitialValues({
      'theme_mode': ThemeMode.dark.index,
    });
    final prefs = await SharedPreferences.getInstance();

    expect(ThemeNotifier.fromPreferences(prefs).themeMode, ThemeMode.dark);
  });

  test('ignora un valor guardado fuera de rango', () async {
    SharedPreferences.setMockInitialValues({'theme_mode': 99});
    final prefs = await SharedPreferences.getInstance();

    expect(ThemeNotifier.fromPreferences(prefs).themeMode, ThemeMode.light);
  });

  test('toggleTheme alterna y persiste la eleccion', () async {
    final notifier = ThemeNotifier();

    await notifier.toggleTheme();

    expect(notifier.themeMode, ThemeMode.dark);
    final prefs = await SharedPreferences.getInstance();
    expect(prefs.getInt('theme_mode'), ThemeMode.dark.index);
  });
}
