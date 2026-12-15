import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/data/repositories/sticker_repository.dart';
import 'package:statuses/data/services/metadata_index_cache.dart';
import 'package:statuses/data/services/sticker_watcher_service.dart';
import 'package:statuses/providers/sticker_notifier.dart';

void main() {
  late Directory root;
  late MetadataIndexCache indexCache;

  setUp(() {
    root = Directory.systemTemp.createTempSync('sticker_notifier_');
    final cacheRoot = Directory('${root.path}_cache');
    indexCache = MetadataIndexCache(directoryProvider: () async => cacheRoot);
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
    final cacheRoot = Directory('${root.path}_cache');
    if (cacheRoot.existsSync()) cacheRoot.deleteSync(recursive: true);
  });

  test('sorts by modification date in both directions', () async {
    _writeSticker(root, 'older.webp', DateTime(2023));
    _writeSticker(root, 'newer.webp', DateTime(2025));
    final notifier = StickerNotifier(
      StickerRepository(stickerPaths: [root.path], indexCache: indexCache),
      enableWatching: false,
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

  test('applies added, modified, and deleted file events incrementally',
      () async {
    _writeSticker(root, 'first.webp', DateTime(2024));
    final watcher = _FakeStickerWatcher();
    final notifier = StickerNotifier(
      StickerRepository(stickerPaths: [root.path], indexCache: indexCache),
      watcher: watcher,
      enableWatching: true,
    );
    addTearDown(notifier.dispose);

    await notifier.loadStickers();
    expect(watcher.started, isTrue);

    final added = _writeSticker(root, 'second.webp', DateTime(2025));
    final addedUpdate = _waitForStickerCount(notifier, 2);
    watcher.emit([added.path]);
    await addedUpdate;

    final originalHash = notifier.stickers
        .singleWhere((sticker) => sticker.fileName == 'second.webp')
        .contentHash;
    added.writeAsBytesSync(_webp([9, 8, 7, 6]));
    added.setLastModifiedSync(DateTime(2026));
    final modifiedUpdate =
        _waitForHashChange(notifier, 'second.webp', originalHash);
    watcher.emit([added.path]);
    await modifiedUpdate;
    expect(notifier.stickers, hasLength(2));

    added.deleteSync();
    final deletedUpdate = _waitForStickerCount(notifier, 1);
    watcher.emit([added.path]);
    await deletedUpdate;
    expect(notifier.stickers.single.fileName, 'first.webp');
  });
}

Future<void> _waitForStickerCount(StickerNotifier notifier, int count) {
  if (notifier.stickers.length == count) return Future<void>.value();
  final completer = Completer<void>();
  late void Function() listener;
  listener = () {
    if (notifier.stickers.length == count && !completer.isCompleted) {
      notifier.removeListener(listener);
      completer.complete();
    }
  };
  notifier.addListener(listener);
  return completer.future.timeout(const Duration(seconds: 3));
}

Future<void> _waitForHashChange(
  StickerNotifier notifier,
  String fileName,
  String oldHash,
) {
  final completer = Completer<void>();
  late void Function() listener;
  listener = () {
    final matchingStickers =
        notifier.stickers.where((item) => item.fileName == fileName);
    final sticker = matchingStickers.isEmpty ? null : matchingStickers.first;
    if (sticker != null &&
        sticker.contentHash != oldHash &&
        !completer.isCompleted) {
      notifier.removeListener(listener);
      completer.complete();
    }
  };
  notifier.addListener(listener);
  return completer.future.timeout(const Duration(seconds: 3));
}

File _writeSticker(Directory directory, String name, DateTime modified) {
  final file = File('${directory.path}/$name')
    ..writeAsBytesSync(_webp([1, 2, 3, modified.year & 0xff]));
  file.setLastModifiedSync(modified);
  return file;
}

List<int> _webp(List<int> payload) => [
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
      ...payload,
    ];

class _FakeStickerWatcher extends StickerWatcherService {
  final StreamController<List<String>> _controller =
      StreamController<List<String>>.broadcast(sync: true);
  bool started = false;

  _FakeStickerWatcher() : super(stickerPaths: []);

  @override
  Stream<List<String>> get changes => _controller.stream;

  @override
  void start() {
    started = true;
  }

  void emit(List<String> paths) => _controller.add(paths);

  @override
  Future<void> dispose() => _controller.close();
}
