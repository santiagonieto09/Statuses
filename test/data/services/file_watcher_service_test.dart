import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/data/services/file_watcher_service.dart';

void main() {
  test('start no arranca watchers en el entorno de test', () {
    final service = FileWatcherService();
    service.start();
    service.stop();
    service.dispose();
  });

  test('changes es un stream de listas', () {
    final service = FileWatcherService();
    expect(service.changes, isA<Stream<List<String>>>());
    service.dispose();
  });
}
