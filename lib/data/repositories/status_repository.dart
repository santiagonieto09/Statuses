import 'dart:io';
import 'dart:isolate';
import 'package:flutter/foundation.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/data/services/metadata_index_cache.dart';
import 'package:statuses/data/services/saf_service.dart';
import 'package:statuses/utils/file_utils.dart';

typedef CachedStatusCallback = void Function(List<StatusFile> statuses);

class StatusRepository {
  final SafService _safService;
  final List<String> _statusPaths;
  final MetadataIndexCache _indexCache;

  StatusRepository({
    SafService? safService,
    List<String>? statusPaths,
    MetadataIndexCache? indexCache,
  })  : _safService = safService ?? SafService(),
        _statusPaths = statusPaths ?? AppConstants.whatsappStatusPaths,
        _indexCache = indexCache ?? MetadataIndexCache();

  static const _cacheVersion = 1;
  List<StatusFile>? _metadataCache;
  DateTime? _cacheTime;
  bool _cachedDirectorySnapshotUnchanged = false;
  static const _cacheTtl = Duration(seconds: 2);

  Future<List<String>> _discoverDirectories() async {
    final sw = Stopwatch()..start();
    final results = await Future.wait(
      _statusPaths.map((path) async {
        final exists = await Directory(path).exists();
        return (path: path, exists: exists);
      }),
    );
    final dirs = results.where((r) => r.exists).map((r) => r.path).toList();
    debugPrint(
        '[PERF] StatusRepository._discoverDirectories: ${sw.elapsedMilliseconds}ms, '
        '${dirs.length} dirs encontrados de ${_statusPaths.length}');
    return dirs;
  }

  Future<List<StatusFile>?> loadCachedStatuses() async {
    final dirs = await _discoverDirectories();
    final safUri = dirs.isEmpty ? await _safService.getGrantedUri() : null;
    if (dirs.isEmpty && safUri == null) return null;

    final cache = await _indexCache.read('statuses');
    if (cache == null ||
        cache['version'] != _cacheVersion ||
        !_matchesCachedSource(cache, dirs, safUri)) {
      _cachedDirectorySnapshotUnchanged = false;
      return null;
    }

    final currentDirectorySnapshot =
        dirs.isEmpty ? null : await _readDirectorySnapshot(dirs);
    _cachedDirectorySnapshotUnchanged = safUri == null &&
        _matchesDirectorySnapshot(
          cache['directories'],
          currentDirectorySnapshot,
        );

    final entries = cache['entries'];
    if (entries is! List) {
      debugPrint('[CACHE] Invalid statuses index: entries are missing.');
      return null;
    }

    try {
      final statuses = <StatusFile>[];
      for (final entry in entries) {
        if (entry is! Map<String, dynamic>) {
          throw const FormatException('Invalid status metadata cache entry.');
        }
        statuses.add(StatusFile.fromCacheJson(entry));
      }
      statuses.sort((a, b) => b.lastModified.compareTo(a.lastModified));
      _metadataCache = statuses;
      _cacheTime = null;
      return statuses;
    } on FormatException catch (error) {
      debugPrint('[CACHE] Invalid statuses index entries: $error');
      return null;
    }
  }

  Future<List<StatusFile>> loadStatuses({
    bool forceRefresh = false,
    CachedStatusCallback? onCached,
  }) async {
    final sw = Stopwatch()..start();

    if (!forceRefresh && _metadataCache != null && _cacheTime != null) {
      if (DateTime.now().difference(_cacheTime!) < _cacheTtl) {
        return _metadataCache!;
      }
    }

    final cachedStatuses = await loadCachedStatuses();
    if (cachedStatuses != null) onCached?.call(cachedStatuses);
    if (cachedStatuses != null &&
        !forceRefresh &&
        _cachedDirectorySnapshotUnchanged) {
      _metadataCache = cachedStatuses;
      _cacheTime = DateTime.now();
      return cachedStatuses;
    }

    final dirs = await _discoverDirectories();

    if (dirs.isNotEmpty) {
      final directorySnapshot = await _readDirectorySnapshot(dirs);
      final result = await Isolate.run(() => _loadFromDirectoriesSync(dirs));
      debugPrint(
          '[PERF] StatusRepository.loadStatuses: ${sw.elapsedMilliseconds}ms (direct, ${result.length} files)');
      _metadataCache = result;
      _cacheTime = DateTime.now();
      await _writeCache(
        result,
        sourcePaths: dirs,
        directorySnapshot: directorySnapshot,
      );
      return result;
    }

    final safUri = await _safService.getGrantedUri();
    if (safUri != null) {
      final result = await _safService.loadStatuses(safUri);
      debugPrint(
          '[PERF] StatusRepository.loadStatuses: ${sw.elapsedMilliseconds}ms (SAF, ${result.length} files)');
      _metadataCache = result;
      _cacheTime = DateTime.now();
      await _writeCache(result, sourcePaths: const [], safUri: safUri);
      return result;
    }

    debugPrint(
        '[PERF] StatusRepository.loadStatuses: ${sw.elapsedMilliseconds}ms (no directories found)');
    return [];
  }

