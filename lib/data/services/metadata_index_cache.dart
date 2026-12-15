import 'dart:convert';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:flutter/services.dart';
import 'package:path_provider/path_provider.dart';

class MetadataIndexCache {
  MetadataIndexCache({
    Future<Directory> Function()? directoryProvider,
  }) : _directoryProvider = directoryProvider ?? getApplicationSupportDirectory;

  static const _directoryName = 'metadata_indexes';
  static final _validName = RegExp(r'^[a-z0-9_-]+$');
  final Future<Directory> Function() _directoryProvider;

  Future<Map<String, dynamic>?> read(String name) async {
    try {
      final file = await _cacheFile(name);
      final decoded = jsonDecode(await file.readAsString());
      if (decoded is Map<String, dynamic>) return decoded;
      debugPrint('[CACHE] Ignoring invalid metadata index: ${file.path}');
    } on PathNotFoundException {
      return null;
    } on FormatException catch (error) {
      debugPrint('[CACHE] Invalid metadata index "$name": $error');
    } on FileSystemException catch (error) {
      debugPrint('[CACHE] Could not read metadata index "$name": $error');
    } on MissingPlatformDirectoryException catch (error) {
      debugPrint('[CACHE] Support directory unavailable: $error');
    } on MissingPluginException catch (error) {
      debugPrint('[CACHE] Support directory plugin unavailable: $error');
    } on PlatformException catch (error) {
      debugPrint('[CACHE] Could not resolve support directory: $error');
    }
    return null;
  }

  Future<void> write(String name, Map<String, Object?> data) async {
    try {
      final file = await _cacheFile(name);
      await file.parent.create(recursive: true);
      final temporary = File(
        '${file.path}.${DateTime.now().microsecondsSinceEpoch}.tmp',
      );
      await temporary.writeAsString(jsonEncode(data), flush: true);
      await temporary.rename(file.path);
    } on FileSystemException catch (error) {
      debugPrint('[CACHE] Could not write metadata index "$name": $error');
    } on MissingPlatformDirectoryException catch (error) {
      debugPrint('[CACHE] Support directory unavailable: $error');
    } on MissingPluginException catch (error) {
      debugPrint('[CACHE] Support directory plugin unavailable: $error');
    } on PlatformException catch (error) {
      debugPrint('[CACHE] Could not resolve support directory: $error');
    }
  }

  Future<File> _cacheFile(String name) async {
    if (!_validName.hasMatch(name)) {
      throw ArgumentError.value(name, 'name', 'Invalid cache index name.');
    }
    final supportDirectory = await _directoryProvider();
    return File('${supportDirectory.path}/$_directoryName/$name.json');
  }
}
