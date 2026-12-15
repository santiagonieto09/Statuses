import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/data/models/document_entry.dart';
import 'package:statuses/data/repositories/document_repository.dart';
import 'package:statuses/providers/document_notifier.dart';

DocumentEntry _entry(
  String fileName, {
  DocumentCategory category = DocumentCategory.other,
  int index = 0,
}) {
  return DocumentEntry(
    filePath: 'documents/$fileName',
    fileName: fileName,
    extension: fileName.split('.').last,
    fileSize: 100 + index,
    lastModified: DateTime(2026, 1, 1).add(Duration(minutes: index)),
    category: category,
    mimeType: 'application/octet-stream',
  );
}

void main() {
  group('DocumentNotifier search', () {
    test('searches file names case-insensitively and trims the query',
        () async {
      final repository = _MemoryDocumentRepository([
        _entry('Informe Final.PDF', category: DocumentCategory.pdf),
        _entry('Foto Viaje.JPG', category: DocumentCategory.image),
        _entry('presupuesto.xlsx', category: DocumentCategory.spreadsheet),
      ]);
      final notifier = DocumentNotifier(repository, enableWatching: false);
      addTearDown(notifier.dispose);
      await notifier.loadDocuments();

      expect(notifier.searchQuery, isEmpty);
      final allDocuments = notifier.documents;
      var notifications = 0;
      notifier.addListener(() => notifications++);

      notifier.setSearchQuery('  INFORME  ');
      final firstResult = notifier.filteredDocuments;
      expect(firstResult.map((entry) => entry.fileName), ['Informe Final.PDF']);
      expect(identical(notifier.filteredDocuments, firstResult), isTrue);
      expect(notifier.searchQuery, '  INFORME  ');
      expect(notifications, 1);

      notifier.setSearchQuery('informe');
      expect(identical(notifier.filteredDocuments, firstResult), isTrue);
      expect(notifier.searchQuery, 'informe');
      expect(notifications, 2);

      notifier.setSearchQuery('informe');
      expect(notifications, 2);

      notifier.setSearchQuery('viaje');
      expect(notifier.filteredDocuments.map((entry) => entry.fileName),
          ['Foto Viaje.JPG']);

      notifier.setSearchQuery('no-existe');
      expect(notifier.filteredDocuments, isEmpty);

      notifier.setSearchQuery('');
      expect(identical(notifier.filteredDocuments, allDocuments), isTrue);

      notifier.setSearchQuery('   ');
      expect(identical(notifier.filteredDocuments, allDocuments), isTrue);
    });

    test('combines category filters with search and reuses cached lists',
        () async {
      final repository = _MemoryDocumentRepository([
        _entry('Informe Final.PDF', category: DocumentCategory.pdf),
        _entry('Factura PDF.pdf', category: DocumentCategory.pdf),
        _entry('Foto Viaje.JPG', category: DocumentCategory.image),
      ]);
      final notifier = DocumentNotifier(repository, enableWatching: false);
      addTearDown(notifier.dispose);
      await notifier.loadDocuments();

      notifier.setFilter(DocumentCategory.pdf);
      final pdfDocuments = notifier.filteredDocuments;
      notifier.setFilter(DocumentCategory.image);
      final imageDocuments = notifier.filteredDocuments;

      notifier.setSearchQuery('informe');
      expect(notifier.filteredDocuments, isEmpty);

      notifier.setFilter(DocumentCategory.pdf);
      expect(
        notifier.filteredDocuments.map((entry) => entry.fileName),
        ['Informe Final.PDF'],
      );

      notifier.setSearchQuery('');
      expect(identical(notifier.filteredDocuments, pdfDocuments), isTrue);

      notifier.setFilter(DocumentCategory.image);
      expect(identical(notifier.filteredDocuments, imageDocuments), isTrue);
    });

    test('recomputes results when documents are deleted or reloaded', () async {
      final repository = _MemoryDocumentRepository([
        _entry('Informe Final.PDF', category: DocumentCategory.pdf),
        _entry('informe corto.pdf', category: DocumentCategory.pdf),
      ]);
      final notifier = DocumentNotifier(repository, enableWatching: false);
      addTearDown(notifier.dispose);
      await notifier.loadDocuments();
      notifier.setSearchQuery('INFORME');
      expect(notifier.filteredDocuments, hasLength(2));

      await notifier.deleteDocument(notifier.filteredDocuments.first);
      expect(notifier.documents, hasLength(1));
      expect(
        notifier.filteredDocuments.map((entry) => entry.fileName),
        ['informe corto.pdf'],
      );

      repository.entries.add(
        _entry('Nuevo Informe.txt', category: DocumentCategory.text),
      );
      await notifier.loadDocuments(forceRefresh: true);
      expect(
        notifier.filteredDocuments.map((entry) => entry.fileName),
        containsAll(['informe corto.pdf', 'Nuevo Informe.txt']),
      );
      expect(notifier.searchQuery, 'INFORME');
    });

    test('searches 5000 documents quickly and caches the result', () async {
      final entries = List.generate(
        5000,
        (index) => _entry(
          'Archivo_$index.${index.isEven ? 'PDF' : 'TXT'}',
          category: index.isEven ? DocumentCategory.pdf : DocumentCategory.text,
          index: index,
        ),
      );
      final notifier = DocumentNotifier(_MemoryDocumentRepository(entries),
          enableWatching: false);
      addTearDown(notifier.dispose);
      await notifier.loadDocuments();

      final stopwatch = Stopwatch()..start();
      for (var index = 4000; index < 4020; index++) {
        notifier.setSearchQuery('archivo_$index');
        expect(
          notifier.filteredDocuments.single.fileName,
          'Archivo_$index.${index.isEven ? 'PDF' : 'TXT'}',
        );
      }
      stopwatch.stop();
      debugPrint(
        'DOCUMENT SEARCH: 20 búsquedas sobre 5000 archivos en '
        '${stopwatch.elapsedMilliseconds}ms',
      );

      expect(stopwatch.elapsedMilliseconds, lessThan(1000));
      final snapshot = notifier.filteredDocuments;
      expect(identical(notifier.filteredDocuments, snapshot), isTrue);
    });
  });
}

class _MemoryDocumentRepository extends DocumentRepository {
  _MemoryDocumentRepository(this.entries) : super(documentPaths: const []);

  final List<DocumentEntry> entries;

  @override
  Future<List<DocumentEntry>> loadDocuments({
    bool forceRefresh = false,
    void Function(List<DocumentEntry>)? onCached,
  }) async =>
      List<DocumentEntry>.of(entries);

  @override
  Future<void> deleteDocument(DocumentEntry entry) async {
    entries.removeWhere((item) => item.filePath == entry.filePath);
  }
}
