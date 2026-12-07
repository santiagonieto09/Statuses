import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/data/services/permission_service.dart';

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  final messenger =
      TestDefaultBinaryMessengerBinding.instance.defaultBinaryMessenger;
  const channel = MethodChannel('flutter.baseflow.com/permissions/methods');

  setUp(() {
    SharedPreferences.setMockInitialValues({});
  });

  tearDown(() {
    messenger.setMockMethodCallHandler(channel, null);
  });

  test('androidSdkVersion devuelve 0 fuera de Android', () async {
    expect(await androidSdkVersion, 0);
  });

  test('checkStoragePermission concede fuera de Android', () async {
    final service = PermissionService();
    expect(await service.checkStoragePermission(), PermissionState.granted);
  });

  test('requestStoragePermission concede fuera de Android', () async {
    final service = PermissionService();
    expect(await service.requestStoragePermission(), PermissionState.granted);
  });

  test('openAppSettings invoca el canal de permisos', () async {
    var called = false;
    messenger.setMockMethodCallHandler(channel, (call) async {
      if (call.method == 'openAppSettings') {
        called = true;
        return true;
      }
      return null;
    });

    await PermissionService().openAppSettings();

    expect(called, isTrue);
  });
}
