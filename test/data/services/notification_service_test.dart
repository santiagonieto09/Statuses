import 'package:flutter/foundation.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:flutter_local_notifications_platform_interface/flutter_local_notifications_platform_interface.dart'; // ignore: depend_on_referenced_packages
import 'package:statuses/data/services/notification_service.dart';

class _FakeNotificationsPlatform extends FlutterLocalNotificationsPlatform {
  final List<({int id, String? title, String? body, String? payload})> shown =
      [];
  int cancelAllCalls = 0;

  @override
  Future<void> show(
    int id,
    String? title,
    String? body, {
    String? payload,
  }) async {
    shown.add((id: id, title: title, body: body, payload: payload));
  }

  @override
  Future<void> cancelAll() async {
    cancelAllCalls++;
  }
}

void main() {
  TestWidgetsFlutterBinding.ensureInitialized();

  late _FakeNotificationsPlatform platform;

  setUp(() {
    platform = _FakeNotificationsPlatform();
    FlutterLocalNotificationsPlatform.instance = platform;
    debugDefaultTargetPlatformOverride = TargetPlatform.windows;
  });

  tearDown(() {
    debugDefaultTargetPlatformOverride = null;
  });

  test('initialize no falla en escritorio', () async {
    await NotificationService().initialize();
  });

  test('requestPermission concede por defecto', () async {
    expect(await NotificationService().requestPermission(), isTrue);
  });

  test('showGroupedNotification muestra la notificación', () async {
    await NotificationService().showGroupedNotification(3, '3 nuevos estados');

    expect(platform.shown.single.id, 1000);
    expect(platform.shown.single.title, 'Statuses');
    expect(platform.shown.single.body, '3 nuevos estados');
  });

  test('cancelAll cancela las notificaciones', () async {
    await NotificationService().cancelAll();

    expect(platform.cancelAllCalls, 1);
  });
}
