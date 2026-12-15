import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/ui/theme/app_snack_bar.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/ui/theme/light_theme.dart';

import '../../mocks.dart';

void main() {
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  Future<void> showSnackBar(
    WidgetTester tester,
    void Function(BuildContext context) show,
  ) async {
    await tester.pumpWidget(
      localizedApp(
        Scaffold(
          body: Builder(
            builder: (context) => TextButton(
              onPressed: () => show(context),
              child: const Text('show'),
            ),
          ),
        ),
        theme: LightTheme.theme,
      ),
    );
    await tester.tap(find.text('show'));
    await tester.pump();
  }

  testWidgets('success uses the global semantic colors', (tester) async {
    await showSnackBar(
      tester,
      (context) => AppSnackBar.showSuccess(context, 'guardado'),
    );

    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.backgroundColor, AppColors.success);
    expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);
    final text = tester.widget<Text>(find.text('guardado'));
    expect(text.style?.color, AppColors.onSuccess);
  });

  testWidgets('error uses the global semantic colors', (tester) async {
    await showSnackBar(
      tester,
      (context) => AppSnackBar.showError(context, 'error'),
    );

    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.backgroundColor, AppColors.error);
    expect(find.byIcon(Icons.error_rounded), findsOneWidget);
    final text = tester.widget<Text>(find.text('error'));
    expect(text.style?.color, AppColors.onError);
  });

  testWidgets('info inherits the global snack bar theme', (tester) async {
    await showSnackBar(
      tester,
      (context) => AppSnackBar.showInfo(context, 'info'),
    );

    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.backgroundColor, isNull);
    expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
    final text = tester.widget<Text>(find.text('info'));
    expect(
      text.style?.color,
      LightTheme.theme.snackBarTheme.contentTextStyle?.color,
    );
  });
}
