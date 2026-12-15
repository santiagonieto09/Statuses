import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/data/repositories/sticker_repository.dart';
import 'package:statuses/data/services/metadata_index_cache.dart';

void main() {
  late Directory root;
  late Directory whatsapp;
  late Directory business;
  late MetadataIndexCache indexCache;

  setUp(() {
    root = Directory.systemTemp.createTempSync('sticker_repo_');
    whatsapp = Directory('${root.path}/whatsapp')..createSync();
    business = Directory('${root.path}/business')..createSync();
    indexCache = MetadataIndexCache(
      directoryProvider: () async => Directory('${root.path}/cache'),
    );
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('uses the WhatsApp and WhatsApp Business sticker locations', () {
    expect(AppConstants.whatsappStickerPaths, [
      '/storage/emulated/0/Android/media/com.whatsapp/WhatsApp/Media/WhatsApp Stickers',
      '/storage/emulated/0/Android/media/com.whatsapp.w4b/WhatsApp Business/Media/WhatsApp Stickers',
    ]);
  });

  test('recursively loads WebP, detects animation, and deduplicates content',
      () async {
    final duplicate = _webp([
      _chunk('VP8 ', [1, 2, 3, 4])
    ]);
    final animated = _webp([
      _chunk('VP8X', [0x02, ...List.filled(9, 0)]),
      _chunk('ANIM', List.filled(6, 0)),
      _chunk('ANMF', List.filled(16, 0)),
    ]);
    _write(whatsapp, 'same.webp', duplicate, DateTime(2023));
    final nested = Directory('${business.path}/nested')..createSync();
    _write(nested, 'duplicate.webp', duplicate, DateTime(2025));
    _write(whatsapp, 'animated.webp', animated, DateTime(2024));
    _write(whatsapp, 'invalid.webp', [1, 2, 3], DateTime(2026));
    _write(whatsapp, 'not-a-sticker.jpg', duplicate, DateTime(2027));

    final stickers = await StickerRepository(
      stickerPaths: [whatsapp.path, business.path],
      indexCache: indexCache,
    ).loadStickers();

    expect(stickers.map((sticker) => sticker.fileName),
        ['duplicate.webp', 'animated.webp']);
    expect(stickers.map((sticker) => sticker.isAnimated), [false, true]);
    expect(stickers.first.filePath, endsWith('duplicate.webp'));
  });

  test('updates only changed paths and falls back to remaining duplicates',
      () async {
    final duplicate = _webp([
      _chunk('VP8 ', [1, 2, 3, 4])
    ]);
    final unique = _webp([
      _chunk('VP8 ', [5, 6, 7, 8])
    ]);
    _write(whatsapp, 'older.webp', duplicate, DateTime(2023));
    final newerDuplicate =
        _write(business, 'newer.webp', duplicate, DateTime(2025));
    final repository = StickerRepository(
      stickerPaths: [whatsapp.path, business.path],
      indexCache: indexCache,
    );

    expect(
      (await repository.loadStickers()).single.filePath,
      endsWith('newer.webp'),
    );

    newerDuplicate.deleteSync();
    var stickers = await repository.updateFiles([newerDuplicate.path]);
    expect(stickers.single.filePath, endsWith('older.webp'));

    final added = _write(whatsapp, 'added.webp', unique, DateTime(2026));
    stickers = await repository.updateFiles([added.path]);
    expect(stickers, hasLength(2));
    expect(stickers.first.filePath, endsWith('added.webp'));
  });

  test('reutiliza índice persistido y reconcilia cambios de carpeta', () async {
    _write(
      whatsapp,
      'original.webp',
      _webp([
        _chunk('VP8 ', [1, 2, 3, 4])
      ]),
      DateTime(2023),
    );
    final sourcePaths = [whatsapp.path];
    final initial = await StickerRepository(
      stickerPaths: sourcePaths,
      indexCache: indexCache,
    ).loadStickers();
    expect(initial, hasLength(1));

    final repository = StickerRepository(
      stickerPaths: sourcePaths,
      indexCache: indexCache,
    );
    var progressCalls = 0;
    final cached = await repository.loadStickers(
      onProgress: (_, __) => progressCalls++,
    );
    expect(cached.single.filePath, endsWith('original.webp'));
    expect(progressCalls, 0);

    await Future<void>.delayed(const Duration(milliseconds: 1100));
    _write(
      whatsapp,
      'new.webp',
      _webp([
        _chunk('VP8 ', [5, 6, 7, 8])
      ]),
      DateTime(2024),
    );

    var cachedCount = 0;
    final reconciled = await repository.loadStickers(
      onCached: (stickers) => cachedCount = stickers.length,
      onProgress: (_, __) => progressCalls++,
    );

    expect(cachedCount, 1);
    expect(reconciled, hasLength(2));
    expect(progressCalls, greaterThan(0));
  });

  test('stress scans 6000 unique stickers and reports progress incrementally',
      () async {
    const stickerCount = 6000;
    for (var index = 0; index < stickerCount; index++) {
      final payload = List<int>.filled(16 * 1024, 0x5a);
      payload[0] = index & 0xff;
      payload[1] = (index >> 8) & 0xff;
      payload[2] = (index >> 16) & 0xff;
      _write(
        whatsapp,
        'sticker_$index.webp',
        _webp([_chunk('VP8 ', payload)]),
        DateTime(2024),
      );
    }

    var firstBatchAt = 0;
    var progressUpdates = 0;
    final stopwatch = Stopwatch()..start();
    final stickers = await StickerRepository(
      stickerPaths: [whatsapp.path],
      indexCache: indexCache,
    ).loadStickers(
      onProgress: (updates, scannedFiles) {
        progressUpdates++;
        if (firstBatchAt == 0 && updates.isNotEmpty) {
          firstBatchAt = scannedFiles;
        }
      },
    );
    stopwatch.stop();

    expect(stickers, hasLength(stickerCount));
    expect(progressUpdates, 60);
    expect(firstBatchAt, 100);
    expect(stopwatch.elapsed, lessThan(const Duration(seconds: 20)));
    debugPrint(
      '[STRESS] scanned $stickerCount stickers in '
      '${stopwatch.elapsedMilliseconds}ms; first batch at $firstBatchAt files',
    );
  });
}

File _write(
  Directory directory,
  String name,
  List<int> bytes,
  DateTime modified,
) {
  final file = File('${directory.path}/$name')..writeAsBytesSync(bytes);
  file.setLastModifiedSync(modified);
  return file;
}

List<int> _webp(List<List<int>> chunks) {
  final body = [...'WEBP'.codeUnits, ...chunks.expand((chunk) => chunk)];
  final riffSize = body.length;
  return [
    ...'RIFF'.codeUnits,
    riffSize & 0xff,
    (riffSize >> 8) & 0xff,
    (riffSize >> 16) & 0xff,
    (riffSize >> 24) & 0xff,
    ...body,
  ];
}

List<int> _chunk(String type, List<int> data) {
  final chunkSize = data.length;
  return [
    ...type.codeUnits,
    chunkSize & 0xff,
    (chunkSize >> 8) & 0xff,
    (chunkSize >> 16) & 0xff,
    (chunkSize >> 24) & 0xff,
    ...data,
  ];
}
