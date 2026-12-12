import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/data/services/sticker_watcher_service.dart';

void main() {
  test('debounces events and ignores files outside the sticker directory',
      () async {
    final root = Directory.systemTemp.createTempSync('sticker_watcher_');
    final media = Directory('${root.path}/Media')..createSync();
    final stickerDirectory = Directory('${media.path}/WhatsApp Stickers')
      ..createSync();
    final service = StickerWatcherService(
      stickerPaths: [stickerDirectory.path],
      debounceDuration: const Duration(milliseconds: 100),
    );
    addTearDown(() async {
      await service.dispose();
      if (root.existsSync()) root.deleteSync(recursive: true);
    });

    final change = service.changes.first.timeout(const Duration(seconds: 3));
    service.start();
    File('${media.path}/unrelated.webp').writeAsBytesSync([1]);
    final first = File('${stickerDirectory.path}/first.webp')
      ..writeAsBytesSync([1]);
    final second = File('${stickerDirectory.path}/second.webp')
      ..writeAsBytesSync([2]);

    final changedPaths = await change;
    final normalizedPaths =
        changedPaths.map((path) => path.replaceAll('\\', '/')).toList();
    expect(
      normalizedPaths,
      containsAll([
        first.path.replaceAll('\\', '/'),
        second.path.replaceAll('\\', '/'),
      ]),
    );
    expect(
      normalizedPaths,
      isNot(contains('${media.path}/unrelated.webp'.replaceAll('\\', '/'))),
    );
  });
}
