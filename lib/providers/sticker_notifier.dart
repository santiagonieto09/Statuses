import 'dart:async';
import 'dart:io';

import 'package:flutter/foundation.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/data/models/sticker_file.dart';
import 'package:statuses/data/repositories/sticker_repository.dart';

enum StickerSortOrder { newestFirst, oldestFirst }

class StickerNotifier extends ChangeNotifier {
  final StickerRepository _repository;
  final Duration _pollInterval;
  final bool _enablePolling;

  Timer? _pollTimer;
  List<StickerFile> _stickers = [];
  StickerSortOrder _sortOrder = StickerSortOrder.newestFirst;
  bool _isLoading = false;
  bool _hasLoadedStickers = false;
  bool _isScanning = false;
  bool _isDisposed = false;
  int _scannedFileCount = 0;
  String? _errorMessage;

  StickerNotifier(
    this._repository, {
    Duration pollInterval = AppConstants.pollInterval,
    bool? enablePolling,
  })  : _pollInterval = pollInterval,
        _enablePolling =
            enablePolling ?? Platform.environment['FLUTTER_TEST'] != 'true';

  List<StickerFile> get stickers => List.unmodifiable(_stickers);
  StickerSortOrder get sortOrder => _sortOrder;
  bool get isLoading => _isLoading;
  bool get hasLoadedStickers => _hasLoadedStickers;
  int get scannedFileCount => _scannedFileCount;
  String? get errorMessage => _errorMessage;

  Future<void> loadStickers() async {
    await _scan(showLoading: true);
    if (_isDisposed || !_enablePolling) return;
    _pollTimer ??= Timer.periodic(_pollInterval, (_) {
      unawaited(refresh());
    });
  }

  Future<void> refresh() => _scan(showLoading: false);

  Future<void> _scan({required bool showLoading}) async {
    if (_isScanning) return;
    _isScanning = true;
    var shouldNotify = showLoading;
    if (showLoading) {
      _isLoading = true;
      _scannedFileCount = 0;
      notifyListeners();
    }

    try {
      final nextStickers = await _repository.loadStickers(
        onProgress: (updates, scannedFiles) {
          final progressChanged = _scannedFileCount != scannedFiles;
          _scannedFileCount = scannedFiles;
          final stickersChanged = _mergeUpdates(updates);
          if (!_isDisposed &&
              (stickersChanged || (showLoading && progressChanged))) {
            notifyListeners();
          }
        },
      );
      if (!listEquals(_stickers, nextStickers)) {
        _stickers = nextStickers;
        _sortStickers();
        shouldNotify = true;
      }
      if (_errorMessage != null) shouldNotify = true;
      _errorMessage = null;
      if (!_hasLoadedStickers) shouldNotify = true;
      _hasLoadedStickers = true;
    } catch (error, stackTrace) {
      final message = error.toString();
      if (_errorMessage != message) shouldNotify = true;
      _errorMessage = message;
      debugPrint('Failed to scan stickers: $error\n$stackTrace');
    } finally {
      _isScanning = false;
      _isLoading = false;
      if (shouldNotify && !_isDisposed) notifyListeners();
    }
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

  @override
  void dispose() {
    _isDisposed = true;
    _pollTimer?.cancel();
    super.dispose();
  }
}
