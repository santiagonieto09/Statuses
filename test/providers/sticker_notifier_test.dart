import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/data/repositories/sticker_repository.dart';
import 'package:statuses/providers/sticker_notifier.dart';

void main() {
  late Directory root;

  setUp(() {
    root = Directory.systemTemp.createTempSync('sticker_notifier_');
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('sorts by modification date in both directions', () async {
    _writeSticker(root, 'older.webp', DateTime(2023));
    _writeSticker(root, 'newer.webp', DateTime(2025));
    final notifier = StickerNotifier(
      StickerRepository(stickerPaths: [root.path]),
    );
    addTearDown(notifier.dispose);

    await notifier.loadStickers();
    expect(
      notifier.stickers.map((sticker) => sticker.fileName),
      ['newer.webp', 'older.webp'],
    );

    notifier.setSortOrder(StickerSortOrder.oldestFirst);
    expect(
      notifier.stickers.map((sticker) => sticker.fileName),
      ['older.webp', 'newer.webp'],
    );
  });

  testWidgets('periodically incorporates stickers added after the initial scan',
      (tester) async {
    late StickerNotifier notifier;
    await tester.runAsync(() async {
      _writeSticker(root, 'first.webp', DateTime(2024));
      notifier = StickerNotifier(
        StickerRepository(stickerPaths: [root.path]),
        pollInterval: const Duration(milliseconds: 25),
        enablePolling: true,
      );
      await notifier.loadStickers();

      final updated = Completer<void>();
      notifier.addListener(() {
        if (notifier.stickers.length == 2 && !updated.isCompleted) {
          updated.complete();
        }
      });
      _writeSticker(root, 'second.webp', DateTime(2025));

      await updated.future.timeout(const Duration(seconds: 3));
    });
    expect(notifier.stickers, hasLength(2));
    notifier.dispose();
  });
}

File _writeSticker(Directory directory, String name, DateTime modified) {
  final bytes = [
    ...'RIFF'.codeUnits,
    16,
    0,
    0,
    0,
    ...'WEBP'.codeUnits,
    ...'VP8 '.codeUnits,
    4,
    0,
    0,
    0,
    1,
    2,
    3,
    modified.year & 0xff,
  ];
  final file = File('${directory.path}/$name')..writeAsBytesSync(bytes);
  file.setLastModifiedSync(modified);
  return file;
}
