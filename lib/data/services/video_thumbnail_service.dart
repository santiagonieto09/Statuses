import 'dart:io';
import 'dart:ui' as ui;
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:get_thumbnail_video/video_thumbnail.dart';
import 'package:get_thumbnail_video/src/image_format.dart'; // ignore: implementation_imports

class VideoThumbnailService {
  static final VideoThumbnailService _instance = VideoThumbnailService._();
  static VideoThumbnailService get instance => _instance;
  VideoThumbnailService._();

  static const _cacheDir = 'video_thumbnails';

  final Map<String, String?> _memoryCache = {};
  final Map<String, Future<String?>> _pending = {};
  final Map<String, double?> _aspectCache = {};

  Future<String?> getThumbnail(String videoPath) async {
    if (_memoryCache.containsKey(videoPath)) {
      return _memoryCache[videoPath];
    }
    if (_pending.containsKey(videoPath)) {
      return _pending[videoPath];
    }
    final future = _generate(videoPath);
    _pending[videoPath] = future;
    return future;
  }

  /// Devuelve la relación de aspecto de la miniatura del video.
  ///
  /// La miniatura la genera `MediaMetadataRetriever`, que aplica la rotación
  /// del contenedor, por lo que su aspecto coincide con el que debe tener la
  /// caja del reproductor. Se cachea para no decodificar la imagen cada vez
  /// que se abre el video.
  Future<double?> getThumbnailAspectRatio(String videoPath) async {
    if (_aspectCache.containsKey(videoPath)) {
      return _aspectCache[videoPath];
    }
    final thumbPath = await getThumbnail(videoPath);
    if (thumbPath == null) {
      _aspectCache[videoPath] = null;
      return null;
    }
    ui.Codec? codec;
    ui.Image? image;
    try {
      final bytes = await File(thumbPath).readAsBytes();
      if (bytes.isEmpty) {
        _aspectCache[videoPath] = null;
        return null;
      }
      codec = await ui.instantiateImageCodec(bytes);
      final frame = await codec.getNextFrame();
      image = frame.image;
      final ratio = image.width > 0 && image.height > 0
          ? image.width / image.height
          : null;
      _aspectCache[videoPath] = ratio;
      return ratio;
    } catch (_) {
      _aspectCache[videoPath] = null;
      return null;
    } finally {
      image?.dispose();
      codec?.dispose();
    }
  }

  void precache(List<String> videoPaths, {int concurrency = 3}) {
    int index = 0;
    void processNext() {
      if (index >= videoPaths.length) {
        return;
      }
      final path = videoPaths[index++];
      getThumbnail(path).then((_) => processNext());
    }

    final count =
        concurrency < videoPaths.length ? concurrency : videoPaths.length;
    for (int i = 0; i < count; i++) {
      processNext();
    }
  }

  Future<String?> _generate(String videoPath) async {
    try {
      final base = await getTemporaryDirectory();
      final dir = Directory('${base.path}/$_cacheDir');
      if (!dir.existsSync()) dir.createSync(recursive: true);

      final name = '${p.basenameWithoutExtension(videoPath)}.jpg';
      final thumbFile = File('${dir.path}/$name');

      if (thumbFile.existsSync()) {
        final bytes = await thumbFile.readAsBytes();
        if (bytes.isNotEmpty) {
          _memoryCache[videoPath] = thumbFile.path;
          return thumbFile.path;
        }
      }

      final bytes = await VideoThumbnail.thumbnailData(
        video: videoPath,
        imageFormat: ImageFormat.JPEG,
        maxWidth: 300,
        quality: 75,
      );

      if (bytes.isEmpty) {
        return null;
      }

      await thumbFile.writeAsBytes(bytes);
      _memoryCache[videoPath] = thumbFile.path;
      return thumbFile.path;
    } catch (_) {
      return null;
    }
  }
}
