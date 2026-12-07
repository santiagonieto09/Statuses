import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/data/services/permission_service.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/locale_notifier.dart';
import 'package:statuses/ui/screens/permission_screen.dart';

import '../../mocks.dart';

class _SlowCheckService extends FakePermissionService {
  final completer = Completer<PermissionState>();

  @override
  Future<PermissionState> checkStoragePermission() {
    checkCalls++;
    return completer.future;
  }
}

class _SlowRequestService extends FakePermissionService {
  final completer = Completer<PermissionState>();

  @override
  Future<PermissionState> requestStoragePermission() {
    requestCalls++;
    return completer.future;
  }
}

Widget _wrap(PermissionScreen screen) {
  return ChangeNotifierProvider<LocaleNotifier>(
    create: (_) => LocaleNotifier(initialLocale: AppLocale.en),
    child: TranslationProvider(
      child: MaterialApp(
        locale: const Locale('en'),
        routes: {
          '/home': (_) => const Scaffold(body: Text('home')),
        },
        home: screen,
      ),
    ),
  );
}

void main() {
  final t = AppLocale.en.translations;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  testWidgets('muestra el spinner mientras comprueba', (tester) async {
    final service = _SlowCheckService();

    await tester.pumpWidget(_wrap(PermissionScreen(permissionService: service)));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);
    expect(service.checkCalls, 1);

    service.completer.complete(PermissionState.denied);
    await tester.pumpAndSettle();
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(find.text(t.permission.grant_access), findsOneWidget);
  });

  testWidgets('muestra spinner mientras solicita el permiso', (tester) async {
    final service = _SlowRequestService();

    await tester.pumpWidget(_wrap(PermissionScreen(
      initialState: PermissionState.denied,
      permissionService: service,
    )));
    await tester.pump();

    await tester.tap(find.text(t.permission.grant_access));
    await tester.pump();

    expect(find.byType(CircularProgressIndicator), findsOneWidget);

    service.completer.complete(PermissionState.granted);
    await tester.pumpAndSettle();
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('estado denegado muestra el botón de conceder', (tester) async {
    await tester.pumpWidget(_wrap(const PermissionScreen(
      initialState: PermissionState.denied,
    )));
    await tester.pump();

    expect(find.text(t.permission.title), findsOneWidget);
    expect(find.text(t.permission.description), findsOneWidget);
    expect(find.text(t.permission.grant_access), findsOneWidget);
    expect(find.text(t.permission.privacy_note), findsOneWidget);
  });

  testWidgets('no desborda en horizontal', (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    LocaleSettings.setLocaleSync(AppLocale.es);

    await tester.pumpWidget(_wrap(const PermissionScreen(
      initialState: PermissionState.denied,
    )));
    await tester.pumpAndSettle();

    expect(find.byType(FilledButton), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('conceder el permiso navega a home', (tester) async {
    final service = FakePermissionService()
      ..requestResult = PermissionState.granted;

    await tester.pumpWidget(_wrap(PermissionScreen(
      initialState: PermissionState.denied,
      permissionService: service,
    )));
    await tester.pump();

    await tester.tap(find.text(t.permission.grant_access));
    await tester.pumpAndSettle();

    expect(service.requestCalls, 1);
    expect(find.text('home'), findsOneWidget);
  });

  testWidgets('permiso denegado de nuevo mantiene la pantalla',
      (tester) async {
    final service = FakePermissionService()
      ..requestResult = PermissionState.denied;

    await tester.pumpWidget(_wrap(PermissionScreen(
      initialState: PermissionState.denied,
      permissionService: service,
    )));
    await tester.pump();

    await tester.tap(find.text(t.permission.grant_access));
    await tester.pumpAndSettle();

    expect(find.text(t.permission.grant_access), findsOneWidget);
    expect(find.text('home'), findsNothing);
  });

  testWidgets('denegado permanentemente muestra abrir ajustes',
      (tester) async {
    final service = FakePermissionService();

    await tester.pumpWidget(_wrap(PermissionScreen(
      initialState: PermissionState.permanentlyDenied,
      permissionService: service,
    )));
    await tester.pump();

    expect(find.byIcon(Icons.warning_amber_rounded), findsOneWidget);
    expect(find.text(t.permission.permanently_denied), findsOneWidget);
    expect(find.text(t.permission.open_settings), findsOneWidget);

    await tester.tap(find.text(t.permission.open_settings));
    await tester.pumpAndSettle();
    expect(service.openSettingsCalls, 1);
  });

  testWidgets('al reanudar la app vuelve a comprobar el permiso',
      (tester) async {
    final service = FakePermissionService()
      ..checkResult = PermissionState.denied;

    await tester.pumpWidget(_wrap(PermissionScreen(permissionService: service)));
    await tester.pumpAndSettle();
    expect(service.checkCalls, 1);

    tester.binding.handleAppLifecycleStateChanged(AppLifecycleState.resumed);
    await tester.pumpAndSettle();

    expect(service.checkCalls, 2);
  });

  testWidgets('si el permiso ya está concedido navega directo a home',
      (tester) async {
    final service = FakePermissionService()
      ..checkResult = PermissionState.granted;

    await tester.pumpWidget(_wrap(PermissionScreen(permissionService: service)));
    await tester.pumpAndSettle();

    expect(find.text('home'), findsOneWidget);
  });
}
