import 'package:material_ui/material_ui.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:shared_preferences/shared_preferences.dart';
import 'package:statuses/data/models/status_file.dart';
import 'package:statuses/i18n/translations.g.dart';
import 'package:statuses/providers/notification_notifier.dart';
import 'package:statuses/providers/status_notifier.dart';
import '../mocks.dart';

StatusFile _status(String fileName) => createTestStatus(
      filePath: '/status/$fileName',
      fileName: fileName,
      lastModified: DateTime.utc(2024),
    );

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

  tearDown(() {
    statusNotifier.dispose();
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

    testWidgets('agrupa estados nuevos en ventanas de un minuto',
        (tester) async {
      final existing = [
        _status('existing-1.jpg'),
        _status('existing-2.jpg'),
        _status('existing-3.jpg'),
      ];
      fakeRepo.setStatuses(existing);
      await statusNotifier.loadStatuses();
      await tester.pumpWidget(const SizedBox());

      final notifier = NotificationNotifier(
        statusNotifier,
        service: service,
      );
      await notifier.enable();
      expect(notifier.isEnabled, isTrue);

      final firstBatch = [
        _status('new-1.jpg'),
        _status('new-2.jpg'),
      ];
      fakeRepo.setStatuses([...existing, ...firstBatch]);
      await statusNotifier.loadStatuses();
      await tester.pump();

      expect(service.notifications, isEmpty);

      fakeRepo.setStatuses([...existing, ...firstBatch]);
      await statusNotifier.loadStatuses();
      await tester.pump();
      expect(service.notifications, isEmpty);

      fakeRepo.setStatuses([
        ...existing,
        ...firstBatch,
        _status('new-3.jpg'),
      ]);
      await statusNotifier.loadStatuses();
      await tester.pump();
      expect(service.notifications, isEmpty);

      await tester.pump(const Duration(seconds: 59));
      expect(service.notifications, isEmpty);
      await tester.pump(const Duration(seconds: 1));
      expect(service.notifications, hasLength(1));
      expect(service.notifications.single.count, 3);

      fakeRepo.setStatuses([
        ...existing,
        ...firstBatch,
        _status('new-3.jpg'),
        _status('new-4.jpg'),
      ]);
      await statusNotifier.loadStatuses();
      await tester.pump();
      expect(service.notifications, hasLength(1));

      await tester.pump(const Duration(minutes: 1));
      expect(service.notifications, hasLength(2));
      expect(service.notifications.last.count, 1);

      notifier.dispose();
    });

    testWidgets(
        'la preferencia restaurada ignora la carga inicial y el lote parcial',
        (tester) async {
      SharedPreferences.setMockInitialValues({
        'notification_service_enabled': true,
      });
      final existing = List.generate(
        25,
        (i) => _status('existing-$i.jpg'),
      );
      fakeRepo.setStatuses(existing);

      final notifier = NotificationNotifier(
        statusNotifier,
        service: service,
      );
      await tester.pump();
      expect(notifier.isEnabled, isTrue);

      await statusNotifier.loadStatuses();
      expect(statusNotifier.statusCount, 20);
      expect(statusNotifier.hasLoadedStatuses, isFalse);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(statusNotifier.statusCount, 25);
      expect(statusNotifier.hasLoadedStatuses, isTrue);
      expect(service.notifications, isEmpty);

      fakeRepo.setStatuses([...existing, _status('new.jpg')]);
      await statusNotifier.loadStatuses();
      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      await tester.pump(const Duration(minutes: 1));

      expect(service.notifications, hasLength(1));
      expect(service.notifications.single.count, 1);

      notifier.dispose();
    });

    testWidgets('detecta archivos nuevos aunque el total permanezca igual',
        (tester) async {
      final oldStatus = _status('old.jpg');
      final retainedStatus = _status('retained.jpg');
      fakeRepo.setStatuses([oldStatus, retainedStatus]);
      await statusNotifier.loadStatuses();
      await tester.pumpWidget(const SizedBox());

      final notifier = NotificationNotifier(
        statusNotifier,
        service: service,
      );
      await notifier.enable();

      fakeRepo.setStatuses([retainedStatus, _status('replacement.jpg')]);
      await statusNotifier.loadStatuses();
      await tester.pump();

      expect(statusNotifier.statusCount, 2);
      expect(service.notifications, isEmpty);
      await tester.pump(const Duration(minutes: 1));
      expect(service.notifications, hasLength(1));
      expect(service.notifications.single.count, 1);

      notifier.dispose();
    });
  });
}
