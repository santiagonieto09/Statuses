import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/ui/screens/saved_statuses_screen.dart';
import 'package:statuses/ui/screens/status_detail_screen.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/ui/theme/dark_theme.dart';
import 'package:statuses/ui/widgets/empty_state.dart';
import 'package:statuses/ui/widgets/shimmer_loading.dart';
import 'package:statuses/ui/widgets/status_thumbnail_card.dart';
import 'package:statuses/utils/file_utils.dart';

import '../../mocks.dart';

class _FakeDownloadNotifier extends DownloadNotifier {
  _FakeDownloadNotifier({List<StatusFile>? statuses, this.loading = false})
      : statuses = statuses ?? [];

  List<StatusFile> statuses;
  bool loading;
  int loadCalls = 0;
  int deleteCalls = 0;
  final List<String> deleted = [];

  @override
  List<StatusFile> get savedStatuses => statuses;

  @override
  bool get isSavedLoading => loading;

  @override
  bool get hasSaved => statuses.isNotEmpty;

  @override
  Set<String> get savedFilePaths => statuses.map((s) => s.fileName).toSet();

  @override
  Future<void> loadSavedStatuses() async {
    loadCalls++;
  }

  @override
  Future<void> deleteSavedStatuses(List<String> paths) async {
    deleteCalls++;
    deleted.addAll(paths);
  }
}

Widget _wrap(
  _FakeDownloadNotifier downloadNotifier,
  StatusNotifier statusNotifier, {
  ThemeData? theme,
}) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<DownloadNotifier>.value(value: downloadNotifier),
      ChangeNotifierProvider<StatusNotifier>.value(value: statusNotifier),
    ],
    child: localizedApp(
      const Scaffold(body: SavedStatusesScreen()),
      theme: theme,
    ),
  );
}

List<StatusFile> _savedFiles() => [
      createTestStatus(
        filePath: '/saved/foto.jpg',
        fileName: 'foto.jpg',
        lastModified: DateTime(2024, 1, 2),
      ),
      createTestStatus(
        filePath: '/saved/clip.mp4',
        fileName: 'clip.mp4',
        extension: '.mp4',
        mediaType: MediaType.video,
        lastModified: DateTime(2024, 1, 1),
      ),
    ];

