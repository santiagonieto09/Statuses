import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/data/models/document_entry.dart';
import 'package:statuses/data/repositories/document_repository.dart';
import 'package:statuses/data/services/document_classifier.dart';
import 'package:statuses/data/services/metadata_index_cache.dart';
import 'package:statuses/providers/document_notifier.dart';

void main() {
  group('DocumentClassifier', () {
    test('uses file signatures to classify mislabeled media', () async {
      final directory = await Directory.systemTemp.createTemp('documents_');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/image.bin');
      await file.writeAsBytes([
        0x89,
        0x50,
        0x4e,
        0x47,
        0x0d,
        0x0a,
        0x1a,
        0x0a,
        0,
      ]);

      final entry = DocumentClassifier.inspectFile(file);

      expect(entry.category, DocumentCategory.image);
      expect(entry.mimeType, 'image/*');
    });
  });

  test('caches document metadata and detects new files on refresh', () async {
    final temporaryDirectory =
        await Directory.systemTemp.createTemp('document_repository_');
    addTearDown(() => temporaryDirectory.delete(recursive: true));
    final sourceDirectory =
        Directory('${temporaryDirectory.path}/WhatsApp Documents')
          ..createSync();
    final cacheDirectory = Directory('${temporaryDirectory.path}/app_support')
      ..createSync();
    final cache = MetadataIndexCache(
      directoryProvider: () async => cacheDirectory,
    );
    final repository = DocumentRepository(
      documentPaths: [sourceDirectory.path],
      indexCache: cache,
    );
    await File('${sourceDirectory.path}/one.pdf').writeAsString('%PDF-1.7\n');

    final initial = await repository.loadDocuments();
    final cachedRepository = DocumentRepository(
      documentPaths: [sourceDirectory.path],
      indexCache: cache,
    );
    final cached = await cachedRepository.loadDocuments();

    expect(initial, hasLength(1));
    expect(cached.single.fileName, 'one.pdf');

    await File('${sourceDirectory.path}/two.txt').writeAsString('text');
    final updated = await cachedRepository.loadDocuments(forceRefresh: true);

    expect(updated.map((entry) => entry.fileName),
        containsAll(['one.pdf', 'two.txt']));

    final notifier = DocumentNotifier(cachedRepository, enableWatching: false);
    addTearDown(notifier.dispose);
    await notifier.loadDocuments();
    notifier.setFilter(DocumentCategory.pdf);
    expect(
      notifier.filteredDocuments.map((entry) => entry.fileName),
      ['one.pdf'],
    );
  });
}
