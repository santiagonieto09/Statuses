import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:statuses/ui/theme/light_theme.dart';
import 'package:statuses/ui/widgets/app_search_bar.dart';

void main() {
  testWidgets('renders hint, search icon and notifies text changes',
      (tester) async {
    final changes = <String>[];
    await tester.pumpWidget(
      MaterialApp(
        theme: LightTheme.theme,
        home: Scaffold(
          body: AppSearchBar(
            hintText: 'Search documents',
            clearButtonTooltip: 'Clear search',
            onChanged: changes.add,
          ),
        ),
      ),
    );

    final searchBar = tester.widget<SearchBar>(find.byType(SearchBar));
    expect(searchBar.hintText, 'Search documents');
    expect(searchBar.leading, isA<Icon>());
    expect(find.byIcon(Icons.search_rounded), findsOneWidget);
    expect(find.byIcon(Icons.close_rounded), findsNothing);

    await tester.enterText(find.byType(SearchBar), 'Report');
    await tester.pump();
    expect(changes, ['Report']);
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    await tester.tap(find.byTooltip('Clear search'));
    await tester.pump();
    expect(changes, ['Report', '']);
    expect(find.byIcon(Icons.close_rounded), findsNothing);
    expect(searchBar.controller?.text, isEmpty);
  });

  testWidgets('syncs externally supplied values without losing selection',
      (tester) async {
    var value = 'old';
    late StateSetter setOuterState;
    await tester.pumpWidget(
      MaterialApp(
        theme: LightTheme.theme,
        home: Scaffold(
          body: StatefulBuilder(
            builder: (context, setState) {
              setOuterState = setState;
              return AppSearchBar(
                hintText: 'Search',
                value: value,
                onChanged: (_) {},
              );
            },
          ),
        ),
      ),
    );

    SearchBar searchBar() => tester.widget<SearchBar>(find.byType(SearchBar));
    expect(searchBar().controller?.text, 'old');
    expect(find.byIcon(Icons.close_rounded), findsOneWidget);

    setOuterState(() => value = 'new query');
    await tester.pump();
    expect(searchBar().controller?.text, 'new query');
    expect(searchBar().controller?.selection.baseOffset, 'new query'.length);

    setOuterState(() {});
    await tester.pump();
    expect(searchBar().controller?.text, 'new query');
  });
}
