import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:statuses/constants/app_constants.dart';

class StickerWatcherService {
  final List<String> _stickerPaths;
  final Duration _debounceDuration;
  final List<StreamSubscription<FileSystemEvent>> _subscriptions = [];
  final Set<String> _watchedDirectories = {};
  final Set<String> _pendingPaths = {};
  final StreamController<List<String>> _controller =
      StreamController<List<String>>.broadcast();

  Timer? _debounceTimer;
  bool _isStarted = false;
  bool _isDisposed = false;

  StickerWatcherService({
    List<String>? stickerPaths,
    Duration debounceDuration = const Duration(milliseconds: 400),
  })  : _stickerPaths = stickerPaths ?? AppConstants.whatsappStickerPaths,
        _debounceDuration = debounceDuration;

  Stream<List<String>> get changes => _controller.stream;

  void start() {
    if (_isStarted || _isDisposed) return;
    _isStarted = true;

    for (final stickerPath in _stickerPaths) {
      final stickerDirectory = Directory(stickerPath);
      if (stickerDirectory.existsSync()) {
        _watchDirectory(stickerDirectory.path, recursive: true);
        continue;
      }

      final parentDirectory = Directory(stickerDirectory.parent.path);
      if (parentDirectory.existsSync()) {
        _watchDirectory(parentDirectory.path, recursive: false);
      }
    }
  }

  void _watchDirectory(String path, {required bool recursive}) {
    final normalizedPath = _normalizePath(path);
    if (!_watchedDirectories.add(normalizedPath)) return;

    try {
      _subscriptions.add(
        Directory(path)
            .watch(
          events: FileSystemEvent.create |
              FileSystemEvent.modify |
              FileSystemEvent.delete |
              FileSystemEvent.move,
          recursive: recursive,
        )
            .listen(
          _handleEvent,
          onError: (Object error, StackTrace stackTrace) {
            debugPrint('StickerWatcher: error in $path: $error');
            if (!_controller.isClosed) {
              _controller.addError(error, stackTrace);
            }
          },
        ),
      );
    } on FileSystemException catch (error, stackTrace) {
      _watchedDirectories.remove(normalizedPath);
      debugPrint('StickerWatcher: could not watch $path: $error');
      if (!_controller.isClosed) _controller.addError(error, stackTrace);
    }
  }

  void _handleEvent(FileSystemEvent event) {
    final path = event.path;
    final normalizedPath = _normalizePath(path);
    if (_stickerPaths.any(
          (stickerPath) => _normalizePath(stickerPath) == normalizedPath,
        ) &&
        Directory(path).existsSync()) {
      _watchDirectory(path, recursive: true);
    }

    if (!path.toLowerCase().endsWith('.webp') || !_isInStickerDirectory(path)) {
      return;
    }

    _pendingPaths.add(path);
    _debounceTimer?.cancel();
    _debounceTimer = Timer(_debounceDuration, _flushChanges);
  }

  bool _isInStickerDirectory(String path) {
    final normalizedPath = _normalizePath(path);
    return _stickerPaths.any((stickerPath) {
      final normalizedRoot = _normalizePath(stickerPath);
      return normalizedPath.startsWith('$normalizedRoot/');
    });
  }

  String _normalizePath(String path) {
    final normalizedPath = path.replaceAll('\\', '/');
    return Platform.isWindows ? normalizedPath.toLowerCase() : normalizedPath;
  }

  void _flushChanges() {
    if (_pendingPaths.isEmpty || _isDisposed) return;
    final paths = _pendingPaths.toList();
    _pendingPaths.clear();
    _controller.add(paths);
  }

  Future<void> dispose() async {
    _isDisposed = true;
    _debounceTimer?.cancel();
    _debounceTimer = null;
    _pendingPaths.clear();
    for (final subscription in _subscriptions) {
      await subscription.cancel();
    }
    _subscriptions.clear();
    _watchedDirectories.clear();
    await _controller.close();
  }
}
