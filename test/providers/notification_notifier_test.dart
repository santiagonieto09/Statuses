import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/notification_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import '../mocks.dart';

void main() {
  late StatusNotifier statusNotifier;
  late FakeStatusRepository fakeRepo;
  late FakeNotificationService service;

  setUp(() async {
    SharedPreferences.setMockInitialValues({});
    LocaleSettings.setLocaleSync(AppLocale.en);
    fakeRepo = FakeStatusRepository();
    statusNotifier = StatusNotifier(fakeRepo);
    service = FakeNotificationService();
  });

  group('NotificationNotifier', () {
    test('initial state is disabled', () async {
      final notifier = NotificationNotifier(
        statusNotifier,
        service: service,
      );
      await Future<void>.delayed(Duration.zero);
      expect(notifier.isEnabled, false);
      notifier.dispose();
    });

    test('carga la preferencia activada e inicializa el servicio', () async {
      SharedPreferences.setMockInitialValues({
        'notification_service_enabled': true,
      });
      final notifier = NotificationNotifier(
        statusNotifier,
        service: service,
      );

      await Future<void>.delayed(Duration.zero);

      expect(notifier.isEnabled, isTrue);
      expect(service.initialized, isTrue);
      notifier.dispose();
    });

    test('enable activa las notificaciones y guarda la preferencia',
        () async {
      final notifier = NotificationNotifier(
        statusNotifier,
        service: service,
      );

      await notifier.enable();

      expect(notifier.isEnabled, isTrue);
      expect(service.permissionRequests, 1);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('notification_service_enabled'), isTrue);
      notifier.dispose();
    });

    test('enable muestra error si se deniega el permiso', () async {
      service.permissionGranted = false;
      final notifier = NotificationNotifier(
        statusNotifier,
        service: service,
      );

      await notifier.enable();

      expect(notifier.isEnabled, isFalse);
      expect(notifier.errorMessage, contains('denegado'));
      notifier.dispose();
    });

    test('disable cancela notificaciones y guarda la preferencia', () async {
      final notifier = NotificationNotifier(
        statusNotifier,
        service: service,
      );
      await notifier.enable();

      await notifier.disable();

      expect(notifier.isEnabled, isFalse);
      expect(service.canceled, isTrue);
      final prefs = await SharedPreferences.getInstance();
      expect(prefs.getBool('notification_service_enabled'), isFalse);
      notifier.dispose();
    });

    test('toggle alterna el estado', () async {
      final notifier = NotificationNotifier(
        statusNotifier,
        service: service,
      );

      await notifier.toggle();
      expect(notifier.isEnabled, isTrue);

      await notifier.toggle();
      expect(notifier.isEnabled, isFalse);
      notifier.dispose();
    });

    testWidgets('el polling notifica nuevos estados', (tester) async {
      final notifier = NotificationNotifier(
        statusNotifier,
        service: service,
      );
      await notifier.enable();
      expect(notifier.isEnabled, isTrue);

      fakeRepo.setStatuses([createTestStatus(fileName: 'nuevo.jpg')]);
      await statusNotifier.loadStatuses();

      await tester.pump(const Duration(seconds: 60));
      expect(service.notifications, hasLength(1));
      expect(service.notifications.single.count, 1);
      expect(service.notifications.single.body, isNotEmpty);

      fakeRepo.setStatuses(List.generate(
        3,
        (i) => createTestStatus(fileName: 'n$i.jpg'),
      ));
      await statusNotifier.loadStatuses();
      await tester.pump(const Duration(seconds: 60));

      expect(service.notifications, hasLength(2));
      expect(service.notifications.last.count, 2);

      await tester.pump(const Duration(seconds: 60));
      expect(service.notifications, hasLength(2));

      notifier.dispose();
    });
  });
}
