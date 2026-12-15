import 'dart:async';

import 'package:flutter/foundation.dart';
import 'package:statuses/constants/app_constants.dart';
import 'package:statuses/data/models/document_entry.dart';
import 'package:statuses/data/repositories/document_repository.dart';

class DocumentNotifier extends ChangeNotifier {
  DocumentNotifier(
    this._repository, {
    bool enableWatching = true,
  }) : _enableWatching = enableWatching;

  final DocumentRepository _repository;
  final bool _enableWatching;
  List<DocumentEntry> _documents = const [];
  List<DocumentEntry> _filteredDocuments = const [];
  final Map<DocumentCategory, List<DocumentEntry>> _filteredCache = {};
  DocumentCategory? _filter;
  bool _isLoading = false;
  bool _hasLoadedDocuments = false;
  bool _isDisposed = false;
  String? _errorMessage;
  Timer? _watchTimer;
  Future<void>? _activeLoad;
  List<DocumentEntry>? _lastRepositorySnapshot;

  List<DocumentEntry> get documents => _documents;
  List<DocumentEntry> get filteredDocuments => _filteredDocuments;
  DocumentCategory? get filter => _filter;
  bool get isLoading => _isLoading;
  bool get hasLoadedDocuments => _hasLoadedDocuments;
  String? get errorMessage => _errorMessage;

  Future<void> loadDocuments({bool forceRefresh = false}) {
    final activeLoad = _activeLoad;
    if (activeLoad != null) return activeLoad;
    final load = _loadDocuments(forceRefresh: forceRefresh);
    _activeLoad = load;
    return load.whenComplete(() => _activeLoad = null);
  }

  Future<void> _loadDocuments({required bool forceRefresh}) async {
    _isLoading = true;
    _errorMessage = null;
    _notifyIfMounted();
    try {
      final entries = await _repository.loadDocuments(
        forceRefresh: forceRefresh,
        onCached: _showCachedDocuments,
      );
      if (_isDisposed) return;
      _lastRepositorySnapshot = entries;
      _applyDocuments(entries);
      _hasLoadedDocuments = true;
      _isLoading = false;
      _notifyIfMounted();
      _startWatcher();
    } catch (error, stackTrace) {
      debugPrint('[DOCUMENTS] Scan failed: $error\n$stackTrace');
      if (_isDisposed) return;
      _isLoading = false;
      _errorMessage = error.toString();
      _notifyIfMounted();
    }
  }

  Future<void> refresh() => loadDocuments(forceRefresh: true);

  Future<void> deleteDocument(DocumentEntry entry) async {
    await _repository.deleteDocument(entry);
    if (_isDisposed) return;
    _applyDocuments(
      _documents.where((document) => document.filePath != entry.filePath),
    );
    _notifyIfMounted();
  }

  void setFilter(DocumentCategory? category) {
    if (_filter == category) return;
    _filter = category;
    _filteredDocuments = category == null ? _documents : _filteredFor(category);
    _notifyIfMounted();
  }

  void _showCachedDocuments(List<DocumentEntry> documents) {
    if (_isDisposed || documents.isEmpty) return;
    _lastRepositorySnapshot = documents;
    _applyDocuments(documents);
    _hasLoadedDocuments = true;
    _isLoading = true;
    _errorMessage = null;
    _notifyIfMounted();
  }

  void _applyDocuments(Iterable<DocumentEntry> entries) {
    _documents = List<DocumentEntry>.unmodifiable(entries);
    _filteredCache.clear();
    final filter = _filter;
    _filteredDocuments = filter == null ? _documents : _filteredFor(filter);
  }

  List<DocumentEntry> _filteredFor(DocumentCategory category) {
    return _filteredCache.putIfAbsent(
      category,
      () => List<DocumentEntry>.unmodifiable(
        _documents.where((entry) => entry.category == category),
      ),
    );
  }

  void _startWatcher() {
    if (!_enableWatching || _isDisposed) return;
    _watchTimer?.cancel();
    _watchTimer = Timer.periodic(AppConstants.pollInterval, (_) {
      if (!_isLoading) unawaited(_refreshIfChanged());
    });
  }

  Future<void> _refreshIfChanged() async {
    try {
      final updated = await _repository.loadDocuments();
      if (_isDisposed) return;
      if (identical(updated, _lastRepositorySnapshot)) return;
      if (_sameSnapshot(_documents, updated)) {
        _lastRepositorySnapshot = updated;
        return;
      }
      _lastRepositorySnapshot = updated;
      _applyDocuments(updated);
      _notifyIfMounted();
    } catch (error, stackTrace) {
      debugPrint('[DOCUMENTS] Background refresh failed: $error\n$stackTrace');
      if (_isDisposed) return;
      _errorMessage = error.toString();
      _notifyIfMounted();
    }
  }

  bool _sameSnapshot(List<DocumentEntry> first, List<DocumentEntry> second) {
    if (first.length != second.length) return false;
    for (var index = 0; index < first.length; index++) {
      final a = first[index];
      final b = second[index];
      if (a.filePath != b.filePath ||
          a.fileSize != b.fileSize ||
          !a.lastModified.isAtSameMomentAs(b.lastModified)) {
        return false;
      }
    }
    return true;
  }

  void _notifyIfMounted() {
    if (!_isDisposed) notifyListeners();
  }

  @override
  void dispose() {
    _isDisposed = true;
    _watchTimer?.cancel();
    super.dispose();
  }
}
