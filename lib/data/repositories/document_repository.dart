import 'dart:async';
import 'dart:io';
import 'dart:isolate';

import 'package:flutter/foundation.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/data/models/document_entry.dart';
import 'package:statuses/data/services/document_classifier.dart';
import 'package:statuses/data/services/metadata_index_cache.dart';

class DocumentRepository {
  DocumentRepository({
    List<String>? documentPaths,
    MetadataIndexCache? indexCache,
  })  : _documentPaths = documentPaths ?? AppConstants.whatsappDocumentPaths,
        _indexCache = indexCache ?? MetadataIndexCache();

  static const _cacheVersion = 2;
  final List<String> _documentPaths;
  final MetadataIndexCache _indexCache;
  Map<String, DocumentEntry> _entries = {};
  Map<String, int> _directoryModifiedAt = {};
  List<DocumentEntry>? _sortedEntriesCache;
  bool _cacheLoaded = false;
  bool _hasCachedIndex = false;

  /// Carga el índice de documentos.
  ///
  /// Las comprobaciones automáticas usan los snapshots de los directorios
  /// para detectar altas, bajas y renombrados sin hacer stat de cada archivo.
  /// `forceRefresh` fuerza un escaneo completo que reconcilia tamaño y fecha.
  Future<List<DocumentEntry>> loadDocuments({
    bool forceRefresh = false,
    void Function(List<DocumentEntry>)? onCached,
  }) async {
    if (_documentPaths.isEmpty) {
      _entries = {};
      _directoryModifiedAt = {};
      _sortedEntriesCache = null;
      _cacheLoaded = true;
      _hasCachedIndex = true;
      return const [];
    }

    final cached = await loadCachedDocuments();
    if (cached != null) onCached?.call(cached);
    if (!forceRefresh && cached != null && await _directoriesAreCurrent()) {
      return cached;
    }
    return _scanAndStore();
  }

  Future<List<DocumentEntry>> _scanAndStore() async {
    final paths = List<String>.of(_documentPaths);
    final cachedEntries = List<DocumentEntry>.of(_entries.values);
    final result = await Isolate.run(
      () => _scanDocumentPaths(paths, cachedEntries),
    );
    _entries = {
      for (final entry in result.entries) _pathKey(entry.filePath): entry,
    };
    _directoryModifiedAt = result.directoryModifiedAt;
    _sortedEntriesCache = null;
    await _writeCache();
    return _sortedEntries();
  }

  Future<List<DocumentEntry>?> loadCachedDocuments() async {
    if (_cacheLoaded) {
      return _hasCachedIndex ? _sortedEntries() : null;
    }

    final cache = await _indexCache.read('documents');
    _cacheLoaded = true;
    if (cache == null ||
        cache['version'] != _cacheVersion ||
        !_matchesSourcePaths(cache['sourcePaths'])) {
      return null;
    }

    try {
      final rawEntries = cache['entries'];
      final rawDirectories = cache['directories'];
      if (rawEntries is! List || rawDirectories is! List) {
        throw const FormatException('Document index data is missing.');
      }

      final entries = <String, DocumentEntry>{};
      for (final rawEntry in rawEntries) {
        if (rawEntry is! Map<String, dynamic>) {
          throw const FormatException('Invalid document cache entry.');
        }
        final entry = DocumentEntry.fromCacheJson(rawEntry);
        entries[_pathKey(entry.filePath)] = entry;
      }
      final directories = <String, int>{};
      for (final rawDirectory in rawDirectories) {
        if (rawDirectory is! Map<String, dynamic> ||
            rawDirectory['path'] is! String ||
            rawDirectory['modified'] is! int) {
          throw const FormatException('Invalid document directory snapshot.');
        }
        directories[rawDirectory['path'] as String] =
            rawDirectory['modified'] as int;
      }

      _entries = entries;
      _directoryModifiedAt = directories;
      _sortedEntriesCache = null;
      _hasCachedIndex = true;
      return _sortedEntries();
    } on FormatException catch (error) {
      debugPrint('[CACHE] Invalid document index: $error');
      _entries = {};
      _directoryModifiedAt = {};
      _sortedEntriesCache = null;
      _hasCachedIndex = false;
      return null;
    }
  }

  Future<void> deleteDocument(DocumentEntry entry) async {
    final file = File(entry.filePath);
    if (await file.exists()) await file.delete();
    _entries.remove(_pathKey(entry.filePath));
    _sortedEntriesCache = null;
    await _refreshDirectorySnapshots(entry.filePath);
    await _writeCache();
  }

