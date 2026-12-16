import 'dart:async';
import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:provider/provider.dart';
import 'package:statuses/data/models/document_entry.dart';
import 'package:statuses/data/repositories/document_repository.dart';
import 'package:statuses/data/services/metadata_index_cache.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/document_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/ui/screens/documents_screen.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/ui/theme/light_theme.dart';
import 'package:statuses/ui/widgets/app_loading_state.dart';
import 'package:statuses/ui/widgets/app_search_bar.dart';

import '../../mocks.dart';

void main() {
  late Directory sourceDirectory;
  late Directory cacheDirectory;
  late DocumentNotifier documentNotifier;
  late StatusNotifier statusNotifier;

  setUp(() async {
    LocaleSettings.setLocaleSync(AppLocale.en);
    sourceDirectory =
        await Directory.systemTemp.createTemp('documents_screen_');
    cacheDirectory = await Directory.systemTemp.createTemp('documents_cache_');
    await File('${sourceDirectory.path}/report.pdf')
        .writeAsString('%PDF-1.7\n');
    await File('${sourceDirectory.path}/notes.txt').writeAsString('notes');
    documentNotifier = DocumentNotifier(
      DocumentRepository(
        documentPaths: [sourceDirectory.path],
        indexCache: MetadataIndexCache(
          directoryProvider: () async => cacheDirectory,
        ),
      ),
      enableWatching: false,
    );
    statusNotifier = StatusNotifier(FakeStatusRepository());
    await documentNotifier.loadDocuments();
  });

  tearDown(() async {
    documentNotifier.dispose();
    statusNotifier.dispose();
    await sourceDirectory.delete(recursive: true);
    await cacheDirectory.delete(recursive: true);
  });

  testWidgets('shows the shared loading state while documents load',
      (tester) async {
    final repository = _PendingDocumentRepository();
    final pendingNotifier = DocumentNotifier(repository, enableWatching: false);
    final pendingStatusNotifier = StatusNotifier(FakeStatusRepository());
    addTearDown(pendingNotifier.dispose);
    addTearDown(pendingStatusNotifier.dispose);

    final load = pendingNotifier.loadDocuments();
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          locale: const Locale('en'),
          theme: LightTheme.theme,
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<DocumentNotifier>.value(
                value: pendingNotifier,
              ),
              ChangeNotifierProvider<StatusNotifier>.value(
                value: pendingStatusNotifier,
              ),
            ],
            child: const Scaffold(body: DocumentsScreen()),
          ),
        ),
      ),
    );
    await tester.pump();

    expect(find.byType(AppLoadingState), findsOneWidget);
    expect(
      find.text(AppLocale.en.translations.documents.loading),
      findsOneWidget,
    );
    final spinner = tester.widget<CircularProgressIndicator>(
      find.byType(CircularProgressIndicator),
    );
    expect(spinner.color, isNull);
    expect(LightTheme.theme.progressIndicatorTheme.color, AppColors.primary);

    repository.complete();
    await load;
    await tester.pumpAndSettle();
  });

  testWidgets('deleting a document uses the global success notification',
      (tester) async {
    final repository = _InMemoryDocumentRepository([
      DocumentEntry(
        filePath: '${sourceDirectory.path}/report.pdf',
        fileName: 'report.pdf',
        extension: 'pdf',
        fileSize: 9,
        lastModified: DateTime(2026, 1, 1),
        category: DocumentCategory.pdf,
        mimeType: 'application/pdf',
      ),
    ]);
    final deleteNotifier = DocumentNotifier(repository, enableWatching: false);
    final deleteStatusNotifier = StatusNotifier(FakeStatusRepository());
    addTearDown(deleteNotifier.dispose);
    addTearDown(deleteStatusNotifier.dispose);
    await deleteNotifier.loadDocuments();

    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          locale: const Locale('en'),
          theme: LightTheme.theme,
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<DocumentNotifier>.value(
                value: deleteNotifier,
              ),
              ChangeNotifierProvider<StatusNotifier>.value(
                value: deleteStatusNotifier,
              ),
            ],
            child: const Scaffold(body: DocumentsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final card = find.ancestor(
      of: find.text('report.pdf'),
      matching: find.byType(Card),
    );
    await tester.tap(
      find.descendant(of: card, matching: find.byIcon(Icons.more_vert)),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppLocale.en.translations.saved.delete).last);
    await tester.pumpAndSettle();
    await tester.tap(find.text(AppLocale.en.translations.saved.delete).last);
    await tester.pumpAndSettle();

    expect(repository.deletedEntries, hasLength(1));
    expect(
      find.text(AppLocale.en.translations.documents.deleted),
      findsOneWidget,
    );
    final snackBar = tester.widget<SnackBar>(find.byType(SnackBar));
    expect(snackBar.backgroundColor, AppColors.success);
    expect(
      find.descendant(
        of: find.byType(SnackBar),
        matching: find.byIcon(Icons.check_circle_rounded),
      ),
      findsOneWidget,
    );
  });

  testWidgets('filters documents and toggles the shared grid/list mode',
      (tester) async {
    await tester.binding.setSurfaceSize(const Size(800, 1200));
    addTearDown(() => tester.binding.setSurfaceSize(null));
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          locale: const Locale('en'),
          theme: LightTheme.theme,
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<DocumentNotifier>.value(
                value: documentNotifier,
              ),
              ChangeNotifierProvider<StatusNotifier>.value(
                value: statusNotifier,
              ),
            ],
            child: const Scaffold(body: DocumentsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.text('notes.txt'), findsOneWidget);

    final filterButton = find.byKey(const ValueKey('documents_filter_button'));
    final buttonRect = tester.getRect(filterButton);
    await tester.tap(filterButton);
    await tester.pumpAndSettle();
    final menuItem =
        find.byWidgetPredicate((widget) => widget is PopupMenuItem);
    expect(tester.getSize(menuItem.first).width, buttonRect.width);
    final allFilesOption =
        find.text(AppLocale.en.translations.documents.filter_all).last;
    final menuItemRect = tester.getRect(allFilesOption);
    expect(menuItemRect.top, greaterThanOrEqualTo(buttonRect.bottom + 8));
    await tester
        .tap(find.text(AppLocale.en.translations.documents.category_pdf).last);
    await tester.pumpAndSettle();

    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.text('notes.txt'), findsNothing);

    await tester.tap(filterButton);
    await tester.pumpAndSettle();
    await tester
        .tap(find.text(AppLocale.en.translations.documents.filter_all).last);
    await tester.pumpAndSettle();
    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.text('notes.txt'), findsOneWidget);

    await tester
        .tap(find.byTooltip(AppLocale.en.translations.settings.view_mode_list));
    await tester.pumpAndSettle();
    expect(statusNotifier.viewMode, ViewMode.list);
  });

  testWidgets('searches documents ignoring case and clears the query',
      (tester) async {
    final t = AppLocale.en.translations;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          locale: const Locale('en'),
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<DocumentNotifier>.value(
                value: documentNotifier,
              ),
              ChangeNotifierProvider<StatusNotifier>.value(
                value: statusNotifier,
              ),
            ],
            child: const Scaffold(body: DocumentsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    expect(find.byType(AppSearchBar), findsOneWidget);
    expect(tester.widget<SearchBar>(find.byType(SearchBar)).hintText,
        t.documents.search_hint);

    await tester.enterText(find.byType(SearchBar), 'REPORT');
    await tester.pump();
    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.text('notes.txt'), findsNothing);
    expect(documentNotifier.searchQuery, 'REPORT');
    expect(find.byTooltip(t.documents.clear_search), findsOneWidget);

    await tester.enterText(find.byType(SearchBar), 'notes');
    await tester.pump();
    expect(find.text('report.pdf'), findsNothing);
    expect(find.text('notes.txt'), findsOneWidget);

    await tester.enterText(find.byType(SearchBar), 'missing');
    await tester.pump();
    expect(find.text(t.documents.no_search_results), findsOneWidget);
    expect(find.text(t.documents.search_empty_subtitle), findsOneWidget);

    await tester.tap(find.byTooltip(t.documents.clear_search));
    await tester.pump();
    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.text('notes.txt'), findsOneWidget);
    expect(documentNotifier.searchQuery, isEmpty);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
  });

  testWidgets('combines search with category filter in list mode',
      (tester) async {
    final t = AppLocale.en.translations;
    await tester.pumpWidget(
      TranslationProvider(
        child: MaterialApp(
          locale: const Locale('en'),
          theme: ThemeData(useMaterial3: false),
          home: MultiProvider(
            providers: [
              ChangeNotifierProvider<DocumentNotifier>.value(
                value: documentNotifier,
              ),
              ChangeNotifierProvider<StatusNotifier>.value(
                value: statusNotifier,
              ),
            ],
            child: const Scaffold(body: DocumentsScreen()),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();

    final filterButton = find.byKey(const ValueKey('documents_filter_button'));
    final filterButtonWidth = tester.getSize(filterButton).width;
    await tester.tap(filterButton);
    await tester.pumpAndSettle();
    expect(
      tester
          .getSize(
            find.byWidgetPredicate((widget) => widget is PopupMenuItem).first,
          )
          .width,
      filterButtonWidth,
    );
    await tester.tap(find.text(t.documents.category_pdf).last);
    await tester.pumpAndSettle();

    await tester.enterText(find.byType(SearchBar), 'notes');
    await tester.pump();
    expect(find.text(t.documents.no_search_results), findsOneWidget);

    await tester.enterText(find.byType(SearchBar), 'REPORT');
    await tester.pump();
    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.text('notes.txt'), findsNothing);

    await tester.tap(find.byTooltip(t.settings.view_mode_list));
    await tester.pumpAndSettle();
    expect(statusNotifier.viewMode, ViewMode.list);
    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.text('notes.txt'), findsNothing);

    await tester.tap(find.byTooltip(t.documents.clear_search));
    await tester.pump();
    await tester.tap(find.byKey(const ValueKey('documents_filter_button')));
    await tester.pumpAndSettle();
    await tester.tap(find.text(t.documents.category_audio).last);
    await tester.pumpAndSettle();
    expect(find.text(t.documents.no_filtered_files), findsOneWidget);
  });
}

class _InMemoryDocumentRepository extends DocumentRepository {
  _InMemoryDocumentRepository(this.entries) : super(documentPaths: const []);

  final List<DocumentEntry> entries;
  final List<DocumentEntry> deletedEntries = [];

  @override
  Future<List<DocumentEntry>> loadDocuments({
    bool forceRefresh = false,
    void Function(List<DocumentEntry>)? onCached,
  }) async =>
      entries;

  @override
  Future<void> deleteDocument(DocumentEntry entry) async {
    deletedEntries.add(entry);
    entries.removeWhere((item) => item.filePath == entry.filePath);
  }
}

class _PendingDocumentRepository extends DocumentRepository {
  _PendingDocumentRepository() : super(documentPaths: const []);

  final Completer<List<DocumentEntry>> _completion =
      Completer<List<DocumentEntry>>();

  @override
  Future<List<DocumentEntry>> loadDocuments({
    bool forceRefresh = false,
    void Function(List<DocumentEntry>)? onCached,
  }) =>
      _completion.future;

  void complete() => _completion.complete(const []);
}
