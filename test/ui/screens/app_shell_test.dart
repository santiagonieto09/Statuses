import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/data/models/sticker_file.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/providers/document_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/providers/sticker_notifier.dart';
import 'package:statuses/providers/theme_notifier.dart';
import 'package:statuses/data/repositories/sticker_repository.dart';
import 'package:statuses/data/repositories/document_repository.dart';
import 'package:statuses/ui/screens/app_shell.dart';
import '../../mocks.dart';

Widget createTestApp({StickerRepository? stickerRepository}) {
  final repo = FakeStatusRepository();
  return TranslationProvider(
    child: MaterialApp(
      locale: const Locale('en'),
      home: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeNotifier()),
          ChangeNotifierProvider(create: (_) => StatusNotifier(repo)),
          ChangeNotifierProvider(
            create: (_) => StickerNotifier(
              stickerRepository ?? StickerRepository(stickerPaths: const []),
              enableWatching: false,
            ),
          ),
          ChangeNotifierProvider(
            create: (_) => DocumentNotifier(
              DocumentRepository(documentPaths: const []),
              enableWatching: false,
            ),
          ),
          ChangeNotifierProvider(
            create: (_) => DownloadNotifier(service: FakeDownloadService()),
          ),
        ],
        child: const AppShell(),
      ),
    ),
  );
}

Widget _createTestAppWithDocuments(DocumentNotifier notifier) {
  final statusRepository = FakeStatusRepository();
  return TranslationProvider(
    child: MaterialApp(
      locale: const Locale('en'),
      home: MultiProvider(
        providers: [
          ChangeNotifierProvider(create: (_) => ThemeNotifier()),
          ChangeNotifierProvider(
            create: (_) => StatusNotifier(statusRepository),
          ),
          ChangeNotifierProvider(
            create: (_) => StickerNotifier(
              StickerRepository(stickerPaths: const []),
              enableWatching: false,
            ),
          ),
          ChangeNotifierProvider(
            create: (_) => notifier,
          ),
          ChangeNotifierProvider(
            create: (_) => DownloadNotifier(service: FakeDownloadService()),
          ),
        ],
        child: const AppShell(),
      ),
    ),
  );
}

class _CountingDocumentNotifier extends DocumentNotifier {
  _CountingDocumentNotifier()
      : super(
          DocumentRepository(documentPaths: const []),
          enableWatching: false,
        );

  int loadCount = 0;

  @override
  Future<void> loadDocuments({bool forceRefresh = false}) async {
    loadCount++;
  }
}

void main() {
  setUp(() {
    SharedPreferences.setMockInitialValues({});
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  testWidgets('AppShell displays bottom NavigationBar', (tester) async {
    await tester.pumpWidget(createTestApp());

    expect(find.byType(NavigationBar), findsOneWidget);
    expect(find.byType(NavigationDestination), findsNWidgets(4));
  });

  testWidgets('NavigationBar has updates, saved, stickers, and documents tabs',
      (tester) async {
    final t = AppLocale.en.translations;
    await tester.pumpWidget(createTestApp());

    expect(find.text(t.nav.statuses), findsOneWidget);
    expect(find.text(t.nav.saved), findsOneWidget);
    expect(find.text(t.nav.stickers), findsOneWidget);
    expect(find.text(t.nav.documents), findsOneWidget);
  });

  testWidgets('documents scan starts only after opening the Documents tab',
      (tester) async {
    final notifier = _CountingDocumentNotifier();
    await tester.pumpWidget(_createTestAppWithDocuments(notifier));
    expect(notifier.loadCount, 0);

    await tester.tap(find.text(AppLocale.en.translations.nav.documents));
    await tester.pumpAndSettle();
    expect(notifier.loadCount, 1);
  });

  testWidgets('Stickers tab is separate from the status filters',
      (tester) async {
    final t = AppLocale.en.translations;
    await tester.pumpWidget(createTestApp());
    await tester.pumpAndSettle();

    await tester.tap(find.text(t.nav.stickers));
    await tester.pumpAndSettle();

    expect(find.text(t.stickers.empty_title), findsOneWidget);
    expect(find.text(t.stickers.audio_notice), findsOneWidget);
    expect(find.text(t.filter.all), findsNothing);
  });

  testWidgets('sticker scan starts only after opening the Stickers tab',
      (tester) async {
    final repository = _CountingStickerRepository();
    final t = AppLocale.en.translations;

    await tester.pumpWidget(createTestApp(stickerRepository: repository));
    await tester.pumpAndSettle();
    expect(repository.loadCount, 0);

    await tester.tap(find.text(t.nav.stickers));
    await tester.pumpAndSettle();
    expect(repository.loadCount, 1);

    await tester.tap(find.text(t.nav.statuses));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.nav.stickers));
    await tester.pumpAndSettle();
    expect(repository.loadCount, 1);
  });

  testWidgets('settings are available from the overflow menu', (tester) async {
    await tester.pumpWidget(createTestApp());

    expect(find.byIcon(Icons.more_vert), findsOneWidget);
    await tester.tap(find.byIcon(Icons.more_vert));
    await tester.pumpAndSettle();

    expect(find.text(AppLocale.en.translations.settings.title), findsOneWidget);
    expect(find.byIcon(Icons.settings_outlined), findsNothing);
  });

  test('Spanish settings title is Ajustes', () {
    expect(AppLocale.es.translations.settings.title, 'Ajustes');
  });
}

class _CountingStickerRepository extends StickerRepository {
  int loadCount = 0;

  _CountingStickerRepository() : super(stickerPaths: const []);

  @override
  Future<List<StickerFile>> loadStickers({
    StickerScanProgress? onProgress,
    void Function(List<StickerFile>)? onCached,
  }) async {
    loadCount++;
    return const [];
  }
}
