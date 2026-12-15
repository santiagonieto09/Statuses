import 'dart:async';

import 'package:intl/date_symbol_data_local.dart';
import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:statuses/data/models/sticker_file.dart';
import 'package:statuses/data/repositories/sticker_repository.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/providers/sticker_notifier.dart';
import 'package:statuses/ui/screens/sticker_screen.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/ui/theme/dark_theme.dart';
import 'package:statuses/ui/theme/light_theme.dart';
import 'package:statuses/ui/widgets/app_loading_state.dart';

import '../../mocks.dart';

void main() {
  setUpAll(() async {
    await initializeDateFormatting('en', null);
  });

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
  });

  testWidgets('shows the shared loading state on first access', (tester) async {
    final repository = _PendingStickerRepository();
    final notifier = StickerNotifier(repository, enableWatching: false);
    final statusNotifier = StatusNotifier(FakeStatusRepository());
    addTearDown(notifier.dispose);
    addTearDown(statusNotifier.dispose);

    final load = notifier.loadStickers();
    await tester.pumpWidget(
      _stickerScreenApp(notifier, statusNotifier, theme: LightTheme.theme),
    );
    await tester.pump();

    expect(find.byType(AppLoadingState), findsOneWidget);
    expect(
        find.text(AppLocale.en.translations.stickers.loading), findsOneWidget);
    final spinner = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(spinner.color, isNull);
    expect(LightTheme.theme.progressIndicatorTheme.color, AppColors.primary);

    repository.complete();
    await load;
    await tester.pumpAndSettle();
  });

  testWidgets('shows partial stickers while the initial scan continues',
      (tester) async {
    final sticker = StickerFile(
      filePath: '/missing/sticker.webp',
      fileName: 'sticker.webp',
      fileSize: 1,
      lastModified: DateTime(2024),
      isAnimated: false,
      contentHash: 'sticker-hash',
    );
    final repository = _ProgressStickerRepository(sticker);
    final notifier = StickerNotifier(repository, enableWatching: false);
    final statusNotifier = StatusNotifier(FakeStatusRepository());
    final load = notifier.loadStickers();
    addTearDown(notifier.dispose);
    addTearDown(statusNotifier.dispose);

    await tester.pumpWidget(_stickerScreenApp(notifier, statusNotifier));
    await tester.pump();

    expect(find.byType(GridView), findsOneWidget);
    expect(find.byType(LinearProgressIndicator), findsOneWidget);
    expect(find.byType(CircularProgressIndicator), findsNothing);
    expect(
      find.text(AppLocale.en.translations.stickers.scanned_count(count: 100)),
      findsOneWidget,
    );

    repository.complete();
    await load;
    await tester.pump();
  });

  testWidgets('builds a large sticker collection lazily', (tester) async {
    final stickers = List.generate(
      2500,
      (index) => StickerFile(
        filePath: '/missing/sticker_$index.webp',
        fileName: 'sticker_$index.webp',
        fileSize: 1,
        lastModified: DateTime(2024),
        isAnimated: false,
        contentHash: 'hash-$index',
      ),
    );
    final notifier = StickerNotifier(
      _StaticStickerRepository(stickers),
      enableWatching: false,
    );
    final statusNotifier = StatusNotifier(FakeStatusRepository());
    addTearDown(notifier.dispose);
    addTearDown(statusNotifier.dispose);
    await notifier.loadStickers();

    await tester.pumpWidget(_stickerScreenApp(notifier, statusNotifier));
    await tester.pump();

    expect(find.byType(GridView), findsOneWidget);
    expect(find.byType(Image).evaluate().length, lessThan(100));
  });

  testWidgets('dark sort menu uses the shared popup background',
      (tester) async {
    final notifier = StickerNotifier(
      _StaticStickerRepository(const []),
      enableWatching: false,
    );
    final statusNotifier = StatusNotifier(FakeStatusRepository());
    addTearDown(notifier.dispose);
    addTearDown(statusNotifier.dispose);
    await notifier.loadStickers();

    await tester.pumpWidget(
      _stickerScreenApp(notifier, statusNotifier, theme: DarkTheme.theme),
    );

    final dropdown = tester.widget<DropdownButton<StickerSortOrder>>(
      find.byType(DropdownButton<StickerSortOrder>),
    );
    expect(dropdown.dropdownColor, AppColors.darkPopupMenu);
  });

  testWidgets('list view mode displays stickers as a list', (tester) async {
    final stickers = [
      StickerFile(
        filePath: '/missing/static.webp',
        fileName: 'static.webp',
        fileSize: 1024,
        lastModified: DateTime(2024),
        isAnimated: false,
        contentHash: 'static-hash',
      ),
      StickerFile(
        filePath: '/missing/animated.webp',
        fileName: 'animated.webp',
        fileSize: 2048,
        lastModified: DateTime(2025),
        isAnimated: true,
        contentHash: 'animated-hash',
      ),
    ];
    final stickerNotifier = StickerNotifier(
      _StaticStickerRepository(stickers),
      enableWatching: false,
    );
    final statusNotifier = StatusNotifier(FakeStatusRepository())
      ..setViewMode(ViewMode.list);
    addTearDown(stickerNotifier.dispose);
    addTearDown(statusNotifier.dispose);
    await stickerNotifier.loadStickers();

    await tester.pumpWidget(_stickerScreenApp(stickerNotifier, statusNotifier));

    expect(find.byType(GridView), findsNothing);
    expect(find.byType(ListTile), findsNWidgets(2));
    expect(find.text('static'), findsOneWidget);
    expect(find.text('animated'), findsOneWidget);
    expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);

    await tester.tap(find.text('static'));
    await tester.pumpAndSettle();
    expect(find.byType(StickerDetailScreen), findsOneWidget);
  });

  testWidgets('sticker detail centers and shares the selected sticker',
      (tester) async {
    final service = FakeDownloadService();
    final downloadNotifier = DownloadNotifier(service: service);
    addTearDown(downloadNotifier.dispose);
    final sticker = StickerFile(
      filePath: '/stickers/sticker.webp',
      fileName: 'sticker.webp',
      fileSize: 1,
      lastModified: DateTime(2024),
      isAnimated: false,
      contentHash: 'sticker-hash',
    );

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          locale: const Locale('en'),
          home: ChangeNotifierProvider<DownloadNotifier>.value(
            value: downloadNotifier,
            child: Scaffold(body: StickerDetailScreen(sticker: sticker)),
          ),
        ),
      ),
    );
    await tester.pump();

    final shareButton = find.byKey(const ValueKey('stickerShareButton'));
    expect(shareButton, findsOneWidget);
    expect(
      find.ancestor(of: shareButton, matching: find.byType(Center)),
      findsOneWidget,
    );
    final shareIcon = tester.widget<Icon>(
      find.descendant(
        of: shareButton,
        matching: find.byIcon(Icons.share_rounded),
      ),
    );
    expect(shareIcon.color, AppColors.mediaTextSoft);
    final shareLabel = tester.widget<Text>(
      find.descendant(
        of: shareButton,
        matching: find.text(AppLocale.en.translations.detail.share),
      ),
    );
    expect(shareLabel.style?.fontSize, 11);
    expect(shareLabel.style?.color, AppColors.mediaTextSoft);

    final detailScaffold = tester.widget<Scaffold>(
      find.descendant(
        of: find.byType(StickerDetailScreen),
        matching: find.byType(Scaffold),
      ),
    );
    expect(detailScaffold.backgroundColor, AppColors.mediaBackground);
    final appBar = tester.widget<AppBar>(
      find.descendant(
        of: find.byType(StickerDetailScreen),
        matching: find.byType(AppBar),
      ),
    );
    expect(appBar.backgroundColor, AppColors.mediaSurface);
    expect(appBar.foregroundColor, AppColors.mediaText);
    expect(find.text('sticker'), findsOneWidget);

    await tester.tap(shareButton);
    await tester.pump();
    expect(service.sharedFilePaths, [sticker.filePath]);
    expect(tester.takeException(), isNull);
  });
}

