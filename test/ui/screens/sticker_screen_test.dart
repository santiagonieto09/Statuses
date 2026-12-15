import 'dart:async';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:statuses/data/models/sticker_file.dart';
import 'package:statuses/data/repositories/sticker_repository.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/sticker_notifier.dart';
import 'package:statuses/ui/screens/sticker_screen.dart';

void main() {
  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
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
    final load = notifier.loadStickers();

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          locale: const Locale('en'),
          home: ChangeNotifierProvider.value(
            value: notifier,
            child: const Scaffold(body: StickerScreen()),
          ),
        ),
      ),
    );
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
    notifier.dispose();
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
    addTearDown(notifier.dispose);
    await notifier.loadStickers();

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          locale: const Locale('en'),
          home: Scaffold(
            body: ChangeNotifierProvider.value(
              value: notifier,
              child: const StickerScreen(),
            ),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(GridView), findsOneWidget);
    expect(find.byType(Image).evaluate().length, lessThan(100));
  });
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