  bool _matchesCachedSource(
    Map<String, dynamic> cache,
    List<String> sourcePaths,
    Uri? safUri,
  ) {
    final cachedPaths = cache['sourcePaths'];
    if (cachedPaths is! List || cachedPaths.length != sourcePaths.length) {
      return false;
    }
    for (var index = 0; index < sourcePaths.length; index++) {
      if (cachedPaths[index] != sourcePaths[index]) return false;
    }
    return cache['safUri'] == safUri?.toString();
  }

  Future<Map<String, int>?> _readDirectorySnapshot(
    List<String> paths,
  ) async {
    final snapshot = <String, int>{};
    for (final path in paths) {
      try {
        final stat = await Directory(path).stat();
        if (stat.type != FileSystemEntityType.directory) return null;
        snapshot[path] = stat.modified.millisecondsSinceEpoch;
      } on FileSystemException catch (error) {
        debugPrint(
            '[CACHE] Could not inspect status directory "$path": $error');
        return null;
      }
    }
    return snapshot;
  }

  bool _matchesDirectorySnapshot(
    Object? cachedSnapshot,
    Map<String, int>? currentSnapshot,
  ) {
    if (cachedSnapshot is! List ||
        currentSnapshot == null ||
        cachedSnapshot.length != currentSnapshot.length) {
      return false;
    }
    for (final entry in cachedSnapshot) {
      if (entry is! Map<String, dynamic>) return false;
      final path = entry['path'];
      final modified = entry['modified'];
      if (path is! String ||
          modified is! int ||
          currentSnapshot[path] != modified) {
        return false;
      }
    }
    return true;
  }

  Future<void> _writeCache(
    List<StatusFile> statuses, {
    required List<String> sourcePaths,
    Uri? safUri,
    Map<String, int>? directorySnapshot,
  }) {
    return _indexCache.write('statuses', {
      'version': _cacheVersion,
      'sourcePaths': sourcePaths,
      'safUri': safUri?.toString(),
      'directories': directorySnapshot?.entries
          .map((entry) => {
                'path': entry.key,
                'modified': entry.value,
              })
          .toList(),
      'entries': statuses.map((status) => status.toCacheJson()).toList(),
    });
  }

  Future<bool> hasStatusDirectory() async {
    final dirs = await _discoverDirectories();
    if (dirs.isNotEmpty) return true;
    final safUri = await _safService.getGrantedUri();
    return safUri != null;
  }

  Future<bool> needsSafFallback() async {
    final dirs = await _discoverDirectories();
    if (dirs.isNotEmpty) return false;
    final safUri = await _safService.getGrantedUri();
    return safUri == null;
  }

  Future<Uri?> requestSafPermission() => _safService.requestPermission();

  Future<void> copyToDirectory(StatusFile status, String destDir) async {
    final destFile = File('$destDir/${status.fileName}');
    final sourceFile = File(status.filePath);
    await sourceFile.copy(destFile.path);
  }
}

List<StatusFile> _loadFromDirectoriesSync(List<String> dirs) {
  final totalSw = Stopwatch()..start();
  final seenNames = <String>{};
  final statusFiles = <StatusFile>[];
  int statCount = 0;
  for (final dirPath in dirs) {
    statCount += _loadStatusDirectory(dirPath, seenNames, statusFiles);
  }

  statusFiles.sort((a, b) => b.lastModified.compareTo(a.lastModified));
  final total = totalSw.elapsedMilliseconds;
  debugPrint('[PERF] StatusRepository._loadFromDirectories: '
      'total=$total ms, '
      'statSync=$statCount archivos, '
      'media=${statusFiles.isNotEmpty ? (total / statusFiles.length).toStringAsFixed(1) : "0"}ms/archivo');
  return statusFiles;
}

int _loadStatusDirectory(
  String dirPath,
  Set<String> seenNames,
  List<StatusFile> statusFiles,
) {
  final dirSw = Stopwatch()..start();
  var filesInDir = 0;

  try {
    final entities = Directory(dirPath).listSync(followLinks: false);
    final listTime = dirSw.elapsedMilliseconds;
    for (final entity in entities) {
      if (entity is! File) continue;
      final status = _statusFromFile(entity, seenNames);
      if (status == null) continue;
      statusFiles.add(status);
      filesInDir++;
    }

    debugPrint('[PERF] StatusRepository._loadFromDirectories: dir=$dirPath '
        'listSync=${listTime}ms, files=$filesInDir');
  } catch (error) {
    debugPrint(
      '[PERF] StatusRepository._loadFromDirectories: error en $dirPath: $error',
    );
  }
  return filesInDir;
}

StatusFile? _statusFromFile(File file, Set<String> seenNames) {
  final name = file.uri.pathSegments.last;
  if (!seenNames.add(name.toLowerCase())) return null;

  final extension =
      name.contains('.') ? '.${name.split('.').last.toLowerCase()}' : '';
  final mediaType = FileUtils.detectMediaType(extension);
  if (mediaType != MediaType.image && mediaType != MediaType.video) {
    return null;
  }

  final stat = file.statSync();
  return StatusFile(
    filePath: file.path,
    fileName: name,
    extension: extension,
    fileSize: stat.size,
    lastModified: stat.modified,
    mediaType: mediaType,
  );
}
