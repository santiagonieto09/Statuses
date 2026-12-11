import 'dart:convert';
import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/ui/theme/dark_theme.dart';
import 'package:statuses/ui/widgets/status_thumbnail_card.dart';
import 'package:statuses/utils/file_utils.dart';

import '../../mocks.dart';

class _FakeDownloadNotifier extends DownloadNotifier {
  Set<String> savedPaths = {};

  @override
  Set<String> get savedFilePaths => savedPaths;
}

Widget _wrap(Widget child,
    {_FakeDownloadNotifier? notifier, ThemeData? theme}) {
  return localizedApp(
    ChangeNotifierProvider<DownloadNotifier>.value(
      value: notifier ?? _FakeDownloadNotifier(),
      child: Scaffold(
        body: Center(
          child: SizedBox(width: 120, height: 120, child: child),
        ),
      ),
    ),
    theme: theme,
  );
}

String _writeImage(Directory dir, String name) {
  const png =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAQAAAC1HAwCAAAAC0lEQVR42mNk+M9QDwADhgGAWjR9awAAAABJRU5ErkJggg==';
  final file = File('${dir.path}/$name')..writeAsBytesSync(base64Decode(png));
  return file.path;
}

void main() {
  late Directory tempDir;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('thumb_card_');
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('StatusThumbnailCard', () {
    testWidgets('muestra imagen y callbacks de tap/long press', (tester) async {
      var taps = 0;
      var longPresses = 0;
      final path = _writeImage(tempDir, 'a.png');
      final status = createTestStatus(
        filePath: path,
        fileName: 'a.png',
        extension: '.png',
        mediaType: MediaType.image,
      );

      await tester.pumpWidget(_wrap(
        StatusThumbnailCard(
          status: status,
          onTap: () => taps++,
          onLongPress: () => longPresses++,
        ),
      ));
      await tester.pumpAndSettle();

      expect(find.byType(Image), findsOneWidget);
      await tester.tap(find.byType(StatusThumbnailCard));
      await tester.longPress(find.byType(StatusThumbnailCard));
      expect(taps, 1);
      expect(longPresses, 1);
    });

    testWidgets('video muestra badge y placeholder final', (tester) async {
      final status = createTestStatus(
        filePath: '/no/existe.mp4',
        fileName: 'video.mp4',
        extension: '.mp4',
        mediaType: MediaType.video,
      );

      await tester.pumpWidget(_wrap(StatusThumbnailCard(status: status)));
      await tester.pump();

      expect(find.byIcon(Icons.play_arrow_rounded), findsOneWidget);
      expect(find.byIcon(Icons.play_circle_outline), findsOneWidget);
    });

    testWidgets('tipo desconocido usa el placeholder de imagen',
        (tester) async {
      final status = createTestStatus(
        filePath: '/no/existe.xyz',
        fileName: 'archivo.xyz',
        extension: '.xyz',
        mediaType: MediaType.unknown,
      );

      await tester.pumpWidget(_wrap(StatusThumbnailCard(status: status)));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.image_rounded), findsOneWidget);
    });

    testWidgets('en tema oscuro el placeholder usa el color oscuro',
        (tester) async {
      final status = createTestStatus(
        filePath: '/no/existe.xyz',
        fileName: 'archivo.xyz',
        extension: '.xyz',
        mediaType: MediaType.unknown,
      );

      await tester.pumpWidget(_wrap(
        StatusThumbnailCard(status: status),
        theme: DarkTheme.theme,
      ));
      await tester.pumpAndSettle();

      final container = tester.widget<Container>(
        find.byWidgetPredicate(
            (w) => w is Container && w.color == const Color(0xFF0B1014)),
      );
      expect(container.color, const Color(0xFF0B1014));
    });

    testWidgets('muestra el indicador de guardado', (tester) async {
      final notifier = _FakeDownloadNotifier()..savedPaths = {'a.jpg'};
      final status = createTestStatus(fileName: 'a.jpg');

      await tester.pumpWidget(_wrap(
        StatusThumbnailCard(status: status),
        notifier: notifier,
      ));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Ya guardado'), findsOneWidget);
      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });

    testWidgets('oculta el indicador cuando showSavedIndicator es false',
        (tester) async {
      final notifier = _FakeDownloadNotifier()..savedPaths = {'a.jpg'};
      final status = createTestStatus(fileName: 'a.jpg');

      await tester.pumpWidget(_wrap(
        StatusThumbnailCard(status: status, showSavedIndicator: false),
        notifier: notifier,
      ));
      await tester.pumpAndSettle();

      expect(find.byTooltip('Ya guardado'), findsNothing);
    });

    testWidgets('muestra la selección', (tester) async {
      final status = createTestStatus();

      await tester.pumpWidget(_wrap(
        StatusThumbnailCard(status: status, isSelected: true),
      ));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check_rounded), findsOneWidget);
    });
  });

  group('StatusListItem', () {
    Widget wrapList(Widget child, {_FakeDownloadNotifier? notifier}) {
      return localizedApp(
        ChangeNotifierProvider<DownloadNotifier>.value(
          value: notifier ?? _FakeDownloadNotifier(),
          child: Scaffold(body: ListView(children: [child])),
        ),
      );
    }

    testWidgets('imagen lista muestra nombre, tamaño y fecha', (tester) async {
      final status = createTestStatus(
        fileName: 'foto.jpg',
        fileSize: 2048,
        lastModified: DateTime.now(),
      );

      await tester.pumpWidget(wrapList(StatusListItem(status: status)));
      await tester.pumpAndSettle();

      expect(find.text('foto'), findsOneWidget);
      expect(find.text('2.0 KB'), findsOneWidget);
      expect(find.text('Today'), findsOneWidget);
    });

    testWidgets('video lista muestra icono de reproducción', (tester) async {
      final status = createTestStatus(
        fileName: 'clip.mp4',
        extension: '.mp4',
        mediaType: MediaType.video,
      );

      await tester.pumpWidget(wrapList(StatusListItem(status: status)));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.play_circle_outline), findsNWidgets(2));
    });

    testWidgets('tipo desconocido lista usa placeholder', (tester) async {
      final status = createTestStatus(
        fileName: 'x.xyz',
        extension: '.xyz',
        mediaType: MediaType.unknown,
      );

      await tester.pumpWidget(wrapList(StatusListItem(status: status)));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.image_rounded), findsOneWidget);
    });

    testWidgets('lista muestra guardado y selección', (tester) async {
      final notifier = _FakeDownloadNotifier()..savedPaths = {'a.jpg'};
      final status = createTestStatus(fileName: 'a.jpg');

      await tester.pumpWidget(wrapList(
        StatusListItem(status: status, isSelected: true),
        notifier: notifier,
      ));
      await tester.pumpAndSettle();

      expect(find.byIcon(Icons.check_rounded), findsNWidgets(2));
    });

    testWidgets('lista dispara tap y long press', (tester) async {
      var taps = 0;
      var longPresses = 0;
      final status = createTestStatus();

      await tester.pumpWidget(wrapList(StatusListItem(
        status: status,
        onTap: () => taps++,
        onLongPress: () => longPresses++,
      )));
      await tester.pumpAndSettle();

      await tester.tap(find.byType(StatusListItem));
      await tester.longPress(find.byType(StatusListItem));
      expect(taps, 1);
      expect(longPresses, 1);
    });
  });
}
