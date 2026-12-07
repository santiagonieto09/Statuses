import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/ui/screens/status_detail_screen.dart';
import 'package:statuses/ui/screens/status_grid_screen.dart';
import 'package:statuses/ui/screens/status_list_screen.dart';
import 'package:statuses/ui/widgets/empty_state.dart';
import 'package:statuses/ui/widgets/status_thumbnail_card.dart';
import 'package:statuses/utils/file_utils.dart';

import '../../mocks.dart';

class _FakeStatusNotifier extends StatusNotifier {
  _FakeStatusNotifier({
    List<StatusFile>? statuses,
    this.loading = false,
  })  : statuses = statuses ?? [],
        super(FakeStatusRepository());

  @override
  final List<StatusFile> statuses;
  final bool loading;
  int refreshes = 0;
  int grants = 0;

  @override
  bool get isLoading => loading;

  @override
  int get statusCount => statuses.length;

  @override
  List<StatusFile> get filteredStatuses => statuses;

  @override
  Future<void> refresh() async {
    refreshes++;
  }

  @override
  Future<bool> grantSafPermission() async {
    grants++;
    return true;
  }
}

Widget _wrap(StatusNotifier statusNotifier, Widget screen) {
  return MultiProvider(
    providers: [
      ChangeNotifierProvider<StatusNotifier>.value(value: statusNotifier),
      ChangeNotifierProvider<DownloadNotifier>(
        create: (_) => DownloadNotifier(service: FakeDownloadService()),
      ),
    ],
    child: localizedApp(Scaffold(body: screen)),
  );
}

List<StatusFile> _statuses() => [
      createTestStatus(fileName: 'foto.jpg'),
      createTestStatus(
        fileName: 'clip.mp4',
        extension: '.mp4',
        mediaType: MediaType.video,
      ),
    ];

void main() {
  final t = AppLocale.en.translations;

  setUpAll(() async {
    await initializeDateFormatting('en', null);
  });

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  group('StatusGridScreen', () {
    testWidgets('muestra el spinner mientras carga', (tester) async {
      final notifier = _FakeStatusNotifier(statuses: _statuses(), loading: true);

      await tester.pumpWidget(_wrap(notifier, const StatusGridScreen()));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
      expect(find.byType(StatusThumbnailCard), findsNothing);
    });

    testWidgets('estado vacío sin SAF', (tester) async {
      final notifier = _FakeStatusNotifier();

      await tester.pumpWidget(_wrap(notifier, const StatusGridScreen()));

      expect(find.byType(EmptyState), findsOneWidget);
      expect(find.byIcon(Icons.folder_open_rounded), findsNothing);
    });

    testWidgets('estado vacío con botón SAF', (tester) async {
      final notifier = _FakeStatusNotifier();

      await tester.pumpWidget(
        _wrap(notifier, const StatusGridScreen(needsSafFallback: true)),
      );

      await tester.tap(find.text(t.empty.saf_button));
      await tester.pump();

      expect(notifier.grants, 1);
    });

    testWidgets('en vertical usa 3 columnas', (tester) async {
      tester.view.physicalSize = const Size(400, 800);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final notifier = _FakeStatusNotifier(statuses: _statuses());

      await tester.pumpWidget(_wrap(notifier, const StatusGridScreen()));
      await tester.pump();

      final grid = tester.widget<GridView>(find.byType(GridView));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 3);
      expect(find.byType(StatusThumbnailCard), findsNWidgets(2));
    });

    testWidgets('en horizontal usa 5 columnas', (tester) async {
      tester.view.physicalSize = const Size(1200, 600);
      tester.view.devicePixelRatio = 1.0;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final notifier = _FakeStatusNotifier(statuses: _statuses());

      await tester.pumpWidget(_wrap(notifier, const StatusGridScreen()));
      await tester.pump();

      final grid = tester.widget<GridView>(find.byType(GridView));
      final delegate =
          grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;
      expect(delegate.crossAxisCount, 5);
    });

    testWidgets('tocar una tarjeta abre el detalle', (tester) async {
      final notifier = _FakeStatusNotifier(statuses: _statuses());

      await tester.pumpWidget(_wrap(notifier, const StatusGridScreen()));
      await tester.pump();

      await tester.tap(find.byType(StatusThumbnailCard).first);
      await tester.pumpAndSettle();

      expect(find.byType(StatusDetailScreen), findsOneWidget);
    });

    testWidgets('pull to refresh recarga', (tester) async {
      final notifier = _FakeStatusNotifier(statuses: _statuses());

      await tester.pumpWidget(_wrap(notifier, const StatusGridScreen()));
      await tester.pump();

      await tester.fling(find.byType(GridView), const Offset(0, 300), 1000);
      await tester.pumpAndSettle();

      expect(notifier.refreshes, 1);
    });
  });

  group('StatusListScreen', () {
    testWidgets('muestra el spinner mientras carga', (tester) async {
      final notifier = _FakeStatusNotifier(statuses: _statuses(), loading: true);

      await tester.pumpWidget(_wrap(notifier, const StatusListScreen()));

      expect(find.byType(CircularProgressIndicator), findsOneWidget);
    });

    testWidgets('estado vacío con botón SAF', (tester) async {
      final notifier = _FakeStatusNotifier();

      await tester.pumpWidget(
        _wrap(notifier, const StatusListScreen(needsSafFallback: true)),
      );

      expect(find.byType(EmptyState), findsOneWidget);
      await tester.tap(find.text(t.empty.saf_button));
      await tester.pump();
      expect(notifier.grants, 1);
    });

    testWidgets('lista los estados y abre el detalle', (tester) async {
      final notifier = _FakeStatusNotifier(statuses: _statuses());

      await tester.pumpWidget(_wrap(notifier, const StatusListScreen()));
      await tester.pump();

      expect(find.byType(StatusListItem), findsNWidgets(2));

      await tester.tap(find.byType(StatusListItem).first);
      await tester.pumpAndSettle();

      expect(find.byType(StatusDetailScreen), findsOneWidget);
    });

    testWidgets('pull to refresh recarga', (tester) async {
      final notifier = _FakeStatusNotifier(statuses: _statuses());

      await tester.pumpWidget(_wrap(notifier, const StatusListScreen()));
      await tester.pump();

      await tester.fling(find.byType(ListView), const Offset(0, 300), 1000);
      await tester.pumpAndSettle();

      expect(notifier.refreshes, 1);
    });
  });
}
