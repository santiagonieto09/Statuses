import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:statuses/data/models/sticker_file.dart';
import 'package:statuses/data/repositories/sticker_repository.dart';
import 'package:statuses/data/services/sticker_watcher_service.dart';

enum StickerSortOrder { newestFirst, oldestFirst }

class StickerNotifier extends ChangeNotifier {
  final StickerRepository _repository;
  final StickerWatcherService _watcher;
  final bool _enableWatching;

  StreamSubscription<List<String>>? _watchSubscription;
  final Set<String> _pendingPaths = {};
  List<StickerFile> _stickers = [];
  StickerSortOrder _sortOrder = StickerSortOrder.newestFirst;
  bool _isLoading = false;
  bool _hasLoadedStickers = false;
  bool _isScanning = false;
  bool _isProcessingPathChanges = false;
  bool _isDisposed = false;
  int _scannedFileCount = 0;
  String? _errorMessage;

  StickerNotifier(
    this._repository, {
    StickerWatcherService? watcher,
    bool? enableWatching,
  })  : _watcher = watcher ?? StickerWatcherService(),
        _enableWatching =
            enableWatching ?? Platform.environment['FLUTTER_TEST'] != 'true';

  List<StickerFile> get stickers => List.unmodifiable(_stickers);
  StickerSortOrder get sortOrder => _sortOrder;
  bool get isLoading => _isLoading;
  bool get hasLoadedStickers => _hasLoadedStickers;
  int get scannedFileCount => _scannedFileCount;
  String? get errorMessage => _errorMessage;

  Future<void> loadStickers() async {
    _startWatching();
    await _scan(showLoading: true);
  }

  Future<void> refresh() => _scan(showLoading: false);

  void _startWatching() {
    if (!_enableWatching || _watchSubscription != null || _isDisposed) return;
    _watchSubscription = _watcher.changes.listen(
      _handlePathChanges,
      onError: (Object error, StackTrace stackTrace) {
        _errorMessage = error.toString();
        debugPrint('Sticker watcher failed: $error\n$stackTrace');
        if (!_isDisposed) notifyListeners();
      },
    );
    _watcher.start();
  }

  void _handlePathChanges(List<String> paths) {
    _pendingPaths.addAll(paths);
    if (_hasLoadedStickers && !_isScanning) {
      unawaited(_processPendingPathChanges());
    }
  }

  Future<void> _scan({required bool showLoading}) async {
    if (_isScanning) return;
    _beginScan(showLoading);
    var shouldNotify = showLoading;

    try {
      final nextStickers = await _repository.loadStickers(
        onCached: _applyCachedStickers,
        onProgress: (updates, scannedFiles) => _handleScanProgress(
          updates,
          scannedFiles,
          showLoading && !_hasLoadedStickers,
        ),
      );
      shouldNotify = _applyScanResult(nextStickers) || shouldNotify;
    } catch (error, stackTrace) {
      shouldNotify = _recordScanError(error, stackTrace) || shouldNotify;
    } finally {
      _finishScan(shouldNotify);
    }

    if (_hasLoadedStickers && _pendingPaths.isNotEmpty && !_isDisposed) {
      await _processPendingPathChanges();
    }
  }

  void _beginScan(bool showLoading) {
    _isScanning = true;
    if (!showLoading) return;
    _isLoading = true;
    _scannedFileCount = 0;
    notifyListeners();
  }

  void _handleScanProgress(
    List<StickerFile> updates,
    int scannedFiles,
    bool showLoading,
  ) {
    final progressChanged = _scannedFileCount != scannedFiles;
    _scannedFileCount = scannedFiles;
    final stickersChanged = _mergeUpdates(updates);
    if (!_isDisposed && (stickersChanged || (showLoading && progressChanged))) {
      notifyListeners();
    }
  }

  void _applyCachedStickers(List<StickerFile> cachedStickers) {
    if (_isDisposed || cachedStickers.isEmpty) return;
    _stickers = List.of(cachedStickers);
    _sortStickers();
    _hasLoadedStickers = true;
    _errorMessage = null;
    notifyListeners();
  }

  bool _applyScanResult(List<StickerFile> nextStickers) {
    final stickersChanged = !listEquals(_stickers, nextStickers);
    final shouldNotify =
        stickersChanged || _errorMessage != null || !_hasLoadedStickers;
    if (stickersChanged) {
      _stickers = nextStickers;
      _sortStickers();
    }
    _errorMessage = null;
    _hasLoadedStickers = true;
    return shouldNotify;
  }

  bool _recordScanError(Object error, StackTrace stackTrace) {
    final message = error.toString();
    final shouldNotify = _errorMessage != message;
    _errorMessage = message;
    debugPrint('Failed to scan stickers: $error\n$stackTrace');
    return shouldNotify;
  }

  void _finishScan(bool shouldNotify) {
    _isScanning = false;
    _isLoading = false;
    if (shouldNotify && !_isDisposed) notifyListeners();
  }

  void setSortOrder(StickerSortOrder order) {
    if (_sortOrder == order) return;
    _sortOrder = order;
    _sortStickers();
    notifyListeners();
  }

  void _sortStickers() {
    _stickers.sort((a, b) {
      final comparison = a.lastModified.compareTo(b.lastModified);
      return _sortOrder == StickerSortOrder.newestFirst
          ? -comparison
          : comparison;
    });
  }

  bool _mergeUpdates(List<StickerFile> updates) {
    if (updates.isEmpty) return false;

    final stickersByHash = {
      for (final sticker in _stickers) sticker.contentHash: sticker,
    };
    var changed = false;
    for (final sticker in updates) {
      final existing = stickersByHash[sticker.contentHash];
      if (existing == null ||
          sticker.lastModified.isAfter(existing.lastModified)) {
        stickersByHash[sticker.contentHash] = sticker;
        changed = true;
      }
    }

    if (changed) {
      _stickers = stickersByHash.values.toList();
      _sortStickers();
    }
    return changed;
  }

  Future<void> _processPendingPathChanges() async {
    if (_isDisposed ||
        _isScanning ||
        _isProcessingPathChanges ||
        _pendingPaths.isEmpty) {
      return;
    }

    _isProcessingPathChanges = true;
    try {
      while (_pendingPaths.isNotEmpty && !_isDisposed) {
        final paths = _pendingPaths.toList();
        _pendingPaths.clear();
        final nextStickers = await _repository.updateFiles(paths);
        if (!listEquals(_stickers, nextStickers)) {
          _stickers = nextStickers;
          _sortStickers();
          _errorMessage = null;
          if (!_isDisposed) notifyListeners();
        }
      }
    } catch (error, stackTrace) {
      _errorMessage = error.toString();
      debugPrint('Failed to update changed stickers: $error\n$stackTrace');
      if (!_isDisposed) notifyListeners();
    } finally {
      _isProcessingPathChanges = false;
      if (_pendingPaths.isNotEmpty && !_isDisposed && !_isScanning) {
        unawaited(_processPendingPathChanges());
      }
    }
  }

  @override
  void dispose() {
    _isDisposed = true;
    _pendingPaths.clear();
    _watchSubscription?.cancel();
    unawaited(_watcher.dispose());
    super.dispose();
  }
}
