import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/data/repositories/status_repository.dart';
import 'package:statuses/data/services/metadata_index_cache.dart';
import 'package:statuses/utils/file_utils.dart';

import '../../mocks.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  const safChannel = MethodChannel('com.statuses.statuses/saf');
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  late Directory root;
  late Directory firstDir;
  late Directory secondDir;
  late MetadataIndexCache indexCache;

  setUp(() {
    messenger.setMockMethodCallHandler(safChannel, (call) async => null);
    root = Directory.systemTemp.createTempSync('status_repo_');
    firstDir = Directory('${root.path}/first')..createSync();
    secondDir = Directory('${root.path}/second')..createSync();
    indexCache = MetadataIndexCache(
      directoryProvider: () async => Directory('${root.path}/cache'),
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(safChannel, null);
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  File writeFile(Directory dir, String name, {DateTime? modified}) {
    final file = File('${dir.path}/$name')..writeAsBytesSync([1, 2, 3]);
    if (modified != null) file.setLastModifiedSync(modified);
    return file;
  }

  group('loadStatuses', () {
    test('carga archivos de varios directorios, filtra y ordena', () async {
      writeFile(firstDir, 'foto.jpg', modified: DateTime(2020, 1, 1));
      writeFile(firstDir, 'nota.txt');
      writeFile(firstDir, 'sin_extension');
      writeFile(secondDir, 'clip.mp4', modified: DateTime(2024, 1, 1));
      // Duplicado por nombre: se conserva el primero.
      writeFile(secondDir, 'FOTO.JPG', modified: DateTime(2025, 1, 1));

      final repo = StatusRepository(
        statusPaths: [firstDir.path, secondDir.path],
        indexCache: indexCache,
      );

      final result = await repo.loadStatuses();

      expect(result.map((s) => s.fileName.toLowerCase()),
          ['clip.mp4', 'foto.jpg']);
      expect(result.first.mediaType, MediaType.video);
      expect(result.last.mediaType, MediaType.image);
      expect(result.last.fileSize, 3);
    });

    test('devuelve la caché durante el TTL', () async {
      writeFile(firstDir, 'foto.jpg');
      final repo = StatusRepository(
        statusPaths: [firstDir.path],
        indexCache: indexCache,
      );

      final first = await repo.loadStatuses();
      writeFile(firstDir, 'nueva.jpg');
      final second = await repo.loadStatuses();

      expect(second.length, first.length);
    });

    test('reconcilia un índice persistido cuando cambia la carpeta', () async {
      writeFile(firstDir, 'existente.jpg', modified: DateTime(2020));
      await StatusRepository(
        statusPaths: [firstDir.path],
        indexCache: indexCache,
      ).loadStatuses();

      await Future<void>.delayed(const Duration(milliseconds: 1100));
      writeFile(firstDir, 'nuevo.jpg', modified: DateTime(2021));

      List<StatusFile>? cached;
      final statuses = await StatusRepository(
        statusPaths: [firstDir.path],
        indexCache: indexCache,
      ).loadStatuses(onCached: (files) => cached = files);

      expect(cached?.map((status) => status.fileName), ['existente.jpg']);
      expect(
        statuses.map((status) => status.fileName).toSet(),
        {'existente.jpg', 'nuevo.jpg'},
      );
    });

    test('sin directorios ni SAF devuelve lista vacía', () async {
      final repo = StatusRepository(
        statusPaths: ['${root.path}/nope'],
        indexCache: indexCache,
      );
      expect(await repo.loadStatuses(), isEmpty);
    });

    test('usa SAF cuando no hay directorios', () async {
      final saf = FakeSafService()
        ..grantedUri = Uri.parse('content://tree')
        ..statuses = [createTestStatus(fileName: 'remoto.jpg')];
      final repo = StatusRepository(
        safService: saf,
        statusPaths: ['${root.path}/nope'],
        indexCache: indexCache,
      );

      final result = await repo.loadStatuses();

      expect(result.single.fileName, 'remoto.jpg');
    });

    test('usa SAF cuando existe permiso concedido', () async {
      final saf = FakeSafService()..grantedUri = Uri.parse('content://tree');
      final repo = StatusRepository(
        safService: saf,
        statusPaths: ['${root.path}/nope'],
        indexCache: indexCache,
      );

      expect(await repo.loadStatuses(), isEmpty);
    });
  });

  group('hasStatusDirectory', () {
    test('true si hay un directorio', () async {
      final repo = StatusRepository(
        statusPaths: [firstDir.path],
        indexCache: indexCache,
      );
      expect(await repo.hasStatusDirectory(), isTrue);
    });

    test('true si hay permiso SAF', () async {
      final saf = FakeSafService()..grantedUri = Uri.parse('content://tree');
      final repo = StatusRepository(
        safService: saf,
        statusPaths: ['${root.path}/nope'],
        indexCache: indexCache,
      );
      expect(await repo.hasStatusDirectory(), isTrue);
    });

    test('false sin directorios ni SAF', () async {
      final repo = StatusRepository(
        statusPaths: ['${root.path}/nope'],
        indexCache: indexCache,
      );
      expect(await repo.hasStatusDirectory(), isFalse);
    });
  });

  group('needsSafFallback', () {
    test('false si hay directorio', () async {
      final repo = StatusRepository(
        statusPaths: [firstDir.path],
        indexCache: indexCache,
      );
      expect(await repo.needsSafFallback(), isFalse);
    });

    test('true sin directorios ni SAF', () async {
      final repo = StatusRepository(
        statusPaths: ['${root.path}/nope'],
        indexCache: indexCache,
      );
      expect(await repo.needsSafFallback(), isTrue);
    });

    test('false si ya hay SAF', () async {
      final saf = FakeSafService()..grantedUri = Uri.parse('content://tree');
      final repo = StatusRepository(
        safService: saf,
        statusPaths: ['${root.path}/nope'],
        indexCache: indexCache,
      );
      expect(await repo.needsSafFallback(), isFalse);
    });
  });

  test('requestSafPermission delega en el servicio', () async {
    final saf = FakeSafService()..requestedUri = Uri.parse('content://nuevo');
    final repo = StatusRepository(
      safService: saf,
      statusPaths: ['${root.path}/nope'],
      indexCache: indexCache,
    );

    expect((await repo.requestSafPermission()).toString(), 'content://nuevo');
  });

  test('copyToDirectory copia el archivo', () async {
    final source = writeFile(firstDir, 'origen.jpg');
    final dest = Directory('${root.path}/dest')..createSync();
    final repo = StatusRepository(
      statusPaths: [firstDir.path],
      indexCache: indexCache,
    );

    await repo.copyToDirectory(
      createTestStatus(filePath: source.path, fileName: 'origen.jpg'),
      dest.path,
    );

    expect(File('${dest.path}/origen.jpg').existsSync(), isTrue);
  });
}
