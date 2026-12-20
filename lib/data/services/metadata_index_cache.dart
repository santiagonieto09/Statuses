import 'dart:convert';
import 'dart:io';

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
    } on PathNotFoundException {
      return null;
    } on FormatException {
      return null;
    } on FileSystemException {
      return null;
    } on MissingPlatformDirectoryException {
      return null;
    } on MissingPluginException {
      return null;
    } on PlatformException {
      return null;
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
    } on FileSystemException {
      return;
    } on MissingPlatformDirectoryException {
      return;
    } on MissingPluginException {
      return;
    } on PlatformException {
      return;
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
