import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:path/path.dart' as p;
import 'package:statuses/data/services/download_service.dart';
import 'package:statuses/utils/file_utils.dart';

import '../../mocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late DownloadService service;

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('download_service_');
    service = DownloadService(storageBasePath: tempDir.path);
  });

  tearDown(() {
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  File writeFile(String name, List<int> bytes) {
    final file = File('${tempDir.path}/$name');
    file.parent.createSync(recursive: true);
    file.writeAsBytesSync(bytes);
    return file;
  }

  group('getDownloadDirectory', () {
    test('crea y devuelve la carpeta Statuses', () async {
      final dir = await service.getDownloadDirectory();

      expect(dir, '${tempDir.path}/Statuses');
      expect(Directory(dir).existsSync(), isTrue);
    });

    test('reutiliza la carpeta existente', () async {
      final first = await service.getDownloadDirectory();
      final second = await service.getDownloadDirectory();
      expect(first, second);
    });

    test('usa el almacenamiento privado de la app por defecto', () async {
      if (Platform.isAndroid) return;
      const channel = MethodChannel('plugins.flutter.io/path_provider');
      final messenger =
          TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
      messenger.setMockMethodCallHandler(channel, (call) async {
        expect(call.method, 'getApplicationSupportDirectory');
        return tempDir.path;
      });
      addTearDown(() => messenger.setMockMethodCallHandler(channel, null));

      final directory = await DownloadService().getDownloadDirectory();

      expect(p.normalize(directory), p.join(tempDir.path, 'Statuses'));
      expect(Directory(directory).existsSync(), isTrue);
    });
  });

  group('downloadStatus', () {
    test('copia el archivo al directorio de guardados', () async {
      final source = writeFile('src/foto.jpg', [1, 2, 3]);
      final status = createTestStatus(
        filePath: source.path,
        fileName: 'foto.jpg',
      );

      final result = await service.downloadStatus(status);

      expect(result, '${tempDir.path}/Statuses/foto.jpg');
      expect(File(result).readAsBytesSync(), [1, 2, 3]);
    });

    test('devuelve el existente si el hash coincide', () async {
      final firstSource = writeFile('a/foto.jpg', [9, 9, 9]);
      final first = await service.downloadStatus(
        createTestStatus(filePath: firstSource.path, fileName: 'foto.jpg'),
      );

      final secondSource = writeFile('b/otro.jpg', [9, 9, 9]);
      final second = await service.downloadStatus(
        createTestStatus(filePath: secondSource.path, fileName: 'otro.jpg'),
      );

      expect(p.normalize(second), p.normalize(first));
      expect(Directory('${tempDir.path}/Statuses').listSync().length, 1);
    });

    test('renombra con contador si el nombre ya existe', () async {
      final one = writeFile('src/uno.jpg', [1]);
      final two = writeFile('src/dos.jpg', [2]);
      final name = 'repetido.jpg';

      final first = await service.downloadStatus(
        createTestStatus(filePath: one.path, fileName: name),
      );
      final second = await service.downloadStatus(
        createTestStatus(filePath: two.path, fileName: name),
      );

      expect(first, '${tempDir.path}/Statuses/repetido.jpg');
      expect(second, '${tempDir.path}/Statuses/repetido(1).jpg');
    });

    test('incrementa el contador si también existe el renombrado', () async {
      final a = writeFile('src/a.jpg', [1]);
      final b = writeFile('src/b.jpg', [2]);
      final c = writeFile('src/c.jpg', [3]);

      await service.downloadStatus(
        createTestStatus(filePath: a.path, fileName: 'x.jpg'),
      );
      await service.downloadStatus(
        createTestStatus(filePath: b.path, fileName: 'x.jpg'),
      );
      final third = await service.downloadStatus(
        createTestStatus(filePath: c.path, fileName: 'x.jpg'),
      );

      expect(third, '${tempDir.path}/Statuses/x(2).jpg');
    });
  });

  group('downloadStatusSync', () {
    test('requiere una ruta privada configurada explícitamente', () {
      expect(
        () => DownloadService().getSavedStatusesSync(),
        throwsStateError,
      );
    });

    test('copia el archivo de forma síncrona', () {
      final source = writeFile('src/sync.jpg', [4, 5]);

      final result = service.downloadStatusSync(
        createTestStatus(filePath: source.path, fileName: 'sync.jpg'),
      );

      expect(result, '${tempDir.path}/Statuses/sync.jpg');
      expect(File(result).readAsBytesSync(), [4, 5]);
    });

    test('no sobrescribe si ya existe', () {
      final source = writeFile('src/sync.jpg', [4, 5]);
      final status = createTestStatus(
        filePath: source.path,
        fileName: 'sync.jpg',
      );

      service.downloadStatusSync(status);
      source.writeAsBytesSync([7]);
      final result = service.downloadStatusSync(status);

      expect(File(result).readAsBytesSync(), [4, 5]);
    });
  });

  group('getSavedStatusesSync', () {
    test('devuelve lista vacía si no existe la carpeta', () {
      expect(service.getSavedStatusesSync(), isEmpty);
    });

    test('lista los archivos válidos ordenados y filtra desconocidos', () {
      final old = writeFile(
        'Statuses/old.jpg',
        [1],
      );
      old.setLastModifiedSync(DateTime(2020, 1, 1));
      final recent = writeFile(
        'Statuses/new.mp4',
        [1, 2],
      );
      recent.setLastModifiedSync(DateTime(2024, 1, 1));
      writeFile('Statuses/nota.txt', [1]);
      writeFile('Statuses/extension', [1]);
      writeFile('Statuses/Statuses/sub.jpg', [1]);

      final saved = service.getSavedStatusesSync();

      expect(saved.map((s) => s.fileName), ['new.mp4', 'old.jpg']);
      expect(saved.first.mediaType, MediaType.video);
      expect(saved.last.mediaType, MediaType.image);
      expect(saved.first.fileSize, 2);
    });
  });

  group('getSavedStatuses', () {
    test('devuelve lista vacía si no existe la carpeta', () async {
      expect(await service.getSavedStatuses(), isEmpty);
    });

    test('lista los archivos válidos ordenados', () async {
      final old = writeFile(
        'Statuses/old.jpg',
        [1],
      );
      old.setLastModifiedSync(DateTime(2020, 1, 1));
      final recent = writeFile(
        'Statuses/new.mp4',
        [1, 2],
      );
      recent.setLastModifiedSync(DateTime(2024, 1, 1));
      writeFile('Statuses/nota.txt', [1]);
      writeFile('Statuses/Statuses/sub.jpg', [1]);

      final saved = await service.getSavedStatuses();

      expect(saved.map((s) => s.fileName), ['new.mp4', 'old.jpg']);
      expect(saved.first.mediaType, MediaType.video);
    });
  });

  group('getStorageUsage', () {
    test('suma el tamaño de los archivos', () async {
      writeFile('Statuses/a.jpg', List.filled(1024, 0));
      writeFile('Statuses/b.jpg', List.filled(1024, 0));

      expect(await service.getStorageUsage(), '2.0 KB');
    });

    test('sin archivos devuelve 0 B', () async {
      await service.getDownloadDirectory();
      expect(await service.getStorageUsage(), '0 B');
    });
  });
}
