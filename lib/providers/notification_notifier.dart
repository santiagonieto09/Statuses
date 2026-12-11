import 'dart:async';
import 'package:flutter/foundation.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/data/services/notification_service.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/status_notifier.dart';

class NotificationNotifier extends ChangeNotifier {
  static const String _prefsKey = 'notification_service_enabled';
  static const Duration _notificationInterval = Duration(minutes: 1);

  final StatusNotifier _statusNotifier;
  final NotificationService _service;
  final Set<StatusFile> _pendingStatuses = {};

  bool _isEnabled = false;
  Set<StatusFile> _knownStatuses = {};
  bool _hasKnownStatuses = false;
  Timer? _notificationTimer;
  String? _errorMessage;

  bool get isEnabled => _isEnabled;
  String? get errorMessage => _errorMessage;

  NotificationNotifier(
    this._statusNotifier, {
    NotificationService? service,
  }) : _service = service ?? NotificationService() {
    _statusNotifier.addListener(_onStatusesChanged);
    _loadPreference();
  }

  Future<void> _loadPreference() async {
    final prefs = await SharedPreferences.getInstance();
    if (prefs.getBool(_prefsKey) ?? false) {
      await _service.initialize();
      _isEnabled = true;
      _captureKnownStatuses();
    }
    notifyListeners();
  }

  Future<void> toggle() async {
    if (_isEnabled) {
      await disable();
    } else {
      await enable();
    }
  }

  Future<void> enable() async {
    await _service.initialize();

    final granted = await _service.requestPermission();
    if (!granted) {
      _errorMessage = 'Permiso de notificaciones denegado';
      notifyListeners();
      return;
    }
    _errorMessage = null;

    _isEnabled = true;
    _captureKnownStatuses();
    await _savePreference();
    notifyListeners();
  }

  Future<void> disable() async {
    _isEnabled = false;
    _notificationTimer?.cancel();
    _notificationTimer = null;
    _pendingStatuses.clear();
    await _service.cancelAll();
    await _savePreference();
    notifyListeners();
  }

  void _captureKnownStatuses() {
    if (!_statusNotifier.hasLoadedStatuses) return;
    _knownStatuses = _statusNotifier.statuses.toSet();
    _hasKnownStatuses = true;
  }

  void _onStatusesChanged() {
    if (!_statusNotifier.hasLoadedStatuses) return;

    final currentStatuses = _statusNotifier.statuses.toSet();
    if (!_hasKnownStatuses) {
      _knownStatuses = currentStatuses;
      _hasKnownStatuses = true;
      return;
    }

    final newStatuses = currentStatuses.difference(_knownStatuses);
    _knownStatuses = currentStatuses;
    if (!_isEnabled || newStatuses.isEmpty) return;

    _pendingStatuses.addAll(newStatuses);
    _notificationTimer ??=
        Timer(_notificationInterval, _sendPendingNotification);
  }

  void _sendPendingNotification() {
    _notificationTimer = null;
    final newCount = _pendingStatuses.length;
    _pendingStatuses.clear();
    if (!_isEnabled || newCount == 0) return;

    final t = LocaleSettings.currentLocale.buildSync();
    final body = newCount == 1
        ? t.detail.new_status_single
        : t.detail.new_status_plural(count: newCount);
    unawaited(_service.showGroupedNotification(newCount, body));
  }

  Future<void> _savePreference() async {
    final prefs = await SharedPreferences.getInstance();
    await prefs.setBool(_prefsKey, _isEnabled);
  }

  @override
  void dispose() {
    _notificationTimer?.cancel();
    _pendingStatuses.clear();
    _statusNotifier.removeListener(_onStatusesChanged);
    super.dispose();
  }
}
