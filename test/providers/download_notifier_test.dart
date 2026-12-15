import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/providers/download_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import '../mocks.dart';

void main() {
  late DownloadNotifier notifier;
  late StatusNotifier statusNotifier;
  late FakeStatusRepository fakeRepo;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    fakeRepo = FakeStatusRepository();
    statusNotifier = StatusNotifier(fakeRepo);
    notifier = DownloadNotifier();
    notifier.attachStatusNotifier(statusNotifier);
  });

  group('DownloadNotifier', () {
    test('initial state', () {
      expect(notifier.isDownloading, false);
      expect(notifier.savedCount, 0);
      expect(notifier.error, isNull);
      expect(notifier.autoSaveEnabled, false);
      expect(notifier.isSyncing, false);
    });

    test('auto-save toggle saves preference', () async {
      expect(notifier.autoSaveEnabled, false);
      await notifier.toggleAutoSave(true);
      expect(notifier.autoSaveEnabled, true);
      await notifier.toggleAutoSave(false);
      expect(notifier.autoSaveEnabled, false);
    });

    test('isSyncing is true during auto-save activation', () async {
      expect(notifier.isSyncing, false);
      final future = notifier.toggleAutoSave(true);
      expect(notifier.isSyncing, true);
      await future;
      expect(notifier.isSyncing, false);
    });

    test('isSyncing blocks multiple toggles', () async {
      final first = notifier.toggleAutoSave(true);
      await notifier.toggleAutoSave(false);
      expect(notifier.autoSaveEnabled, true);
      await first;
    });

    test('downloadStatus catches error when path invalid', () async {
      final status = createTestStatus();
      await notifier.downloadStatus(status);
      expect(notifier.isDownloading, false);
    });

    test('loadSavedStatuses loads saved statuses', () async {
      await notifier.loadSavedStatuses();
      expect(notifier.isSavedLoading, false);
    });

    test('isStatusSaved returns false for unknown file', () async {
      final saved = await notifier.isStatusSaved('/fake/path/unknown.jpg');
      expect(saved, false);
    });

    test('clearState resets error and last path', () async {
      notifier.clearState();
      expect(notifier.lastDownloadedPath, isNull);
      expect(notifier.error, isNull);
    });

    test('savedFilePaths returns file names', () async {
      await notifier.loadSavedStatuses();
      expect(notifier.savedFilePaths, isA<Set<String>>());
    });

    test('savedCount returns zero initially', () {
      expect(notifier.savedCount, 0);
      expect(notifier.hasSaved, false);
    });
  });

  group('DownloadNotifier con servicio', () {
    late Directory tempDir;
    late FakeDownloadService service;
    late DownloadNotifier downloadNotifier;

    setUp(() {
      tempDir = Directory.systemTemp.createTempSync('download_notifier_');
      service = FakeDownloadService()..directory = tempDir.path;
      downloadNotifier = DownloadNotifier(service: service);
      downloadNotifier.attachStatusNotifier(statusNotifier);
    });

    tearDown(() {
      downloadNotifier.dispose();
      if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
    });

    File writeFile(String name, [List<int> bytes = const [1, 2, 3]]) {
      return File('${tempDir.path}/$name')..writeAsBytesSync(bytes);
    }

    test('loadAutoSavePreferences lee las preferencias', () async {
      SharedPreferences.setMockInitialValues({
        'auto_save_enabled': true,
        'auto_save_warning_dismissed': true,
      });
      service.storageUsage = '1.5 MB';

      await downloadNotifier.loadAutoSavePreferences();

      expect(downloadNotifier.autoSaveEnabled, isTrue);
      expect(downloadNotifier.autoSaveWarningDismissed, isTrue);
      expect(downloadNotifier.autoSaveStorageInfo, '1.5 MB');
    });

    test('dismiss y reset del aviso persisten el valor', () async {
      await downloadNotifier.dismissAutoSaveWarning();
      expect(downloadNotifier.autoSaveWarningDismissed, isTrue);

      await downloadNotifier.resetAutoSaveWarning();
      expect(downloadNotifier.autoSaveWarningDismissed, isFalse);
    });

    test('toggleAutoSave activa la sincronización de estados', () async {
      final source = writeFile('estado.jpg');
      fakeRepo.setStatuses([
        createTestStatus(filePath: source.path, fileName: 'estado.jpg'),
      ]);
      await statusNotifier.loadStatuses();

      await downloadNotifier.toggleAutoSave(true);

      expect(downloadNotifier.autoSaveEnabled, isTrue);
      expect(service.downloads.map((s) => s.fileName), ['estado.jpg']);
      expect(downloadNotifier.savedStatuses, isNotEmpty);
    });

    test('toggleAutoSave omite estados ya guardados por nombre', () async {
      final source = writeFile('estado.jpg');
      service.saved.add(createTestStatus(
        filePath: writeFile('estado.jpg').path,
        fileName: 'estado.jpg',
      ));
      fakeRepo.setStatuses([
        createTestStatus(filePath: source.path, fileName: 'estado.jpg'),
      ]);
      await statusNotifier.loadStatuses();

      await downloadNotifier.toggleAutoSave(true);

      expect(service.downloads, isEmpty);
    });

    test('downloadStatus guarda y actualiza el estado', () async {
      final source = writeFile('foto.jpg');

      await downloadNotifier.downloadStatus(
        createTestStatus(filePath: source.path, fileName: 'foto.jpg'),
      );

      expect(downloadNotifier.isDownloading, isFalse);
      expect(downloadNotifier.lastDownloadedPath, isNotNull);
      expect(service.downloads, hasLength(1));
      expect(downloadNotifier.autoSaveStorageInfo, '0 B');
    });

    test('downloadStatus rechaza archivos ya guardados', () async {
      service.saved.add(createTestStatus(
        filePath: writeFile('repetida.jpg').path,
        fileName: 'repetida.jpg',
      ));
      await downloadNotifier.loadSavedStatuses();

      await downloadNotifier.downloadStatus(
        createTestStatus(
            filePath: writeFile('otra.jpg').path, fileName: 'repetida.jpg'),
      );

      expect(downloadNotifier.error, 'El archivo ya está guardado');
      expect(service.downloads, isEmpty);
    });

    test('downloadStatus captura errores del servicio', () async {
      service.downloadError = Exception('boom');

      await downloadNotifier.downloadStatus(
        createTestStatus(
            filePath: writeFile('falla.jpg').path, fileName: 'falla.jpg'),
      );

      expect(downloadNotifier.error, contains('Download failed'));
      expect(downloadNotifier.isDownloading, isFalse);
    });

    test('shareStatus comparte y limpia el error', () async {
      final status = createTestStatus(
        filePath: writeFile('compartir.jpg').path,
        fileName: 'compartir.jpg',
      );

      await downloadNotifier.shareStatus(status);

      expect(service.shares, [status]);
      expect(downloadNotifier.error, isNull);
    });

    test('shareStatus captura errores del servicio', () async {
      service.shareError = Exception('no share');

      await downloadNotifier.shareStatus(
        createTestStatus(filePath: writeFile('x.jpg').path, fileName: 'x.jpg'),
      );

      expect(downloadNotifier.error, contains('Share failed'));
    });

    test('shareFile comparte el archivo y captura errores', () async {
      await downloadNotifier.shareFile('/stickers/sticker.webp');
      expect(service.sharedFilePaths, ['/stickers/sticker.webp']);
      expect(downloadNotifier.error, isNull);

      service.shareError = Exception('no share');
      await downloadNotifier.shareFile('/stickers/unavailable.webp');
      expect(downloadNotifier.error, contains('Share failed'));
    });

    test('getDownloadDirectoryPath devuelve la carpeta', () async {
      expect(await downloadNotifier.getDownloadDirectoryPath(), tempDir.path);
    });

    test('getDownloadDirectoryPath devuelve null si falla', () async {
      final failing = _FailingDirectoryService();
      final notifier = DownloadNotifier(service: failing);
      addTearDown(notifier.dispose);

      expect(await notifier.getDownloadDirectoryPath(), isNull);
    });

    test('isStatusSaved detecta un archivo existente en disco', () async {
      final file = writeFile('existe.jpg');
      expect(await downloadNotifier.isStatusSaved(file.path), isTrue);
    });

    test('isStatusSaved detecta un archivo guardado en caché', () async {
      service.saved.add(createTestStatus(
        filePath: writeFile('cache.jpg').path,
        fileName: 'cache.jpg',
      ));
      await downloadNotifier.loadSavedStatuses();

      expect(
        await downloadNotifier.isStatusSaved('/otra/ruta/cache.jpg'),
        isTrue,
      );
    });

    test('deleteSavedStatuses borra los archivos y recarga', () async {
      final a = writeFile('a.jpg');
      final b = writeFile('b.jpg');
      service.saved.addAll([
        createTestStatus(filePath: a.path, fileName: 'a.jpg'),
        createTestStatus(filePath: b.path, fileName: 'b.jpg'),
      ]);
      await downloadNotifier.loadSavedStatuses();

      await downloadNotifier.deleteSavedStatuses([a.path, b.path]);

      expect(a.existsSync(), isFalse);
      expect(b.existsSync(), isFalse);
      expect(downloadNotifier.isDeleting, isFalse);
    });

    test('autoSaveStatus no hace nada si está desactivado', () async {
      await downloadNotifier.autoSaveStatus(createTestStatus());
      expect(service.downloads, isEmpty);
    });

    test('autoSaveStatus guarda cuando está activo', () async {
      final source = writeFile('auto.jpg');
      await downloadNotifier.toggleAutoSave(true);
      service.downloads.clear();

      await downloadNotifier.autoSaveStatus(
        createTestStatus(filePath: source.path, fileName: 'auto.jpg'),
      );

      expect(service.downloads.map((s) => s.fileName), ['auto.jpg']);
      expect(downloadNotifier.autoSaveStorageInfo, '0 B');
    });

    test('autoSaveStatus omite duplicados procesados', () async {
      final source = writeFile('auto.jpg');
      await downloadNotifier.toggleAutoSave(true);

      await downloadNotifier.autoSaveStatus(
        createTestStatus(filePath: source.path, fileName: 'auto.jpg'),
      );
      await downloadNotifier.autoSaveStatus(
        createTestStatus(filePath: source.path, fileName: 'auto.jpg'),
      );

      expect(service.downloads, hasLength(1));
    });

    test('autoSaveStatus captura errores del servicio', () async {
      final source = writeFile('auto.jpg');
      await downloadNotifier.toggleAutoSave(true);
      service.downloadError = Exception('save fail');

      await downloadNotifier.autoSaveStatus(
        createTestStatus(filePath: source.path, fileName: 'auto.jpg'),
      );

      expect(service.downloads, isEmpty);
    });
  });
}

class _FailingDirectoryService extends FakeDownloadService {
  @override
  Future<String> getDownloadDirectory() async {
    throw const FileSystemException('sin carpeta');
  }
}
