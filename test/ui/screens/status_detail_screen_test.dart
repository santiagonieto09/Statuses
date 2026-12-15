import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:intl/date_symbol_data_local.dart';
import 'package:provider/provider.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/ui/screens/status_detail_screen.dart';
import 'package:statuses/ui/theme/app_theme.dart';
import 'package:statuses/utils/file_utils.dart';

import '../../mocks.dart';

class _FakeDownloadNotifier extends DownloadNotifier {
  Set<String> savedPaths = {};
  int downloads = 0;
  int shares = 0;

  @override
  Set<String> get savedFilePaths => savedPaths;

  @override
  Future<void> downloadStatus(StatusFile status) async {
    downloads++;
  }

  @override
  Future<void> shareStatus(StatusFile status) async {
    shares++;
  }
}

String _writeImage(Directory dir, String name) {
  const png =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
  final file = File('${dir.path}/$name')..writeAsBytesSync(base64Decode(png));
  return file.path;
}

Widget _wrap({
  required List<StatusFile> statuses,
  int initialIndex = 0,
  _FakeDownloadNotifier? notifier,
}) {
  return localizedApp(
    ChangeNotifierProvider<DownloadNotifier>.value(
      value: notifier ?? _FakeDownloadNotifier(),
      child: StatusDetailScreen(
        statuses: statuses,
        initialIndex: initialIndex,
      ),
    ),
  );
}