void main() {
  final t = AppLocale.en.translations;
  late FakeStatusRepository repo;
  late StatusNotifier statusNotifier;

  setUpAll(() async {
    await initializeDateFormatting('en', null);
    await initializeDateFormatting('es', null);
  });

  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocaleSettings.setLocaleSync(AppLocale.en);
    repo = FakeStatusRepository();
    statusNotifier = StatusNotifier(repo);
  });

  testWidgets('muestra el shimmer mientras carga', (tester) async {
    final notifier =
        _FakeDownloadNotifier(statuses: _savedFiles(), loading: true);

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pump(const Duration(milliseconds: 100));

    expect(find.byType(ShimmerLoading), findsOneWidget);
    expect(notifier.loadCalls, 1);
  });

  testWidgets('sin guardados muestra el estado vacío', (tester) async {
    final notifier = _FakeDownloadNotifier();

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    expect(find.byType(EmptyState), findsOneWidget);
    expect(find.text(t.saved.empty_title), findsOneWidget);
    expect(find.byIcon(Icons.download_rounded), findsWidgets);
  });

  testWidgets('con filtro sin resultados muestra el vacío filtrado',
      (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());
    statusNotifier.setFilterMode(FilterMode.video);
    notifier.statuses = [createTestStatus(fileName: 'solo.jpg')];

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    expect(find.text(t.saved.empty_filtered_title), findsOneWidget);
    expect(find.byIcon(Icons.filter_list_off_rounded), findsOneWidget);
  });

  testWidgets('muestra la cuadrícula y filtra por tipo', (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    expect(find.byType(StatusThumbnailCard), findsNWidgets(2));

    statusNotifier.setFilterMode(FilterMode.photo);
    await tester.pumpAndSettle();
    expect(find.byType(StatusThumbnailCard), findsOneWidget);

    statusNotifier.setFilterMode(FilterMode.video);
    await tester.pumpAndSettle();
    expect(find.byType(StatusThumbnailCard), findsOneWidget);
  });

  testWidgets('muestra la lista cuando el modo es lista', (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());
    statusNotifier.setViewMode(ViewMode.list);

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    expect(find.byType(StatusListItem), findsNWidgets(2));
  });

  testWidgets('long press abre la barra de selección', (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    await tester.longPress(find.byType(StatusThumbnailCard).first);
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('selectionBar')), findsOneWidget);
    expect(find.text(t.saved.selected_count(count: 1)), findsOneWidget);
    expect(find.text(t.saved.select_all), findsOneWidget);
    expect(find.text(t.saved.deselect_all), findsOneWidget);
  });

  testWidgets('la barra de selección no desborda en pantallas estrechas',
      (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    LocaleSettings.setLocaleSync(AppLocale.es);

    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    await tester.longPress(find.byType(StatusThumbnailCard).at(1));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('selectionBar')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('el subtítulo de la lista no desborda en pantallas estrechas',
      (tester) async {
    tester.view.physicalSize = const Size(360, 720);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    LocaleSettings.setLocaleSync(AppLocale.es);
    statusNotifier.setViewMode(ViewMode.list);

    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    expect(find.byType(StatusListItem), findsNWidgets(2));
    expect(tester.takeException(), isNull);
  });

  testWidgets('seleccionar en horizontal no desborda', (tester) async {
    tester.view.physicalSize = const Size(800, 360);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    LocaleSettings.setLocaleSync(AppLocale.es);

    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    await tester.longPress(find.byType(StatusThumbnailCard).at(1));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('selectionBar')), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('seleccionar y abrir el diálogo no desborda en apaisado real',
      (tester) async {
    // Métricas del dispositivo: 1080x2460 @ 440 dpi (392,7 x 894,5 lógicos).
    tester.view.physicalSize = const Size(894, 393);
    tester.view.devicePixelRatio = 1.0;
    tester.platformDispatcher.textScaleFactorTestValue = 1.1;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    LocaleSettings.setLocaleSync(AppLocale.en);

    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    await tester.longPress(find.byType(StatusThumbnailCard).at(1));
    await tester.pumpAndSettle();
    expect(tester.takeException(), isNull);

    await tester.tap(find.byIcon(Icons.delete_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text(t.saved.delete_title), findsOneWidget);
    expect(tester.takeException(), isNull);
  });

  testWidgets('en modo oscuro el borrado usa #BF1B1B y texto blanco',
      (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(
      _wrap(notifier, statusNotifier, theme: DarkTheme.theme),
    );
    await tester.pumpAndSettle();

    await tester.longPress(find.byType(StatusThumbnailCard).first);
    await tester.pumpAndSettle();

    final trashButton = tester.widget<IconButton>(
      find.widgetWithIcon(IconButton, Icons.delete_rounded).first,
    );
    expect(trashButton.color, AppColors.error);

    await tester.tap(find.byIcon(Icons.delete_rounded).first);
    await tester.pumpAndSettle();

    final button = tester.widget<FilledButton>(find.byType(FilledButton));
    expect(
      button.style!.backgroundColor!.resolve(<WidgetState>{}),
      AppColors.error,
    );
    expect(
      button.style!.foregroundColor!.resolve(<WidgetState>{}),
      AppColors.onError,
    );

    final dialogIcon = tester.widget<Icon>(
      find.byIcon(Icons.delete_forever_rounded),
    );
    expect(dialogIcon.color, AppColors.error);
    final dialog = tester.widget<AlertDialog>(find.byType(AlertDialog));
    expect(dialog.backgroundColor, AppColors.darkPopupMenu);
    expect(tester.takeException(), isNull);
  });

  testWidgets('seleccionar todo y deseleccionar todo', (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(StatusThumbnailCard).first);
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.saved.select_all));
    await tester.pumpAndSettle();
    expect(find.text(t.saved.selected_count(count: 2)), findsOneWidget);

    await tester.tap(find.text(t.saved.deselect_all));
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selectionBar')), findsNothing);
  });

  testWidgets('cancelar la selección cierra la barra', (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(StatusThumbnailCard).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.close_rounded));
    await tester.pumpAndSettle();

    expect(find.byKey(const ValueKey('selectionBar')), findsNothing);
  });

  testWidgets('tocar un elemento seleccionado lo desmarca', (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(StatusThumbnailCard).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byType(StatusThumbnailCard).first);
    await tester.pumpAndSettle();
    expect(find.byKey(const ValueKey('selectionBar')), findsNothing);
  });

  testWidgets('el diálogo de borrado se puede cancelar', (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(StatusThumbnailCard).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_rounded).first);
    await tester.pumpAndSettle();
    expect(find.text(t.saved.delete_title), findsOneWidget);

    await tester.tap(find.text(t.saved.cancel));
    await tester.pumpAndSettle();
    expect(notifier.deleteCalls, 0);
    expect(find.byKey(const ValueKey('selectionBar')), findsOneWidget);
  });

  testWidgets('confirmar el borrado elimina los seleccionados', (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();
    await tester.longPress(find.byType(StatusThumbnailCard).first);
    await tester.pumpAndSettle();

    await tester.tap(find.byIcon(Icons.delete_rounded).first);
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.saved.delete));
    await tester.pumpAndSettle();

    expect(notifier.deleteCalls, 1);
    expect(notifier.deleted, ['/saved/foto.jpg']);
    expect(find.byKey(const ValueKey('selectionBar')), findsNothing);
  });

  testWidgets('tocar sin selección abre el detalle', (tester) async {
    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    await tester.tap(find.byType(StatusThumbnailCard).first);
    await tester.pumpAndSettle();

    expect(find.byType(StatusDetailScreen), findsOneWidget);
  });

  testWidgets('usa 5 columnas en pantallas anchas', (tester) async {
    tester.view.physicalSize = const Size(800, 600);
    tester.view.devicePixelRatio = 1.0;
    addTearDown(tester.view.resetPhysicalSize);
    addTearDown(tester.view.resetDevicePixelRatio);

    final notifier = _FakeDownloadNotifier(statuses: _savedFiles());

    await tester.pumpWidget(_wrap(notifier, statusNotifier));
    await tester.pumpAndSettle();

    final grid = tester.widget<SliverGrid>(find.byType(SliverGrid));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
    expect(delegate.crossAxisCount, 5);
  });
}
