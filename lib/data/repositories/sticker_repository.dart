import 'dart:async';
import 'dart:convert';
import 'dart:io';
import 'dart:isolate';

import 'package:crypto/crypto.dart';
import 'package:flutter/foundation.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/data/models/sticker_file.dart';
import 'package:statuses/data/services/metadata_index_cache.dart';

typedef StickerScanProgress = void Function(
  List<StickerFile> updates,
  int scannedFiles,
);

class StickerRepository {
  static const _progressBatchSize = 100;
  static const _cacheVersion = 1;

  final List<String> _stickerPaths;
  final MetadataIndexCache _indexCache;
  Map<String, StickerFile> _fileIndex = {};
  Map<String, int> _directoryModifiedAt = {};
  bool _cacheLoaded = false;
  bool _hasCachedIndex = false;

  StickerRepository({
    List<String>? stickerPaths,
    MetadataIndexCache? indexCache,
  })  : _stickerPaths = stickerPaths ?? AppConstants.whatsappStickerPaths,
        _indexCache = indexCache ?? MetadataIndexCache();

  Future<List<StickerFile>?> loadCachedStickers() async {
    if (_cacheLoaded) {
      return _hasCachedIndex ? _uniqueStickerFiles(_fileIndex.values) : null;
    }

    final cache = await _indexCache.read('stickers');
    _cacheLoaded = true;
    if (cache == null ||
        cache['version'] != _cacheVersion ||
        !_matchesSourcePaths(cache['sourcePaths'])) {
      return null;
    }

    final entries = cache['entries'];
    if (entries is! List) {
      debugPrint('[CACHE] Invalid stickers index: entries are missing.');
      return null;
    }

    try {
      final files = <StickerFile>[];
      for (final entry in entries) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException('Invalid sticker metadata cache entry.');
        }
        files.add(StickerFile.fromCacheJson(entry));
      }
      final rawDirectories = cache['directories'];
      if (rawDirectories is! List) {
        throw const FormatException('Invalid sticker directory cache.');
      }
      final directories = <String, int>{};
      for (final entry in rawDirectories) {
        if (entry is! Map<String, dynamic> ||
            entry['path'] is! String ||
            entry['modified'] is! int) {
          throw const FormatException('Invalid sticker directory cache entry.');
        }
        directories[entry['path'] as String] = entry['modified'] as int;
      }
      _fileIndex = {
        for (final file in files) _filePathKey(file.filePath): file,
      };
      _directoryModifiedAt = directories;
      _hasCachedIndex = true;
      return _uniqueStickerFiles(files);
    } on FormatException catch (error) {
      debugPrint('[CACHE] Invalid stickers index entries: $error');
      _fileIndex = {};
      return null;
    }
  }

  Future<List<StickerFile>> loadStickers({
    StickerScanProgress? onProgress,
    void Function(List<StickerFile>)? onCached,
  }) async {
    if (_stickerPaths.isEmpty) {
      _fileIndex = {};
      _cacheLoaded = true;
      _hasCachedIndex = true;
      return const [];
    }

    final cachedStickers = await loadCachedStickers();
    if (cachedStickers != null) onCached?.call(cachedStickers);
    if (cachedStickers != null && await _directoryIndexIsCurrent()) {
      return cachedStickers;
    }

    final results = ReceivePort();
    final errors = ReceivePort();
    final result = Completer<List<StickerFile>>();
    final responseHandler = _StickerScanResponseHandler(
      result: result,
      onProgress: onProgress,
      onDone: (files, directoryModifiedAt) {
        _fileIndex = {
          for (final file in files) _filePathKey(file.filePath): file,
        };
        _directoryModifiedAt = directoryModifiedAt;
      },
    );
    Isolate? worker;

    final resultSubscription = results.listen(responseHandler.handle);
    final errorSubscription = errors.listen(responseHandler.handleIsolateError);

    try {
      worker = await Isolate.spawn<List<Object?>>(
        _scanStickersInIsolate,
        [
          List<String>.of(_stickerPaths),
          results.sendPort,
          List<StickerFile>.of(_fileIndex.values),
        ],
        onError: errors.sendPort,
      );
      responseHandler.worker = worker;
      final stickers = await result.future;
      await _writeCache(_fileIndex.values);
      return stickers;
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
    await _refreshDirectorySnapshots(changedPaths);
    final stickers = _uniqueStickerFiles(_fileIndex.values);
    await _writeCache(_fileIndex.values);
    return stickers;
  }

  bool _matchesSourcePaths(Object? cachedPaths) {
    if (cachedPaths is! List || cachedPaths.length != _stickerPaths.length) {
      return false;
    }
    for (var index = 0; index < _stickerPaths.length; index++) {
      if (cachedPaths[index] != _stickerPaths[index]) return false;
    }
    return true;
  }

  Future<void> _writeCache(Iterable<StickerFile> files) {
    _hasCachedIndex = true;
    return _indexCache.write('stickers', {
      'version': _cacheVersion,
      'sourcePaths': _stickerPaths,
      'entries': files.map((file) => file.toCacheJson()).toList(),
      'directories': _directoryModifiedAt.entries
          .map((entry) => {
                'path': entry.key,
                'modified': entry.value,
              })
          .toList(),
    });
  }

  Future<bool> _directoryIndexIsCurrent() async {
    final normalizedDirectories = _directoryModifiedAt.map(
      (path, modified) => MapEntry(_filePathKey(path), modified),
    );
    for (final stickerPath in _stickerPaths) {
      final rootKey = _filePathKey(stickerPath);
      if (await Directory(stickerPath).exists() !=
          normalizedDirectories.containsKey(rootKey)) {
        return false;
      }
    }

    for (final entry in normalizedDirectories.entries) {
      try {
        final stat = await Directory(entry.key).stat();
        if (stat.type != FileSystemEntityType.directory ||
            stat.modified.millisecondsSinceEpoch != entry.value) {
          return false;
        }
      } on FileSystemException {
        return false;
      }
    }
    return true;
  }

  Future<void> _refreshDirectorySnapshots(List<String> paths) async {
    for (final path in paths) {
      var directory = Directory(File(path).parent.path);
      while (_isInsideStickerDirectory(directory.path)) {
        if (await directory.exists()) {
          try {
            final stat = await directory.stat();
            _directoryModifiedAt[_filePathKey(directory.path)] =
                stat.modified.millisecondsSinceEpoch;
          } on FileSystemException catch (error) {
            debugPrint(
              '[CACHE] Could not update sticker directory snapshot: $error',
            );
          }
        }
        if (_stickerPaths.any(
          (root) => _filePathKey(root) == _filePathKey(directory.path),
        )) {
          break;
        }
        directory = directory.parent;
      }
    }
  }

  bool _isInsideStickerDirectory(String path) {
    final normalizedPath = _filePathKey(path);
    return _stickerPaths.any((root) {
      final normalizedRoot = _filePathKey(root);
      return normalizedPath == normalizedRoot ||
          normalizedPath.startsWith('$normalizedRoot/');
    });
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
  final void Function(List<StickerFile>, Map<String, int>) onDone;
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
      final rawDirectories = message['directories'];
      if (rawDirectories is! List) {
        throw const FormatException('Invalid sticker scan directory response.');
      }
      final directories = <String, int>{};
      for (final entry in rawDirectories) {
        if (entry is! Map<String, dynamic> ||
            entry['path'] is! String ||
            entry['modified'] is! int) {
          throw const FormatException('Invalid sticker scan directory entry.');
        }
        directories[entry['path'] as String] = entry['modified'] as int;
      }
      onDone(files, directories);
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
  final cachedFiles = List<StickerFile>.from(arguments[2] as List);
  final scan = _StickerScanAccumulator(sendPort, cachedFiles);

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
  scan.recordDirectory(directory);

  for (final entity in directory.listSync(
    recursive: true,
    followLinks: false,
  )) {
    scan.processEntity(entity);
  }
}

class _StickerScanAccumulator {
  _StickerScanAccumulator(this.sendPort, List<StickerFile> cachedFiles)
      : _cachedByPath = {
          for (final file in cachedFiles) _filePathKey(file.filePath): file,
        };

  final SendPort sendPort;
  final Map<String, StickerFile> _cachedByPath;
  final directoryModifiedAt = <String, int>{};
  final stickersByHash = <String, StickerFile>{};
  final stickersByPath = <String, StickerFile>{};
  final updates = <StickerFile>[];
  int scannedFiles = 0;

  void recordDirectory(Directory directory) {
    final stat = directory.statSync();
    if (stat.type == FileSystemEntityType.directory) {
      directoryModifiedAt[_filePathKey(directory.path)] =
          stat.modified.millisecondsSinceEpoch;
    }
  }

  void processEntity(FileSystemEntity entity) {
    if (entity is Directory) {
      recordDirectory(entity);
      return;
    }
    if (entity is! File) return;
    scannedFiles++;
    if (entity.path.toLowerCase().endsWith('.webp')) {
      final file = entity;
      final stat = file.statSync();
      final cached = _cachedByPath[_filePathKey(file.path)];
      if (cached != null &&
          cached.fileSize == stat.size &&
          cached.lastModified.isAtSameMomentAs(stat.modified)) {
        _recordSticker(cached, reportUpdate: false);
      } else {
        _processWebpFile(file, stat);
      }
    }
    _sendProgressIfBatchComplete();
  }

  void _processWebpFile(File file, FileStat stat) {
    final bytes = file.readAsBytesSync();
    if (!_isWebp(bytes)) return;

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

  void _recordSticker(StickerFile sticker, {bool reportUpdate = true}) {
    stickersByPath[sticker.filePath] = sticker;
    final existing = stickersByHash[sticker.contentHash];
    if (existing == null ||
        sticker.lastModified.isAfter(existing.lastModified)) {
      stickersByHash[sticker.contentHash] = sticker;
      if (reportUpdate) updates.add(sticker);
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
      'directories': directoryModifiedAt.entries
          .map((entry) => {
                'path': entry.key,
                'modified': entry.value,
              })
          .toList(),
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
