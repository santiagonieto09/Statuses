import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/app.dart';
import 'package:statuses/data/repositories/sticker_repository.dart';
import 'package:statuses/data/repositories/document_repository.dart';
import 'package:statuses/data/services/permission_service.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/providers/document_notifier.dart';
import 'package:statuses/providers/locale_notifier.dart';
import 'package:statuses/providers/notification_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/providers/sticker_notifier.dart';
import 'package:statuses/providers/theme_notifier.dart';
import 'package:statuses/ui/screens/app_shell.dart';
import 'package:statuses/ui/screens/help_screen.dart';
import 'package:statuses/ui/screens/permission_screen.dart';
import 'package:statuses/ui/screens/settings_screen.dart';
import 'package:statuses/ui/theme/app_theme.dart';

import 'mocks.dart';

class _AppHarness {
  _AppHarness({
    ThemeMode themeMode = ThemeMode.light,
    this.initialPermissionState = PermissionState.granted,
  })  : themeNotifier = ThemeNotifier(initialMode: themeMode),
        localeNotifier = LocaleNotifier(initialLocale: AppLocale.en),
        statusNotifier = StatusNotifier(FakeStatusRepository());

  final PermissionState initialPermissionState;
  final ThemeNotifier themeNotifier;
  final LocaleNotifier localeNotifier;
  final StatusNotifier statusNotifier;
  late final StickerNotifier stickerNotifier = StickerNotifier(
    StickerRepository(stickerPaths: const []),
  );
  late final DocumentNotifier documentNotifier = DocumentNotifier(
    DocumentRepository(documentPaths: const []),
    enableWatching: false,
  );
  late final DownloadNotifier downloadNotifier =
      DownloadNotifier(service: FakeDownloadService());
  late final NotificationNotifier notificationNotifier = NotificationNotifier(
    statusNotifier,
    service: FakeNotificationService(),
  );

  Widget build() {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeNotifier>.value(value: themeNotifier),
        ChangeNotifierProvider<LocaleNotifier>.value(value: localeNotifier),
        ChangeNotifierProvider<StatusNotifier>.value(value: statusNotifier),
        ChangeNotifierProvider<StickerNotifier>.value(value: stickerNotifier),
        ChangeNotifierProvider<DocumentNotifier>.value(value: documentNotifier),
        ChangeNotifierProvider<DownloadNotifier>.value(value: downloadNotifier),
        ChangeNotifierProvider<NotificationNotifier>.value(
          value: notificationNotifier,
        ),
      ],
      child: TranslationProvider(
        child: StatusesApp(
          initialPermissionState: initialPermissionState,
        ),
      ),
    );
  }

  void dispose() {
    downloadNotifier.dispose();
    notificationNotifier.dispose();
    statusNotifier.dispose();
    stickerNotifier.dispose();
    documentNotifier.dispose();
    localeNotifier.dispose();
  }
}

void main() {
  final t = AppLocale.en.translations;
  late _AppHarness harness;

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocaleSettings.setLocaleSync(AppLocale.en);
    PackageInfo.setMockInitialValues(
      appName: 'Statuses',
      packageName: 'com.statuses.statuses',
      version: '1.10.0',
      buildNumber: '1',
      buildSignature: '',
    );
  });

  tearDown(() {
    harness.dispose();
  });

  testWidgets('arranca y navega a la pantalla principal', (tester) async {
    harness = _AppHarness();

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    expect(find.byType(AppShell), findsOneWidget);
    expect(find.text(t.nav.statuses), findsWidgets);
  });

  testWidgets('arranca directamente en permisos si falta acceso',
      (tester) async {
    harness = _AppHarness(
      initialPermissionState: PermissionState.denied,
    );

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    expect(find.byType(PermissionScreen), findsOneWidget);
    expect(find.text(t.permission.title), findsOneWidget);
  });

  testWidgets('usa el tema oscuro configurado', (tester) async {
    harness = _AppHarness(themeMode: ThemeMode.dark);

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    final app = tester.widget<MaterialApp>(find.byType(MaterialApp));
    expect(app.themeMode, ThemeMode.dark);
    expect(app.themeAnimationDuration, Duration.zero);
  });

  testWidgets('el menú de ajustes usa el fondo oscuro principal',
      (tester) async {
    harness = _AppHarness(themeMode: ThemeMode.dark);

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();
    await tester.tap(find.byTooltip(t.nav.more_options));
    await tester.pumpAndSettle();

    final menu = tester.widget<PopupMenuButton<int>>(
      find.byType(PopupMenuButton<int>),
    );
    expect(menu.color, AppColors.darkPopupMenu);
    expect(
      menu.color!.computeLuminance(),
      greaterThan(AppColors.darkBg.computeLuminance()),
    );
    expect(find.byIcon(Icons.settings_outlined), findsNothing);
  });

  testWidgets('la ruta de ajustes abre la pantalla', (tester) async {
    harness = _AppHarness();
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/settings');
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
  });

  testWidgets('el menú superior abre Ajustes', (tester) async {
    harness = _AppHarness();
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    final menuButton = find.byTooltip(t.nav.more_options);
    await tester.tap(menuButton);
    await tester.pumpAndSettle();
    expect(find.text(t.settings.title), findsOneWidget);

    final buttonRect = tester.getRect(menuButton);
    final menuItemRect = tester.getRect(find.text(t.settings.title));
    expect(menuItemRect.top, greaterThanOrEqualTo(buttonRect.bottom + 8));

    await tester.tapAt(buttonRect.center);
    await tester.pumpAndSettle();
    expect(find.text(t.settings.title), findsNothing);

    await tester.tap(menuButton);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.title));
    await tester.pumpAndSettle();

    expect(find.byType(SettingsScreen), findsOneWidget);
    expect(find.text(t.settings.title), findsOneWidget);
  });

  testWidgets('la ruta de ayuda abre la pantalla', (tester) async {
    harness = _AppHarness();
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    tester.state<NavigatorState>(find.byType(Navigator)).pushNamed('/help');
    await tester.pumpAndSettle();

    expect(find.byType(HelpScreen), findsOneWidget);
  });

  testWidgets('la ruta de permisos recibe el estado', (tester) async {
    harness = _AppHarness();
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    tester
        .state<NavigatorState>(find.byType(Navigator))
        .pushNamed('/permission', arguments: PermissionState.denied);
    await tester.pumpAndSettle();

    expect(find.byType(PermissionScreen), findsOneWidget);
  });

  testWidgets(
      'volver de Ajustes no reactiva el teclado en Novedades tras ocultar Documentos',
      (tester) async {
    harness = _AppHarness();
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.nav.documents));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(SearchBar));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isTrue);

    await tester.tap(find.byTooltip(t.nav.more_options));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.title));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    // El teclado puede ocultarse sin que el campo de búsqueda pierda el foco.
    tester.testTextInput.hide();
    await tester.pump();

    await tester.tap(find.text(t.nav.statuses));
    await tester.pumpAndSettle();
    expect(tester.testTextInput.isVisible, isFalse);

    await tester.tap(find.byTooltip(t.nav.more_options));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.title));
    await tester.pumpAndSettle();
    await tester.pageBack();
    await tester.pumpAndSettle();

    expect(tester.testTextInput.isVisible, isFalse);
  });
}
