import 'dart:async';
import 'dart:io';
import 'package:device_info_plus/device_info_plus.dart';
import 'package:permission_handler/permission_handler.dart' as ph;
import 'package:shared_preferences/shared_preferences.dart';

enum PermissionState { granted, denied, permanentlyDenied }

int? _cachedSdkVersion;
DeviceInfoPlugin? _deviceInfo;
Future<int>? _androidSdkVersionFuture;

Future<int> get androidSdkVersion async {
  if (!Platform.isAndroid) return 0;
  if (_cachedSdkVersion != null) return _cachedSdkVersion!;
  _androidSdkVersionFuture ??= _fetchAndroidSdkVersion();
  return _androidSdkVersionFuture!;
}

Future<int> _fetchAndroidSdkVersion() async {
  final prefs = await SharedPreferences.getInstance();
  _cachedSdkVersion = prefs.getInt('cached_android_sdk_version');
  if (_cachedSdkVersion != null) {
    return _cachedSdkVersion!;
  }

  _deviceInfo ??= DeviceInfoPlugin();
  final androidInfo = await _deviceInfo!.androidInfo;
  _cachedSdkVersion = androidInfo.version.sdkInt;
  unawaited(prefs.setInt('cached_android_sdk_version', _cachedSdkVersion!));
  return _cachedSdkVersion!;
}

class PermissionService {
  PermissionState _checkPermissionState(ph.PermissionStatus status) {
    if (status.isGranted) return PermissionState.granted;
    if (status.isPermanentlyDenied) return PermissionState.permanentlyDenied;
    return PermissionState.denied;
  }

  Future<PermissionState> requestStoragePermission() async {
    if (Platform.isAndroid) {
      final sdk = await androidSdkVersion;

      if (sdk >= 30) {
        final manage = await ph.Permission.manageExternalStorage.request();
        if (manage.isGranted) return PermissionState.granted;
        if (manage.isPermanentlyDenied) {
          return PermissionState.permanentlyDenied;
        }
        return PermissionState.denied;
      } else {
        final status = await ph.Permission.storage.request();
        return _checkPermissionState(status);
      }
    }
    return PermissionState.granted;
  }

  Future<PermissionState> checkStoragePermission() async {
    if (Platform.isAndroid) {
      final sdk = await androidSdkVersion;

      if (sdk >= 30) {
        final status = await ph.Permission.manageExternalStorage.status;
        return _checkPermissionState(status);
      } else {
        final status = await ph.Permission.storage.status;
        return _checkPermissionState(status);
      }
    }
    return PermissionState.granted;
  }

  Future<void> openAppSettings() async {
    await ph.openAppSettings();
  }
}