void main() {
  final t = AppLocale.en.translations;
  late Directory tempDir;

  setUpAll(() async {
    await initializeDateFormatting('en', null);
  });

  setUp(() {
    LocaleSettings.setLocaleSync(AppLocale.en);
    tempDir = Directory.systemTemp.createTempSync('detail_');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('StatusDetailScreen', () {
    testWidgets('muestra imagen, título y barra inferior', (tester) async {
      final path = _writeImage(tempDir, 'foto.png');
      final status = createTestStatus(
        filePath: path,
        fileName: 'foto.png',
        extension: '.png',
      );

      await tester.pumpWidget(_wrap(statuses: [status]));
      await tester.pump();

      expect(find.text('foto'), findsOneWidget);
      expect(find.byIcon(Icons.download_rounded), findsOneWidget);
      expect(find.byIcon(Icons.share_rounded), findsOneWidget);
      expect(find.byIcon(Icons.info_outline_rounded), findsOneWidget);
    });

    testWidgets('con varios estados muestra el contador y cambia al deslizar',
        (tester) async {
      final a = createTestStatus(
        filePath: _writeImage(tempDir, 'a.png'),
        fileName: 'a.png',
        extension: '.png',
        lastModified: DateTime(2024, 1, 1),
      );
      final b = createTestStatus(
        filePath: _writeImage(tempDir, 'b.png'),
        fileName: 'b.png',
        extension: '.png',
        lastModified: DateTime(2024, 1, 2),
      );

      await tester.pumpWidget(_wrap(statuses: [a, b]));
      await tester.pump();

      expect(find.text('1 / 2'), findsOneWidget);

      await tester.drag(find.byType(PageView), const Offset(-600, 0));
      await tester.pumpAndSettle();

      expect(find.text('2 / 2'), findsOneWidget);
      expect(find.text('b'), findsOneWidget);
    });

    testWidgets('archivo inexistente muestra mensaje de error', (tester) async {
      final status = createTestStatus(
        filePath: '/no/existe.jpg',
        fileName: 'missing.jpg',
      );

      await tester.pumpWidget(_wrap(statuses: [status]));
      await tester.pump();

      expect(find.text(t.detail.file_not_found), findsOneWidget);
    });

    testWidgets('tipo desconocido muestra mensaje de no soportado',
        (tester) async {
      final path = _writeImage(tempDir, 'raro.bin');
      final status = createTestStatus(
        filePath: path,
        fileName: 'raro.bin',
        extension: '.bin',
        mediaType: MediaType.unknown,
      );

      await tester.pumpWidget(_wrap(statuses: [status]));
      await tester.pump();

      expect(find.text(t.detail.unsupported_file_type), findsOneWidget);
    });

    testWidgets('el botón de descarga llama al notifier', (tester) async {
      final notifier = _FakeDownloadNotifier();
      final path = _writeImage(tempDir, 'd.png');
      final status = createTestStatus(
        filePath: path,
        fileName: 'd.png',
        extension: '.png',
      );

      await tester.pumpWidget(_wrap(statuses: [status], notifier: notifier));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.download_rounded));
      await tester.pumpAndSettle();

      expect(notifier.downloads, 1);
      expect(find.text(t.detail.saved_successfully), findsOneWidget);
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

    testWidgets('el botón de compartir llama al notifier', (tester) async {
      final notifier = _FakeDownloadNotifier();
      final path = _writeImage(tempDir, 's.png');
      final status = createTestStatus(
        filePath: path,
        fileName: 's.png',
        extension: '.png',
      );

      await tester.pumpWidget(_wrap(statuses: [status], notifier: notifier));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.share_rounded));
      await tester.pumpAndSettle();

      expect(notifier.shares, 1);
    });

    testWidgets('si ya está guardado muestra el badge y desactiva la descarga',
        (tester) async {
      final notifier = _FakeDownloadNotifier()..savedPaths = {'g.png'};
      final path = _writeImage(tempDir, 'g.png');
      final status = createTestStatus(
        filePath: path,
        fileName: 'g.png',
        extension: '.png',
      );

      await tester.pumpWidget(_wrap(statuses: [status], notifier: notifier));
      await tester.pump();

      expect(find.text(t.detail.saved_badge), findsWidgets);
      expect(find.byIcon(Icons.check_circle_rounded), findsOneWidget);

      await tester.tap(find.byIcon(Icons.check_circle_rounded));
      await tester.pumpAndSettle();
      expect(notifier.downloads, 0);
    });

    testWidgets('el menú de info abre el diálogo con los datos', (tester) async {
      final path = _writeImage(tempDir, 'i.png');
      final status = createTestStatus(
        filePath: path,
        fileName: 'i.png',
        extension: '.png',
        fileSize: 2048,
      );

      await tester.pumpWidget(_wrap(statuses: [status]));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.detail.info).last);
      await tester.pumpAndSettle();

      expect(find.text(t.detail.file_info), findsOneWidget);
      expect(find.textContaining('i.png'), findsWidgets);
      expect(find.textContaining('2.0 KB'), findsOneWidget);

      await tester.tap(find.text(t.detail.close));
      await tester.pumpAndSettle();
      expect(find.text(t.detail.file_info), findsNothing);
    });

    testWidgets('el menú de descarga también funciona', (tester) async {
      final notifier = _FakeDownloadNotifier();
      final path = _writeImage(tempDir, 'm.png');
      final status = createTestStatus(
        filePath: path,
        fileName: 'm.png',
        extension: '.png',
      );

      await tester.pumpWidget(_wrap(statuses: [status], notifier: notifier));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.detail.download).last);
      await tester.pumpAndSettle();

      expect(notifier.downloads, 1);
    });

    testWidgets('el menú de compartir también funciona', (tester) async {
      final notifier = _FakeDownloadNotifier();
      final path = _writeImage(tempDir, 'c.png');
      final status = createTestStatus(
        filePath: path,
        fileName: 'c.png',
        extension: '.png',
      );

      await tester.pumpWidget(_wrap(statuses: [status], notifier: notifier));
      await tester.pump();

      await tester.tap(find.byIcon(Icons.more_vert));
      await tester.pumpAndSettle();
      await tester.tap(find.text(t.detail.share).last);
      await tester.pumpAndSettle();

      expect(notifier.shares, 1);
    });
  });
}