Widget _stickerScreenApp(
  StickerNotifier stickerNotifier,
  StatusNotifier statusNotifier, {
  ThemeData? theme,
}) {
  return TranslationProvider(
    child: MaterialApp(
      locale: const Locale('en'),
      theme: theme,
      home: MultiProvider(
        providers: [
          ChangeNotifierProvider<StickerNotifier>.value(value: stickerNotifier),
          ChangeNotifierProvider<StatusNotifier>.value(value: statusNotifier),
        ],
        child: const Scaffold(body: StickerScreen()),
      ),
    ),
  );
}

class _PendingStickerRepository extends StickerRepository {
  _PendingStickerRepository() : super(stickerPaths: const []);

  final Completer<List<StickerFile>> _completion =
      Completer<List<StickerFile>>();

  @override
  Future<List<StickerFile>> loadStickers({
    StickerScanProgress? onProgress,
    void Function(List<StickerFile>)? onCached,
  }) =>
      _completion.future;

  void complete() => _completion.complete(const []);
}

class _ProgressStickerRepository extends StickerRepository {
  _ProgressStickerRepository(this.sticker) : super(stickerPaths: const []);

  final StickerFile sticker;
  final Completer<List<StickerFile>> _completion =
      Completer<List<StickerFile>>();

  @override
  Future<List<StickerFile>> loadStickers({
    StickerScanProgress? onProgress,
    void Function(List<StickerFile>)? onCached,
  }) {
    onProgress?.call([sticker], 100);
    return _completion.future;
  }

  void complete() => _completion.complete([sticker]);
}

class _StaticStickerRepository extends StickerRepository {
  _StaticStickerRepository(this.stickers) : super(stickerPaths: const []);

  final List<StickerFile> stickers;

  @override
  Future<List<StickerFile>> loadStickers({
    StickerScanProgress? onProgress,
    void Function(List<StickerFile>)? onCached,
  }) async =>
      stickers;
}
