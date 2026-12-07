import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/ui/theme/dark_theme.dart';
import 'package:statuses/ui/widgets/filter_chips.dart';
import '../../mocks.dart';

Widget _buildApp() {
  final repo = FakeStatusRepository();
  return TranslationProvider(
    child: MaterialApp(
      locale: const Locale('en'),
      theme: DarkTheme.theme,
      home: ChangeNotifierProvider(
        create: (_) => StatusNotifier(repo),
        child: const Scaffold(body: FilterChips()),
      ),
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  testWidgets('en modo oscuro el filtro seleccionado usa verde sólido',
      (tester) async {
    await tester.pumpWidget(_buildApp());

    final chip = tester.widget<AnimatedContainer>(
      find.byType(AnimatedContainer).first,
    );
    final decoration = chip.decoration! as BoxDecoration;

    expect(decoration.color, DarkTheme.theme.colorScheme.primary);
    expect(decoration.color!.a, 1.0);
  });

  testWidgets('el icono y el texto del filtro seleccionado son legibles',
      (tester) async {
    await tester.pumpWidget(_buildApp());

    final icon = tester.widget<Icon>(
      find.byIcon(Icons.check_circle_rounded).first,
    );
    expect(icon.color, DarkTheme.theme.colorScheme.onPrimary);
  });
}
