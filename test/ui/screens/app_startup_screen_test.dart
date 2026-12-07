import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/data/services/permission_service.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/ui/screens/app_startup_screen.dart';

import '../../mocks.dart';

Widget _wrap(AppStartupScreen screen) {
  return TranslationProvider(
    child: MaterialApp(
      locale: const Locale('en'),
      routes: {
        '/home': (_) => const Scaffold(body: Text('home')),
        '/permission': (context) => Scaffold(
              body: Text(
                'permission ${ModalRoute.of(context)?.settings.arguments}',
              ),
            ),
      },
      home: screen,
    ),
  );
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  testWidgets('muestra el fondo de arranque', (tester) async {
    final service = FakePermissionService()
      ..checkResult = PermissionState.denied;

    await tester.pumpWidget(_wrap(AppStartupScreen(permissionService: service)));
    await tester.pump();

    final scaffold = tester.widget<Scaffold>(find.byType(Scaffold));
    expect(scaffold.backgroundColor, const Color(0xFF21C063));
  });

  testWidgets('con permiso concedido navega a home', (tester) async {
    final service = FakePermissionService()
      ..checkResult = PermissionState.granted;

    await tester.pumpWidget(_wrap(AppStartupScreen(permissionService: service)));
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
    expect(service.checkCalls, 1);
  });

  testWidgets('con permiso denegado navega a permission con el estado',
      (tester) async {
    final service = FakePermissionService()
      ..checkResult = PermissionState.denied;

    await tester.pumpWidget(_wrap(AppStartupScreen(permissionService: service)));
    await tester.pumpAndSettle();

    expect(find.text('permission PermissionState.denied'), findsOneWidget);
  });

  testWidgets('permanentemente denegado también pasa el estado',
      (tester) async {
    final service = FakePermissionService()
      ..checkResult = PermissionState.permanentlyDenied;

    await tester.pumpWidget(_wrap(AppStartupScreen(permissionService: service)));
    await tester.pumpAndSettle();

    expect(
      find.text('permission PermissionState.permanentlyDenied'),
      findsOneWidget,
    );
  });
}