  bool _matchesSourcePaths(Object? cachedPaths) {
    if (cachedPaths is! List || cachedPaths.length != _documentPaths.length) {
      return false;
    }
    for (var index = 0; index < _documentPaths.length; index++) {
      if (cachedPaths[index] != _documentPaths[index]) return false;
    }
    return true;
  }

  Future<bool> _directoriesAreCurrent() async {
    final directoryKeys = _directoryModifiedAt.keys.map(_pathKey).toSet();
    for (final sourcePath in _documentPaths) {
      if (await Directory(sourcePath).exists() !=
          directoryKeys.contains(_pathKey(sourcePath))) {
        return false;
      }
    }

    for (final entry in _directoryModifiedAt.entries) {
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

  Future<void> _refreshDirectorySnapshots(String filePath) async {
    var directory = Directory(File(filePath).parent.path);
    while (_isInsideDocumentDirectory(directory.path)) {
      if (await directory.exists()) {
        try {
          final stat = await directory.stat();
          _directoryModifiedAt[_pathKey(directory.path)] =
              stat.modified.millisecondsSinceEpoch;
        } on FileSystemException catch (error) {
          debugPrint(
              '[CACHE] Could not update document directory snapshot: $error');
        }
      }
      if (_documentPaths.any(
        (path) => _pathKey(path) == _pathKey(directory.path),
      )) {
        break;
      }
      directory = directory.parent;
    }
  }

  bool _isInsideDocumentDirectory(String path) {
    final normalizedPath = _pathKey(path);
    return _documentPaths.any((root) {
      final normalizedRoot = _pathKey(root);
      return normalizedPath == normalizedRoot ||
          normalizedPath.startsWith('$normalizedRoot/');
    });
  }

  Future<void> _writeCache() {
    _hasCachedIndex = true;
    return _indexCache.write('documents', {
      'version': _cacheVersion,
      'sourcePaths': _documentPaths,
      'entries': _entries.values.map((entry) => entry.toCacheJson()).toList(),
      'directories': _directoryModifiedAt.entries
          .map((entry) => {
                'path': entry.key,
                'modified': entry.value,
              })
          .toList(),
    });
  }

  List<DocumentEntry> _sortedEntries() {
    final cached = _sortedEntriesCache;
    if (cached != null) return cached;
    final sorted = _entries.values.toList()
      ..sort((a, b) => b.lastModified.compareTo(a.lastModified));
    final entries = List<DocumentEntry>.unmodifiable(sorted);
    _sortedEntriesCache = entries;
    return entries;
  }
}

class _DocumentScanResult {
  const _DocumentScanResult(this.entries, this.directoryModifiedAt);

  final List<DocumentEntry> entries;
  final Map<String, int> directoryModifiedAt;
}

_DocumentScanResult _scanDocumentPaths(
  List<String> paths,
  List<DocumentEntry> cachedEntries,
) {
  final cachedByPath = {
    for (final entry in cachedEntries) _pathKey(entry.filePath): entry,
  };
  final entries = <String, DocumentEntry>{};
  final directories = <String, int>{};

  for (final path in paths) {
    final directory = Directory(path);
    if (!directory.existsSync()) continue;
    _recordDirectory(directory, directories);
    try {
      for (final entity in directory.listSync(
        recursive: true,
        followLinks: false,
      )) {
        if (entity is Directory) {
          _recordDirectory(entity, directories);
          continue;
        }
        if (entity is! File) continue;

        try {
          final stat = entity.statSync();
          if (stat.type != FileSystemEntityType.file) continue;
          final key = _pathKey(entity.path);
          final cached = cachedByPath[key];
          final entry = cached != null &&
                  cached.fileSize == stat.size &&
                  cached.lastModified.isAtSameMomentAs(stat.modified)
              ? cached
              : DocumentClassifier.inspectFile(entity, stat: stat);
          entries[key] = entry;
        } on FileSystemException catch (error) {
          debugPrint('[DOCUMENTS] Could not inspect ${entity.path}: $error');
        }
      }
    } on FileSystemException catch (error) {
      debugPrint('[DOCUMENTS] Could not scan $path: $error');
    }
  }

  return _DocumentScanResult(entries.values.toList(), directories);
}

void _recordDirectory(Directory directory, Map<String, int> snapshots) {
  try {
    final stat = directory.statSync();
    if (stat.type == FileSystemEntityType.directory) {
      snapshots[_pathKey(directory.path)] =
          stat.modified.millisecondsSinceEpoch;
    }
  } on FileSystemException catch (error) {
    debugPrint(
        '[DOCUMENTS] Could not read directory ${directory.path}: $error');
  }
}

String _pathKey(String path) {
  final normalized = path.replaceAll('\\', '/');
  return Platform.isWindows ? normalized.toLowerCase() : normalized;
}
