import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/data/services/saf_service.dart';
import 'package:statuses/utils/file_utils.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  late SafService service;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('com.statuses.statuses/saf');

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('saf_service_');
    service = SafService();
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  group('getGrantedUri', () {
    test('devuelve null si no hay permisos', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      expect(await service.getGrantedUri(), isNull);
    });

    test('devuelve null si la lista está vacía', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => <dynamic>[]);
      expect(await service.getGrantedUri(), isNull);
    });

    test('devuelve el permiso de WhatsApp de solo lectura', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => [
            {
              'uri': 'content://com.whatsapp.provider/status',
              'isRead': true,
            },
          ]);
      final uri = await service.getGrantedUri();
      expect(uri.toString(), 'content://com.whatsapp.provider/status');
    });

    test('acepta rutas .statuses', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => [
            {'uri': 'content://x/.statuses', 'isRead': true},
          ]);
      expect((await service.getGrantedUri())?.path, '/.statuses');
    });

    test('ignora permisos sin lectura o sin relación', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => [
            {'uri': 'content://otro/app', 'isRead': true},
            {'uri': 'content://com.whatsapp/x', 'isRead': false},
            {'uri': null, 'isRead': true},
          ]);
      expect(await service.getGrantedUri(), isNull);
    });

    test('devuelve null ante PlatformException', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'fail'),
      );
      expect(await service.getGrantedUri(), isNull);
    });
  });

  group('requestPermission', () {
    test('devuelve la uri elegida', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => 'content://tree/status',
      );
      expect((await service.requestPermission()).toString(),
          'content://tree/status');
    });

    test('devuelve null si se cancela', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      expect(await service.requestPermission(), isNull);
    });

    test('devuelve null ante error', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'fail'),
      );
      expect(await service.requestPermission(), isNull);
    });
  });

  group('loadStatuses', () {
    test('devuelve lista vacía sin archivos', () async {
      messenger.setMockMethodCallHandler(channel, (call) async => null);
      expect(await service.loadStatuses(Uri.parse('content://tree')), isEmpty);
    });

    test('copia y clasifica los archivos válidos', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'listFiles') {
          return [
            {
              'name': 'foto.jpg',
              'uri': 'content://file/foto',
              'size': 123,
              'lastModified': 1700000000000,
            },
            {
              'name': 'clip.mp4',
              'uri': 'content://file/clip',
              'size': 0,
              'lastModified': 0,
            },
            {
              'name': 'nota.txt',
              'uri': 'content://file/nota',
            },
            {
              'name': '',
              'uri': 'content://file/vacio',
            },
          ];
        }
        if (call.method == 'copyFileToCache') {
          final dest = call.arguments['destPath'] as String;
          File(dest).writeAsBytesSync([1, 2, 3]);
          return null;
        }
        return null;
      });

      final result =
          await service.loadStatuses(Uri.parse('content://tree/statuses'));

      expect(result.map((s) => s.fileName).toSet(), {'foto.jpg', 'clip.mp4'});
      final photo = result.firstWhere((s) => s.fileName == 'foto.jpg');
      final video = result.firstWhere((s) => s.fileName == 'clip.mp4');
      expect(photo.mediaType, MediaType.image);
      expect(photo.fileSize, 123);
      expect(video.mediaType, MediaType.video);
      expect(video.fileSize, 3);
      expect(video.lastModified, isA<DateTime>());
    });

    test('omite archivos cuya copia falla', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'listFiles') {
          return [
            {'name': 'foto.jpg', 'uri': 'content://file/foto'},
          ];
        }
        throw PlatformException(code: 'copy_fail');
      });

      expect(await service.loadStatuses(Uri.parse('content://tree')), isEmpty);
    });

    test('omite archivos si la copia no crea el fichero', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'listFiles') {
          return [
            {'name': 'foto.jpg', 'uri': 'content://file/foto'},
          ];
        }
        return null;
      });

      expect(await service.loadStatuses(Uri.parse('content://tree')), isEmpty);
    });

    test('reutiliza la caché reciente sin volver a copiar', () async {
      var copies = 0;
      final cacheDir = Directory('${tempDir.path}/saf_statuses_cache')
        ..createSync(recursive: true);
      final cached = File('${cacheDir.path}/foto.jpg')
        ..writeAsBytesSync([9]);
      final now = DateTime.now().millisecondsSinceEpoch;

      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'listFiles') {
          return [
            {
              'name': 'foto.jpg',
              'uri': 'content://file/foto',
              'size': 50,
              'lastModified': now,
            },
          ];
        }
        if (call.method == 'copyFileToCache') copies++;
        return null;
      });

      final result = await service.loadStatuses(Uri.parse('content://tree'));

      expect(copies, 0);
      expect(result.single.filePath, cached.path);
      expect(result.single.fileSize, 50);
    });

    test('vuelve a copiar si la caché está obsoleta', () async {
      var copies = 0;
      final cacheDir = Directory('${tempDir.path}/saf_statuses_cache')
        ..createSync(recursive: true);
      final cached = File('${cacheDir.path}/foto.jpg')
        ..writeAsBytesSync([9]);
      cached.setLastModifiedSync(DateTime(2020, 1, 1));

      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'listFiles') {
          return [
            {
              'name': 'foto.jpg',
              'uri': 'content://file/foto',
              'size': 50,
              'lastModified': DateTime(2024, 1, 1).millisecondsSinceEpoch,
            },
          ];
        }
        if (call.method == 'copyFileToCache') {
          copies++;
          final dest = call.arguments['destPath'] as String;
          File(dest).writeAsBytesSync([1, 2]);
        }
        return null;
      });

      final result = await service.loadStatuses(Uri.parse('content://tree'));

      expect(copies, 1);
      expect(result.single.filePath, cached.path);
      expect(result.single.fileSize, 50);
    });

    test('sanea nombres con rutas', () async {
      messenger.setMockMethodCallHandler(channel, (call) async {
        if (call.method == 'listFiles') {
          return [
            {'name': '../evil.jpg', 'uri': 'content://file/evil'},
          ];
        }
        if (call.method == 'copyFileToCache') {
          final dest = call.arguments['destPath'] as String;
          File(dest).writeAsBytesSync([1]);
        }
        return null;
      });

      final result = await service.loadStatuses(Uri.parse('content://tree'));

      expect(result.single.fileName, '../evil.jpg');
      expect(result.single.filePath, contains('evil.jpg'));
      expect(result.single.filePath, isNot(contains('..')));
    });
  });

  group('releasePermission', () {
    test('invoca el canal', () async {
      String? released;
      messenger.setMockMethodCallHandler(channel, (call) async {
        released = call.arguments['uri'] as String?;
        return null;
      });

      await service.releasePermission(Uri.parse('content://tree'));

      expect(released, 'content://tree');
    });

    test('ignora errores', () async {
      messenger.setMockMethodCallHandler(
        channel,
        (call) async => throw PlatformException(code: 'fail'),
      );
      await service.releasePermission(Uri.parse('content://tree'));
    });
  });

  group('clearCache', () {
    test('elimina la carpeta de caché', () async {
      final dir = Directory('${tempDir.path}/saf_statuses_cache')
        ..createSync(recursive: true);
      File('${dir.path}/a.jpg').writeAsBytesSync([1]);

      await service.clearCache();

      expect(dir.existsSync(), isFalse);
    });

    test('no falla si no existe', () async {
      await service.clearCache();
    });
  });
}
