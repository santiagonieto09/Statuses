import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:package_info_plus/package_info_plus.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/providers/locale_notifier.dart';
import 'package:statuses/providers/notification_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/providers/theme_notifier.dart';
import 'package:statuses/ui/screens/help_screen.dart';
import 'package:statuses/ui/screens/settings_screen.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:url_launcher_platform_interface/link.dart';
import 'package:url_launcher_platform_interface/url_launcher_platform_interface.dart';

import '../../mocks.dart';

class _FakeUrlLauncher extends UrlLauncherPlatform {
  _FakeUrlLauncher({this.shouldLaunch = true});

  final bool shouldLaunch;
  String? launchedUrl;
  LaunchOptions? launchedOptions;

  @override
  LinkDelegate? get linkDelegate => null;

  @override
  Future<bool> launchUrl(String url, LaunchOptions options) async {
    launchedUrl = url;
    launchedOptions = options;
    return shouldLaunch;
  }
}

class _Harness {
  _Harness()
      : themeNotifier = ThemeNotifier(),
        localeNotifier = LocaleNotifier(initialLocale: AppLocale.en),
        statusNotifier = StatusNotifier(FakeStatusRepository()),
        service = FakeDownloadService();

  final ThemeNotifier themeNotifier;
  final LocaleNotifier localeNotifier;
  final StatusNotifier statusNotifier;
  final FakeDownloadService service;
  late final DownloadNotifier downloadNotifier =
      DownloadNotifier(service: service)
        ..attachStatusNotifier(statusNotifier);
  late final FakeNotificationService notificationService =
      FakeNotificationService();
  late final NotificationNotifier notificationNotifier = NotificationNotifier(
    statusNotifier,
    service: notificationService,
  );

  Widget build({ThemeData? theme}) {
    return MultiProvider(
      providers: [
        ChangeNotifierProvider<ThemeNotifier>.value(value: themeNotifier),
        ChangeNotifierProvider<LocaleNotifier>.value(value: localeNotifier),
        ChangeNotifierProvider<StatusNotifier>.value(value: statusNotifier),
        ChangeNotifierProvider<DownloadNotifier>.value(value: downloadNotifier),
        ChangeNotifierProvider<NotificationNotifier>.value(
          value: notificationNotifier,
        ),
      ],
      child: TranslationProvider(
        child: MaterialApp(
          theme: theme,
          locale: const Locale('en'),
          routes: {
            '/help': (_) => const HelpScreen(),
          },
          home: const SettingsScreen(),
        ),
      ),
    );
  }

  void dispose() {
    downloadNotifier.dispose();
    notificationNotifier.dispose();
    statusNotifier.dispose();
    localeNotifier.dispose();
  }
}

