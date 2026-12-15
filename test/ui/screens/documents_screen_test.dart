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

  testWidgets('filters documents and toggles the shared grid/list mode',
      (tester) async {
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
    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.text('notes.txt'), findsOneWidget);

    await tester.tap(find.byType(DropdownButton<DocumentCategory?>));
    await tester.pumpAndSettle();
    await tester
        .tap(find.text(AppLocale.en.translations.documents.category_pdf).last);
    await tester.pumpAndSettle();

    expect(find.text('report.pdf'), findsOneWidget);
    expect(find.text('notes.txt'), findsNothing);

    await tester
        .tap(find.byTooltip(AppLocale.en.translations.settings.view_mode_list));
    await tester.pumpAndSettle();
    expect(statusNotifier.viewMode, ViewMode.list);
  });
}
