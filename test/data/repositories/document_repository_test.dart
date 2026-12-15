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

    test('handles empty files without reading a header', () async {
      final directory = await Directory.systemTemp.createTemp('documents_');
      addTearDown(() => directory.delete(recursive: true));
      final file = File('${directory.path}/empty.pdf');
      await file.create();

      final entry = DocumentClassifier.inspectFile(file);

      expect(entry.category, DocumentCategory.pdf);
      expect(entry.fileSize, 0);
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

  test('detects new files when the directory snapshot changes', () async {
    final temporaryDirectory =
        await Directory.systemTemp.createTemp('document_snapshot_');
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
    final first = File('${sourceDirectory.path}/one.pdf');
    await first.writeAsString('%PDF-1.7\n');
    first.setLastModifiedSync(DateTime(2024, 1, 1));
    expect(await repository.loadDocuments(), hasLength(1));

    await Future<void>.delayed(const Duration(milliseconds: 20));
    final second = File('${sourceDirectory.path}/two.txt');
    await second.writeAsString('text');
    second.setLastModifiedSync(DateTime(2025, 1, 1));

    final cachedRepository = DocumentRepository(
      documentPaths: [sourceDirectory.path],
      indexCache: cache,
    );
    final refreshed = await cachedRepository.loadDocuments();

    expect(
      refreshed.map((entry) => entry.fileName),
      ['two.txt', 'one.pdf'],
    );
  });

  test('reuses cached snapshots when nothing changed', () async {
    final temporaryDirectory =
        await Directory.systemTemp.createTemp('document_snapshot_cache_');
    addTearDown(() => temporaryDirectory.delete(recursive: true));
    final sourceDirectory =
        Directory('${temporaryDirectory.path}/WhatsApp Documents')
          ..createSync();
    final cache = MetadataIndexCache(
      directoryProvider: () async =>
          Directory('${temporaryDirectory.path}/app_support'),
    );
    final older = File('${sourceDirectory.path}/older.pdf');
    await older.writeAsString('%PDF-1.7\n');
    older.setLastModifiedSync(DateTime(2024, 1, 1));
    final newer = File('${sourceDirectory.path}/newer.txt');
    await newer.writeAsString('text');
    newer.setLastModifiedSync(DateTime(2025, 1, 1));

    final repository = DocumentRepository(
      documentPaths: [sourceDirectory.path],
      indexCache: cache,
    );
    final first = await repository.loadDocuments();
    final cached = await repository.loadDocuments();
    final rescanned = await repository.loadDocuments(forceRefresh: true);

    expect(first.map((entry) => entry.fileName), ['newer.txt', 'older.pdf']);
    expect(identical(first, cached), isTrue);
    expect(identical(cached, rescanned), isFalse);
    expect(
        rescanned.map((entry) => entry.fileName), ['newer.txt', 'older.pdf']);
  });

  test('caches document and filtered list snapshots in the notifier', () async {
    final temporaryDirectory =
        await Directory.systemTemp.createTemp('document_notifier_cache_');
    addTearDown(() => temporaryDirectory.delete(recursive: true));
    final sourceDirectory =
        Directory('${temporaryDirectory.path}/WhatsApp Documents')
          ..createSync();
    final cache = MetadataIndexCache(
      directoryProvider: () async =>
          Directory('${temporaryDirectory.path}/app_support'),
    );
    final pdf = File('${sourceDirectory.path}/one.pdf');
    await pdf.writeAsString('%PDF-1.7\n');
    await File('${sourceDirectory.path}/notes.txt').writeAsString('notes');
    final repository = DocumentRepository(
      documentPaths: [sourceDirectory.path],
      indexCache: cache,
    );
    final notifier = DocumentNotifier(repository, enableWatching: false);
    addTearDown(notifier.dispose);

    await notifier.loadDocuments();
    final allDocuments = notifier.documents;
    final unfiltered = notifier.filteredDocuments;
    expect(identical(notifier.documents, allDocuments), isTrue);
    expect(identical(notifier.filteredDocuments, unfiltered), isTrue);
    expect(identical(unfiltered, allDocuments), isTrue);

    notifier.setFilter(DocumentCategory.pdf);
    final pdfDocuments = notifier.filteredDocuments;
    expect(pdfDocuments.map((entry) => entry.fileName), ['one.pdf']);
    expect(identical(notifier.filteredDocuments, pdfDocuments), isTrue);

    notifier.setFilter(DocumentCategory.text);
    expect(
      notifier.filteredDocuments.map((entry) => entry.fileName),
      ['notes.txt'],
    );
    notifier.setFilter(DocumentCategory.pdf);
    expect(identical(notifier.filteredDocuments, pdfDocuments), isTrue);

    await notifier.deleteDocument(pdfDocuments.single);
    expect(notifier.documents.map((entry) => entry.fileName), ['notes.txt']);
    expect(notifier.filteredDocuments, isEmpty);
  });
}
