import 'dart:convert';
import 'dart:io';

import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/data/services/video_thumbnail_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late Directory tempDir;
  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;

  const pngBase64 =
      'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAADUlEQVR42mP8z8BQDwAEhQGAhKmMIQAAAABJRU5ErkJggg==';
  final pngBytes = base64Decode(pngBase64);

  setUp(() {
    tempDir = Directory.systemTemp.createTempSync('video_thumb_');
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      (call) async => tempDir.path,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('video_thumbnail'),
      (call) async => Uint8List.fromList(pngBytes),
    );
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(
      const MethodChannel('plugins.flutter.io/path_provider'),
      null,
    );
    messenger.setMockMethodCallHandler(
      const MethodChannel('video_thumbnail'),
      null,
    );
    if (tempDir.existsSync()) tempDir.deleteSync(recursive: true);
  });

  test('genera una miniatura nueva y la guarda en disco', () async {
    final service = VideoThumbnailService.instance;
    final video = '${tempDir.path}/generado.mp4';

    final path = await service.getThumbnail(video);

    expect(path, isNotNull);
    expect(File(path!).readAsBytesSync(), pngBytes);
  });

  test('la segunda llamada usa la caché en memoria', () async {
    final service = VideoThumbnailService.instance;
    final video = '${tempDir.path}/memoria.mp4';

    final first = await service.getThumbnail(video);
    final second = await service.getThumbnail(video);

    expect(first, second);
  });

  test('usa la miniatura existente en disco', () async {
    final service = VideoThumbnailService.instance;
    final video = '${tempDir.path}/disco.mp4';
    final dir = Directory('${tempDir.path}/video_thumbnails')
      ..createSync(recursive: true);
    final existing = File('${dir.path}/disco.jpg')..writeAsBytesSync(pngBytes);

    final path = await service.getThumbnail(video);

    expect(path, existing.path);
  });

  test('devuelve null cuando falla la generación', () async {
    messenger.setMockMethodCallHandler(
      const MethodChannel('video_thumbnail'),
      (call) async => throw PlatformException(code: 'error'),
    );
    final service = VideoThumbnailService.instance;

    final path = await service.getThumbnail('${tempDir.path}/fallo.mp4');

    expect(path, isNull);
  });

  test('calcula la relación de aspecto de la miniatura', () async {
    final service = VideoThumbnailService.instance;
    final video = '${tempDir.path}/aspecto.mp4';
    final dir = Directory('${tempDir.path}/video_thumbnails')
      ..createSync(recursive: true);
    File('${dir.path}/aspecto.jpg').writeAsBytesSync(pngBytes);

    final ratio = await service.getThumbnailAspectRatio(video);

    expect(ratio, 1.0);
  });

  test('aspecto null si no hay miniatura', () async {
    messenger.setMockMethodCallHandler(
      const MethodChannel('video_thumbnail'),
      (call) async => throw PlatformException(code: 'error'),
    );
    final service = VideoThumbnailService.instance;

    final ratio =
        await service.getThumbnailAspectRatio('${tempDir.path}/sin.mp4');

    expect(ratio, isNull);
  });

  test('precache genera las miniaturas de la lista', () async {
    final service = VideoThumbnailService.instance;

    service.precache([
      '${tempDir.path}/p1.mp4',
      '${tempDir.path}/p2.mp4',
    ], concurrency: 2);

    await Future<void>.delayed(const Duration(milliseconds: 200));

    expect(
      File('${tempDir.path}/video_thumbnails/p1.jpg').existsSync(),
      isTrue,
    );
    expect(
      File('${tempDir.path}/video_thumbnails/p2.jpg').existsSync(),
      isTrue,
    );
  });
}
