import 'dart:io';

import 'package:flutter_test/flutter_test.dart';
import 'package:statuses/data/services/metadata_index_cache.dart';

void main() {
  late Directory root;
  late MetadataIndexCache cache;

  setUp(() {
    root = Directory.systemTemp.createTempSync('metadata_cache_');
    cache = MetadataIndexCache(directoryProvider: () async => root);
  });

  tearDown(() {
    if (root.existsSync()) root.deleteSync(recursive: true);
  });

  test('persists and replaces an index', () async {
    await cache.write('statuses', {'version': 1, 'entries': <Object>[]});
    await cache.write('statuses', {'version': 2, 'entries': <Object>[]});

    expect(await cache.read('statuses'), {
      'version': 2,
      'entries': <Object>[],
    });
  });

  test('ignores malformed JSON so the source can be rescanned', () async {
    File('${root.path}/metadata_indexes/statuses.json')
      ..createSync(recursive: true)
      ..writeAsStringSync('{invalid json');

    expect(await cache.read('statuses'), isNull);
  });

  test('returns null when the index does not exist', () async {
    expect(await cache.read('documents'), isNull);
  });
}
