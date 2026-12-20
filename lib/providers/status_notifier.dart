import 'dart:async';
import 'package:flutter/widgets.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/utils/file_utils.dart';
import 'package:statuses/data/repositories/status_repository.dart';
import 'package:statuses/data/services/file_watcher_service.dart';
import 'package:statuses/data/services/video_thumbnail_service.dart';

enum ViewMode { grid, list }

enum FilterMode { all, photo, video }

class StatusNotifier extends ChangeNotifier {
  final StatusRepository _repository;
  late final FileWatcherService _watcher;
  StreamSubscription? _subscription;

  List<StatusFile> _statuses = [];
  ViewMode _viewMode = ViewMode.grid;
  FilterMode _filterMode = FilterMode.all;
  bool _isLoading = false;
  bool _hasLoadedStatuses = false;
  bool _isDisposed = false;
  String? _errorMessage;
  bool _needsSafFallback = false;

  List<StatusFile> get statuses => _statuses;
  int get statusCount => _statuses.length;
  ViewMode get viewMode => _viewMode;
  FilterMode get filterMode => _filterMode;

  List<StatusFile> get filteredStatuses {
    switch (_filterMode) {
      case FilterMode.all:
        return _statuses;
      case FilterMode.photo:
        return _statuses.where((s) => s.mediaType == MediaType.image).toList();
      case FilterMode.video:
        return _statuses.where((s) => s.mediaType == MediaType.video).toList();
    }
  }

  bool get isLoading => _isLoading;
  bool get hasLoadedStatuses => _hasLoadedStatuses;
  String? get errorMessage => _errorMessage;

  bool get needsSafFallback => _needsSafFallback;

  StatusNotifier(this._repository) {
    _watcher = FileWatcherService();
  }

  Future<void> loadStatuses() async {
    _isLoading = true;
    _errorMessage = null;
    notifyListeners();

    try {
      final allStatuses = await _repository.loadStatuses(
        onCached: _showCachedStatuses,
      );

      _needsSafFallback =
          allStatuses.isEmpty && await _repository.needsSafFallback();

      _isLoading = false;
      _statuses =
          allStatuses.length > 20 ? allStatuses.take(20).toList() : allStatuses;
      _hasLoadedStatuses = allStatuses.length <= 20;

      notifyListeners();

      WidgetsBinding.instance.addPostFrameCallback((_) {
        _startFileWatcher(allStatuses);

        if (allStatuses.length > 20) {
          _statuses = allStatuses;
          _hasLoadedStatuses = true;
          notifyListeners();
          WidgetsBinding.instance.addPostFrameCallback((_) {
            _precacheThumbnails();
          });
        } else {
          _precacheThumbnails();
        }
      });
    } catch (e) {
      _errorMessage = 'Failed to load statuses: $e';
      _isLoading = false;
      notifyListeners();
    }
  }

  void _startFileWatcher(List<StatusFile> initialStatuses) {
    _subscription?.cancel();
    _watcher.stop();
    _watcher.setInitialSnapshot(initialStatuses);
    _watcher.start();
    _subscription = _watcher.changes.listen((_) async {
      try {
        _statuses = await _repository.loadStatuses(forceRefresh: true);
        notifyListeners();
      } catch (e) {
        _errorMessage = 'Watcher error: $e';
        notifyListeners();
      }
    });
  }

  Future<bool> grantSafPermission() async {
    final uri = await _repository.requestSafPermission();
    if (uri != null) {
      _needsSafFallback = false;
      notifyListeners();
      await loadStatuses();
      return true;
    }
    return false;
  }

  void setViewMode(ViewMode mode) {
    _viewMode = mode;
    notifyListeners();
  }

  void toggleViewMode() {
    _viewMode = _viewMode == ViewMode.grid ? ViewMode.list : ViewMode.grid;
    notifyListeners();
  }

  void setFilterMode(FilterMode mode) {
    _filterMode = mode;
    notifyListeners();
  }

  Future<void> refresh() async {
    try {
      _statuses = await _repository.loadStatuses(forceRefresh: true);
      _hasLoadedStatuses = true;
      _needsSafFallback =
          _statuses.isEmpty && await _repository.needsSafFallback();
      notifyListeners();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        _precacheThumbnails();
      });
    } catch (e) {
      _errorMessage = 'Refresh failed: $e';
      notifyListeners();
    }
  }

  void _showCachedStatuses(List<StatusFile> cachedStatuses) {
    if (_isDisposed || cachedStatuses.isEmpty) return;
    _statuses = cachedStatuses.length > 20
        ? cachedStatuses.take(20).toList()
        : cachedStatuses;
    _hasLoadedStatuses = cachedStatuses.length <= 20;
    _isLoading = false;
    _errorMessage = null;
    _needsSafFallback = false;
    notifyListeners();
  }

  void _precacheThumbnails() {
    final allVideos = _statuses
        .where((s) => s.mediaType == MediaType.video)
        .map((s) => s.filePath)
        .toList();
    if (allVideos.isEmpty) return;
    VideoThumbnailService.instance.precache(allVideos, concurrency: 3);
  }

  @override
  void dispose() {
    _isDisposed = true;
    _subscription?.cancel();
    _watcher.dispose();
    super.dispose();
  }
}