void main() {
  final t = AppLocale.en.translations;
  late _Harness harness;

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
    harness = _Harness();
  });

  tearDown(() {
    harness.dispose();
  });

  testWidgets('muestra las secciones y la versión', (tester) async {
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    expect(find.text(t.settings.appearance), findsWidgets);
    expect(find.text(t.settings.notifications), findsWidgets);

    await tester.scrollUntilVisible(
      find.text('1.10.0+1'),
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.pumpAndSettle();

    expect(find.text(t.settings.auto_save), findsWidgets);
    expect(find.text(t.settings.help), findsWidgets);
    expect(find.text(t.settings.about), findsWidgets);
    expect(find.text('1.10.0+1'), findsOneWidget);
  });

  testWidgets('el interruptor de tema alterna a oscuro', (tester) async {
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(SwitchListTile, t.settings.theme));
    await tester.pumpAndSettle();

    expect(harness.themeNotifier.themeMode, ThemeMode.dark);
    expect(find.text(t.settings.dark), findsOneWidget);
  });

  testWidgets('el tile de vista alterna entre lista y cuadrícula',
      (tester) async {
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(ListTile, t.settings.toggle_view));
    await tester.pumpAndSettle();
    expect(harness.statusNotifier.viewMode, ViewMode.list);

    await tester.tap(find.widgetWithText(ListTile, t.settings.toggle_view));
    await tester.pumpAndSettle();
    expect(harness.statusNotifier.viewMode, ViewMode.grid);
  });

  testWidgets('el tile de notificaciones activa el servicio', (tester) async {
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    await tester.tap(
      find.widgetWithText(SwitchListTile, t.settings.notifications),
    );
    await tester.pumpAndSettle();

    expect(harness.notificationNotifier.isEnabled, isTrue);
    expect(harness.notificationService.permissionRequests, 1);
    expect(find.text(t.settings.notification_active), findsOneWidget);

    await harness.notificationNotifier.disable();
    await tester.pumpAndSettle();
  });

  testWidgets('el centro de ayuda navega a la pantalla de ayuda',
      (tester) async {
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    final helpTile = find.text(t.settings.help_center);
    await tester.scrollUntilVisible(
      helpTile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(helpTile);
    await tester.pumpAndSettle();
    expect(find.byType(HelpScreen), findsOneWidget);
  });

  testWidgets('activar autoguardado muestra y cancela el aviso',
      (tester) async {
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    final tile =
        find.widgetWithText(SwitchListTile, t.settings.auto_save);
    await tester.tap(tile);
    await tester.pumpAndSettle();

    expect(find.text(t.settings.auto_save_warning_title), findsOneWidget);
    expect(tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,
        isNull);
    await tester.tap(find.text(t.saved.cancel));
    await tester.pumpAndSettle();

    expect(harness.downloadNotifier.autoSaveEnabled, isFalse);
  });

  testWidgets('el aviso de autoguardado usa el color de ajustes en oscuro',
      (tester) async {
    await tester.pumpWidget(harness.build(theme: ThemeData.dark()));
    await tester.pumpAndSettle();

    await tester.tap(
      find.widgetWithText(SwitchListTile, t.settings.auto_save),
    );
    await tester.pumpAndSettle();

    expect(
      tester.widget<AlertDialog>(find.byType(AlertDialog)).backgroundColor,
      AppColors.darkPopupMenu,
    );
  });

  testWidgets(
      'el desplegable del idioma usa el color de ajustes solo en oscuro',
      (tester) async {
    await tester.pumpWidget(harness.build(theme: ThemeData.light()));
    await tester.pumpAndSettle();

    var dropdown = tester.widget<DropdownButton<AppLocale>>(
      find.byType(DropdownButton<AppLocale>),
    );
    expect(dropdown.dropdownColor, isNull);

    await tester.pumpWidget(harness.build(theme: ThemeData.dark()));
    await tester.pumpAndSettle();

    dropdown = tester.widget<DropdownButton<AppLocale>>(
      find.byType(DropdownButton<AppLocale>),
    );
    expect(dropdown.dropdownColor, AppColors.darkPopupMenu);
  });

  testWidgets('confirmar el aviso activa el autoguardado', (tester) async {
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(
      SwitchListTile,
      t.settings.auto_save,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.settings.enable));
    await tester.pumpAndSettle();

    expect(harness.downloadNotifier.autoSaveEnabled, isTrue);

    await harness.downloadNotifier.toggleAutoSave(false);
    await tester.pumpAndSettle();
  });

  testWidgets('marcar no volver a mostrar guarda la preferencia',
      (tester) async {
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(
      SwitchListTile,
      t.settings.auto_save,
    ));
    await tester.pumpAndSettle();
    await tester.tap(find.byType(Checkbox));
    await tester.pump();
    await tester.tap(find.text(t.settings.enable));
    await tester.pumpAndSettle();

    expect(harness.downloadNotifier.autoSaveWarningDismissed, isTrue);

    await tester.tap(find.widgetWithText(
      SwitchListTile,
      t.settings.auto_save,
    ));
    await tester.pumpAndSettle();

    expect(find.text(t.settings.auto_save_warning_title), findsNothing);
    expect(harness.downloadNotifier.autoSaveEnabled, isFalse);
  });

  testWidgets('desactivar autoguardado no muestra aviso', (tester) async {
    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();
    await harness.downloadNotifier.toggleAutoSave(true);
    await tester.pumpAndSettle();

    await tester.tap(find.widgetWithText(
      SwitchListTile,
      t.settings.auto_save,
    ));
    await tester.pumpAndSettle();

    expect(find.text(t.settings.auto_save_warning_title), findsNothing);
    expect(harness.downloadNotifier.autoSaveEnabled, isFalse);
  });

  testWidgets('invitar amigos abre la sección de releases en el navegador',
      (tester) async {
    final previousLauncher = UrlLauncherPlatform.instance;
    final launcher = _FakeUrlLauncher();
    UrlLauncherPlatform.instance = launcher;
    addTearDown(() => UrlLauncherPlatform.instance = previousLauncher);

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    final inviteTile = find.text(t.settings.invite_friends);
    await tester.scrollUntilVisible(
      inviteTile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    expect(
      find.descendant(
        of: find.widgetWithText(ListTile, t.settings.invite_friends),
        matching: find.byIcon(Icons.group_add_rounded),
      ),
      findsOneWidget,
    );
    await tester.tap(inviteTile);
    await tester.pumpAndSettle();

    expect(launcher.launchedUrl, AppConstants.releasesUrl);
    expect(
      launcher.launchedOptions?.mode,
      PreferredLaunchMode.externalApplication,
    );
  });

  testWidgets('muestra un aviso si no se puede abrir el enlace de descarga',
      (tester) async {
    final previousLauncher = UrlLauncherPlatform.instance;
    UrlLauncherPlatform.instance = _FakeUrlLauncher(shouldLaunch: false);
    addTearDown(() => UrlLauncherPlatform.instance = previousLauncher);

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    final inviteTile = find.text(t.settings.invite_friends);
    await tester.scrollUntilVisible(
      inviteTile,
      200,
      scrollable: find.byType(Scrollable).first,
    );
    await tester.tap(inviteTile);
    await tester.pumpAndSettle();

    expect(find.text(t.settings.invite_friends_error), findsOneWidget);
    await tester.pump(const Duration(seconds: 5));
    await tester.pumpAndSettle();
  });

  testWidgets('en pantallas anchas limita el ancho del contenido',
      (tester) async {
    tester.view.physicalSize = const Size(1200, 800);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    await tester.pumpWidget(harness.build());
    await tester.pumpAndSettle();

    expect(find.byType(ConstrainedBox), findsWidgets);
  });
}
