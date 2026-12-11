import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:statuses/providers/status_notifier.dart';
import 'package:statuses/utils/file_utils.dart';
import '../mocks.dart';

void main() {
  late StatusNotifier notifier;
  late FakeStatusRepository fakeRepo;

  setUp(() {
    fakeRepo = FakeStatusRepository();
    notifier = StatusNotifier(fakeRepo);
  });

  group('StatusNotifier', () {
    test('initial state', () {
      expect(notifier.statusCount, 0);
      expect(notifier.isLoading, false);
      expect(notifier.viewMode, ViewMode.grid);
      expect(notifier.filterMode, FilterMode.all);
      expect(notifier.errorMessage, isNull);
    });

    test('setFilterMode changes filter', () {
      notifier.setFilterMode(FilterMode.photo);
      expect(notifier.filterMode, FilterMode.photo);
      notifier.setFilterMode(FilterMode.video);
      expect(notifier.filterMode, FilterMode.video);
      notifier.setFilterMode(FilterMode.all);
      expect(notifier.filterMode, FilterMode.all);
    });

    test('filteredStatuses returns list for all mode', () {
      notifier.setFilterMode(FilterMode.all);
      expect(notifier.filteredStatuses, isA<List>());
    });

    test('loadStatuses carga y clasifica los estados', () async {
      fakeRepo.setStatuses([
        createTestStatus(fileName: 'foto.jpg'),
        createTestStatus(
          fileName: 'clip.mp4',
          extension: '.mp4',
          mediaType: MediaType.video,
        ),
      ]);

      await notifier.loadStatuses();

      expect(notifier.statusCount, 2);
      expect(notifier.isLoading, isFalse);
      expect(notifier.needsSafFallback, isFalse);

      notifier.setFilterMode(FilterMode.photo);
      expect(notifier.filteredStatuses.single.fileName, 'foto.jpg');
      notifier.setFilterMode(FilterMode.video);
      expect(notifier.filteredStatuses.single.fileName, 'clip.mp4');
    });

    test('loadStatuses marca needsSafFallback si no hay estados', () async {
      fakeRepo.needsSaf = true;

      await notifier.loadStatuses();

      expect(notifier.needsSafFallback, isTrue);
    });

    test('loadStatuses captura errores del repositorio', () async {
      fakeRepo.loadError = Exception('boom');

      await notifier.loadStatuses();

      expect(notifier.isLoading, isFalse);
      expect(notifier.errorMessage, contains('Failed to load statuses'));
    });

    test('toggleViewMode alterna entre cuadrícula y lista', () {
      notifier.toggleViewMode();
      expect(notifier.viewMode, ViewMode.list);
      notifier.toggleViewMode();
      expect(notifier.viewMode, ViewMode.grid);
    });

    test('setViewMode fija el modo', () {
      notifier.setViewMode(ViewMode.list);
      expect(notifier.viewMode, ViewMode.list);
    });

    test('grantSafPermission carga estados si se concede', () async {
      fakeRepo.requestedSafUri = Uri.parse('content://tree');
      fakeRepo.setStatuses([createTestStatus()]);

      expect(await notifier.grantSafPermission(), isTrue);
      expect(notifier.statusCount, 1);
      expect(notifier.needsSafFallback, isFalse);
    });

    test('grantSafPermission devuelve false si se cancela', () async {
      expect(await notifier.grantSafPermission(), isFalse);
    });

    testWidgets('loadStatuses pagina más de 20 estados', (tester) async {
      fakeRepo.setStatuses(
        List.generate(25, (i) => createTestStatus(fileName: 'f$i.jpg')),
      );

      await notifier.loadStatuses();
      expect(notifier.statusCount, 20);
      expect(notifier.hasLoadedStatuses, isFalse);

      await tester.pumpWidget(const SizedBox());
      await tester.pump();
      expect(notifier.statusCount, 25);
      expect(notifier.hasLoadedStatuses, isTrue);
    });

    testWidgets('refresh recarga y captura errores', (tester) async {
      fakeRepo.setStatuses([createTestStatus(fileName: 'r.jpg')]);
      await notifier.refresh();
      await tester.pump();
      expect(notifier.statusCount, 1);

      fakeRepo.loadError = Exception('refresh fail');
      await notifier.refresh();
      expect(notifier.errorMessage, contains('Refresh failed'));
    });

    test('dispose cancela el watcher', () {
      notifier.dispose();
    });
  });
}
