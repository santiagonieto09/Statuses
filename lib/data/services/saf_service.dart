import 'dart:io';
import 'package:flutter/services.dart';
import 'package:path/path.dart' as p;
import 'package:path_provider/path_provider.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/utils/file_utils.dart';

class SafService {
  static const _channel = MethodChannel('com.statuses.statuses/saf');
  static const String _safCacheDir = 'saf_statuses_cache';
  static const int _cacheStaleThresholdMs = 1000;

  Future<Uri?> getGrantedUri() async {
    try {
      final List<dynamic>? perms =
          await _channel.invokeMethod('getPersistedPermissions');
      if (perms == null || perms.isEmpty) return null;

      for (final perm in perms) {
        final uriStr = (perm['uri'] as String? ?? '').toLowerCase();
        final isRead = perm['isRead'] as bool? ?? false;
        if (isRead &&
            (uriStr.contains('com.whatsapp') ||
                uriStr.contains('.statuses'))) {
          return Uri.parse(perm['uri'] as String);
        }
      }
    } on PlatformException {
      // Puede fallar en plataformas no-Android; se ignora silenciosamente
    }
    return null;
  }

  Future<Uri?> requestPermission() async {
    try {
      final String? uriString =
          await _channel.invokeMethod('openDocumentTree');
      if (uriString == null) return null;
      return Uri.parse(uriString);
    } on PlatformException {
      return null;
    }
  }

  Future<List<StatusFile>> loadStatuses(Uri treeUri) async {
    final List<dynamic>? rawFiles = await _channel.invokeMethod(
      'listFiles',
      {'uri': treeUri.toString()},
    );
    if (rawFiles == null || rawFiles.isEmpty) return [];

    final cacheDir = await _ensureCacheDir();
    final result = <StatusFile>[];
    for (final raw in rawFiles) {
      final status = await _loadStatusFile(raw, cacheDir);
      if (status != null) result.add(status);
    }

    result.sort((a, b) => b.lastModified.compareTo(a.lastModified));
    return result;
  }

  Future<StatusFile?> _loadStatusFile(
    dynamic raw,
    Directory cacheDir,
  ) async {
    final name = raw['name'] as String? ?? '';
    if (name.isEmpty) return null;

    final extension = _extensionOf(name);
    final mediaType = FileUtils.detectMediaType(extension);
    if (mediaType == MediaType.unknown) return null;

    final fileUri = raw['uri'] as String;
    final fileSize = (raw['size'] as num?)?.toInt() ?? 0;
    final lastModifiedMs = (raw['lastModified'] as num?)?.toInt() ?? 0;
    final cachedFile = File('${cacheDir.path}/${p.basename(name)}');

    if (await _needsCopy(cachedFile, lastModifiedMs)) {
      final copied = await _copyToCache(fileUri, cachedFile);
      if (!copied) return null;
    }
    if (!await cachedFile.exists()) return null;

    return StatusFile(
      filePath: cachedFile.path,
      fileName: name,
      extension: extension,
      fileSize: fileSize > 0 ? fileSize : await cachedFile.length(),
      lastModified: lastModifiedMs > 0
          ? DateTime.fromMillisecondsSinceEpoch(lastModifiedMs)
          : await cachedFile.lastModified(),
      mediaType: mediaType,
    );
  }

  String _extensionOf(String name) =>
      name.contains('.') ? '.${name.split('.').last.toLowerCase()}' : '';

  Future<bool> _needsCopy(File cachedFile, int lastModifiedMs) async {
    if (!await cachedFile.exists()) return true;
    final existingLastModified =
        (await cachedFile.lastModified()).millisecondsSinceEpoch;
    return (lastModifiedMs - existingLastModified).abs() >
        _cacheStaleThresholdMs;
  }

  Future<bool> _copyToCache(String fileUri, File cachedFile) async {
    try {
      await _channel.invokeMethod('copyFileToCache', {
        'uri': fileUri,
        'destPath': cachedFile.path,
      });
      return true;
    } on PlatformException {
      return false;
    }
  }

  Future<void> releasePermission(Uri uri) async {
    try {
      await _channel.invokeMethod('releasePermission', {'uri': uri.toString()});
    } on PlatformException {
      // Se ignora si ya no existe el permiso
    }
  }

  Future<void> clearCache() async {
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/$_safCacheDir');
    if (await dir.exists()) await dir.delete(recursive: true);
  }

  Future<Directory> _ensureCacheDir() async {
    final base = await getTemporaryDirectory();
    final dir = Directory('${base.path}/$_safCacheDir');
    if (!await dir.exists()) await dir.create(recursive: true);
    return dir;
  }
}
