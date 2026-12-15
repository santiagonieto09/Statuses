import 'dart:io';

import 'package:material_ui/material_ui.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/data/repositories/status_repository.dart';
import 'package:statuses/data/services/download_service.dart';
import 'package:statuses/data/services/notification_service.dart';
import 'package:statuses/data/services/permission_service.dart';
import 'package:statuses/data/services/saf_service.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/utils/file_utils.dart';

class FakeStatusRepository extends StatusRepository {
  FakeStatusRepository({super.statusPaths});

  List<StatusFile> _statuses = [];
  bool needsSaf = false;
  bool hasDirectory = true;
  Uri? safUri;
  Uri? requestedSafUri;
  Object? loadError;
  int loadCalls = 0;
  final List<String> copiedDirs = [];

  void setStatuses(List<StatusFile> statuses) {
    _statuses = statuses;
  }

  @override
  Future<List<StatusFile>?> loadCachedStatuses() async => null;

  @override
  Future<List<StatusFile>> loadStatuses({
    bool forceRefresh = false,
    CachedStatusCallback? onCached,
  }) async {
    loadCalls++;
    if (loadError != null) throw loadError!;
    return _statuses;
  }

  @override
  Future<bool> needsSafFallback() async => needsSaf;

  @override
  Future<bool> hasStatusDirectory() async => hasDirectory;

  @override
  Future<Uri?> requestSafPermission() async => requestedSafUri;

  @override
  Future<void> copyToDirectory(StatusFile status, String destDir) async {
    copiedDirs.add(destDir);
  }
}

class FakeDownloadService extends DownloadService {
  FakeDownloadService({super.storageBasePath});

  final List<StatusFile> saved = [];
  final List<StatusFile> downloads = [];
  final List<StatusFile> shares = [];
  final List<String> sharedFilePaths = [];
  Object? downloadError;
  Object? shareError;
  String storageUsage = '0 B';
  String directory = Directory.systemTemp.path;
  int directoryCalls = 0;

  @override
  Future<String> getDownloadDirectory() async {
    directoryCalls++;
    return directory;
  }

  @override
  Future<String> downloadStatus(StatusFile status) async {
    if (downloadError != null) throw downloadError!;
    downloads.add(status);
    if (!saved.any((s) => s.fileName == status.fileName)) {
      saved.add(status);
    }
    return '$directory/${status.fileName}';
  }

  @override
  Future<List<StatusFile>> getSavedStatuses() async => List.of(saved);

  @override
  Future<String> getStorageUsage() async => storageUsage;

  @override
  Future<void> shareStatus(StatusFile status) async {
    if (shareError != null) throw shareError!;
    shares.add(status);
  }

  @override
  Future<void> shareFile(String filePath, {String? mimeType}) async {
    if (shareError != null) throw shareError!;
    sharedFilePaths.add(filePath);
  }
}

class FakeNotificationService extends NotificationService {
  bool initialized = false;
  bool permissionGranted = true;
  bool canceled = false;
  int permissionRequests = 0;
  final List<({int count, String body})> notifications = [];

  @override
  Future<void> initialize() async {
    initialized = true;
  }

  @override
  Future<bool> requestPermission() async {
    permissionRequests++;
    return permissionGranted;
  }

  @override
  Future<void> showGroupedNotification(int newCount, String body) async {
    notifications.add((count: newCount, body: body));
  }

  @override
  Future<void> cancelAll() async {
    canceled = true;
  }
}

class FakePermissionService extends PermissionService {
  PermissionState checkResult = PermissionState.denied;
  PermissionState requestResult = PermissionState.denied;
  int checkCalls = 0;
  int requestCalls = 0;
  int openSettingsCalls = 0;

  @override
  Future<PermissionState> checkStoragePermission() async {
    checkCalls++;
    return checkResult;
  }

  @override
  Future<PermissionState> requestStoragePermission() async {
    requestCalls++;
    return requestResult;
  }

  @override
  Future<void> openAppSettings() async {
    openSettingsCalls++;
  }
}

class FakeSafService extends SafService {
  Uri? grantedUri;
  Uri? requestedUri;
  List<StatusFile> statuses = [];
  int released = 0;

  @override
  Future<Uri?> getGrantedUri() async => grantedUri;

  @override
  Future<Uri?> requestPermission() async => requestedUri;

  @override
  Future<List<StatusFile>> loadStatuses(Uri treeUri) async => statuses;

  @override
  Future<void> releasePermission(Uri uri) async {
    released++;
  }

  @override
  Future<void> clearCache() async {}
}

/// Envuelve [home] con el árbol mínimo de localización usado por las pantallas.
Widget localizedApp(Widget home, {ThemeData? theme}) {
  return TranslationProvider(
    child: MaterialApp(
      locale: const Locale('en'),
      theme: theme,
      home: home,
    ),
  );
}

StatusFile createTestStatus({
  String filePath = '/status/file.jpg',
  String fileName = 'file.jpg',
  String extension = '.jpg',
  int fileSize = 1024,
  MediaType mediaType = MediaType.image,
  DateTime? lastModified,
}) {
  return StatusFile(
    filePath: filePath,
    fileName: fileName,
    extension: extension,
    fileSize: fileSize,
    lastModified: lastModified ?? DateTime.now(),
    mediaType: mediaType,
  );
}
