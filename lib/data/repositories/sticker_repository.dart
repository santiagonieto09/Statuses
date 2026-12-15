import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/data/models/sticker_file.dart';

typedef StickerScanProgress = void Function(
  List<StickerFile> updates,
  int scannedFiles,
);

class StickerRepository {
  static const _progressBatchSize = 100;

  final List<String> _stickerPaths;
  Map<String, StickerFile> _fileIndex = {};

  StickerRepository({List<String>? stickerPaths})
      : _stickerPaths = stickerPaths ?? AppConstants.whatsappStickerPaths;

  Future<List<StickerFile>> loadStickers({
    StickerScanProgress? onProgress,
  }) async {
    if (_stickerPaths.isEmpty) {
      _fileIndex = {};
      return const [];
    }

    final results = ReceivePort();
    final errors = ReceivePort();
    final result = Completer<List<StickerFile>>();
    final responseHandler = _StickerScanResponseHandler(
      result: result,
      onProgress: onProgress,
      onDone: (files) {
        _fileIndex = {
          for (final file in files) _filePathKey(file.filePath): file,
        };
      },
    );
    Isolate? worker;

    final resultSubscription = results.listen(responseHandler.handle);
    final errorSubscription = errors.listen(responseHandler.handleIsolateError);

    try {
      worker = await Isolate.spawn<List<Object?>>(
        _scanStickersInIsolate,
        [List<String>.of(_stickerPaths), results.sendPort],
        onError: errors.sendPort,
      );
      responseHandler.worker = worker;
      return await result.future;
    } finally {
      worker?.kill(priority: Isolate.immediate);
      await resultSubscription.cancel();
      await errorSubscription.cancel();
      results.close();
      errors.close();
    }
  }

  Future<List<StickerFile>> updateFiles(List<String> paths) async {
    final changedPaths = paths.toSet().toList();
    if (changedPaths.isEmpty) return _uniqueStickerFiles(_fileIndex.values);

    final scannedFiles = await Isolate.run(
      () => _scanStickerPathsSync(changedPaths),
    );
    for (final path in changedPaths) {
      _fileIndex.remove(_filePathKey(path));
    }
    for (final sticker in scannedFiles) {
      _fileIndex[_filePathKey(sticker.filePath)] = sticker;
    }
    return _uniqueStickerFiles(_fileIndex.values);
  }
}

class _StickerScanResponseHandler {
  _StickerScanResponseHandler({
    required this.result,
    required this.onProgress,
    required this.onDone,
  });

  final Completer<List<StickerFile>> result;
  final StickerScanProgress? onProgress;
  final void Function(List<StickerFile>) onDone;
  Isolate? worker;

  void handle(dynamic message) {
    if (message is! Map) {
      _completeError(StateError('Invalid sticker scan response.'));
      return;
    }

    switch (message['type']) {
      case 'progress':
        _handleProgress(message);
      case 'done':
        _handleDone(message);
      case 'error':
        _handleWorkerError(message);
    }
  }

  void _handleProgress(Map<dynamic, dynamic> message) {
    try {
      onProgress?.call(
        List<StickerFile>.from(message['updates'] as List),
        message['scannedFiles'] as int,
      );
    } catch (error, stackTrace) {
      _completeError(error, stackTrace);
      worker?.kill(priority: Isolate.immediate);
    }
  }

  void _handleDone(Map<dynamic, dynamic> message) {
    if (result.isCompleted) return;
    try {
      final files = List<StickerFile>.from(message['files'] as List);
      final stickers = List<StickerFile>.from(message['stickers'] as List);
      onDone(files);
      result.complete(stickers);
    } catch (error, stackTrace) {
      _completeError(error, stackTrace);
    }
  }

  void _handleWorkerError(Map<dynamic, dynamic> message) {
    _completeError(
      StateError('${message['message']}\n${message['stackTrace']}'),
    );
  }

  void handleIsolateError(dynamic message) {
    final details =
        message is List && message.isNotEmpty ? message.first : message;
    _completeError(StateError('Sticker scan isolate failed: $details'));
  }

  void _completeError(Object error, [StackTrace? stackTrace]) {
    if (result.isCompleted) return;
    if (stackTrace == null) {
      result.completeError(error);
    } else {
      result.completeError(error, stackTrace);
    }
  }
}

void _scanStickersInIsolate(List<Object?> arguments) {
  final paths = arguments[0] as List<String>;
  final sendPort = arguments[1] as SendPort;
  final scan = _StickerScanAccumulator(sendPort);

  try {
    for (final path in paths) {
      _scanStickerDirectory(path, scan);
    }
    scan.finish();
  } catch (error, stackTrace) {
    sendPort.send({
      'type': 'error',
      'message': error.toString(),
      'stackTrace': stackTrace.toString(),
    });
  }
}

void _scanStickerDirectory(String path, _StickerScanAccumulator scan) {
  final directory = Directory(path);
  if (!directory.existsSync()) return;

  for (final entity in directory.listSync(
    recursive: true,
    followLinks: false,
  )) {
    scan.processEntity(entity);
  }
}

class _StickerScanAccumulator {
  _StickerScanAccumulator(this.sendPort);

  final SendPort sendPort;
  final stickersByHash = <String, StickerFile>{};
  final stickersByPath = <String, StickerFile>{};
  final updates = <StickerFile>[];
  int scannedFiles = 0;

  void processEntity(FileSystemEntity entity) {
    if (entity is! File) return;
    scannedFiles++;
    if (entity.path.toLowerCase().endsWith('.webp')) {
      _processWebpFile(entity);
    }
    _sendProgressIfBatchComplete();
  }

  void _processWebpFile(File file) {
    final bytes = file.readAsBytesSync();
    if (!_isWebp(bytes)) return;

    final stat = file.statSync();
    final hash = sha256.convert(bytes).toString();
    _recordSticker(
      StickerFile(
        filePath: file.path,
        fileName: file.uri.pathSegments.last,
        fileSize: stat.size,
        lastModified: stat.modified,
        isAnimated: _isAnimatedWebp(bytes),
        contentHash: hash,
      ),
    );
  }

  void _recordSticker(StickerFile sticker) {
    stickersByPath[sticker.filePath] = sticker;
    final existing = stickersByHash[sticker.contentHash];
    if (existing == null ||
        sticker.lastModified.isAfter(existing.lastModified)) {
      stickersByHash[sticker.contentHash] = sticker;
      updates.add(sticker);
    }
  }

  void _sendProgressIfBatchComplete() {
    if (scannedFiles % StickerRepository._progressBatchSize != 0) return;
    _sendProgress(sendPort, updates, scannedFiles);
    updates.clear();
  }

  void finish() {
    if (updates.isNotEmpty ||
        scannedFiles % StickerRepository._progressBatchSize != 0) {
      _sendProgress(sendPort, updates, scannedFiles);
    }
    final stickers = stickersByHash.values.toList()
      ..sort((a, b) => b.lastModified.compareTo(a.lastModified));
    sendPort.send({
      'type': 'done',
      'stickers': stickers,
      'files': stickersByPath.values.toList(),
    });
  }
}

List<StickerFile> _scanStickerPathsSync(List<String> paths) {
  final stickers = <StickerFile>[];
  for (final path in paths) {
    if (!path.toLowerCase().endsWith('.webp')) continue;
    final file = File(path);
    if (!file.existsSync()) continue;

    final bytes = file.readAsBytesSync();
    if (!_isWebp(bytes)) continue;

    final stat = file.statSync();
    stickers.add(
      StickerFile(
        filePath: file.path,
        fileName: file.uri.pathSegments.last,
        fileSize: stat.size,
        lastModified: stat.modified,
        isAnimated: _isAnimatedWebp(bytes),
        contentHash: sha256.convert(bytes).toString(),
      ),
    );
  }
  return stickers;
}

List<StickerFile> _uniqueStickerFiles(Iterable<StickerFile> files) {
  final stickersByHash = <String, StickerFile>{};
  for (final sticker in files) {
    final existing = stickersByHash[sticker.contentHash];
    if (existing == null ||
        sticker.lastModified.isAfter(existing.lastModified)) {
      stickersByHash[sticker.contentHash] = sticker;
    }
  }
  return stickersByHash.values.toList()
    ..sort((a, b) => b.lastModified.compareTo(a.lastModified));
}

String _filePathKey(String path) {
  final normalizedPath = path.replaceAll('\\', '/');
  return Platform.isWindows ? normalizedPath.toLowerCase() : normalizedPath;
}

void _sendProgress(
  SendPort sendPort,
  List<StickerFile> updates,
  int scannedFiles,
) {
  sendPort.send({
    'type': 'progress',
    'updates': List<StickerFile>.of(updates),
    'scannedFiles': scannedFiles,
  });
}

bool _isWebp(List<int> bytes) =>
    bytes.length >= 12 &&
    ascii.decode(bytes.sublist(0, 4), allowInvalid: true) == 'RIFF' &&
    ascii.decode(bytes.sublist(8, 12), allowInvalid: true) == 'WEBP';

bool _isAnimatedWebp(List<int> bytes) {
  if (!_isWebp(bytes)) return false;

  var offset = 12;
  var hasAnimationFlag = false;
  var hasAnimationMetadata = false;
  var hasAnimationFrame = false;
  while (offset + 8 <= bytes.length) {
    final chunkType =
        ascii.decode(bytes.sublist(offset, offset + 4), allowInvalid: true);
    final chunkSize = bytes[offset + 4] |
        (bytes[offset + 5] << 8) |
        (bytes[offset + 6] << 16) |
        (bytes[offset + 7] << 24);
    final nextOffset = offset + 8 + chunkSize + (chunkSize.isOdd ? 1 : 0);
    if (nextOffset > bytes.length) return false;
    if (chunkType == 'VP8X' && chunkSize > 0) {
      hasAnimationFlag = (bytes[offset + 8] & 0x02) != 0;
    } else if (chunkType == 'ANIM') {
      hasAnimationMetadata = true;
    } else if (chunkType == 'ANMF') {
      hasAnimationFrame = true;
    }
    offset = nextOffset;
  }

  return hasAnimationFlag && hasAnimationMetadata && hasAnimationFrame;
}
