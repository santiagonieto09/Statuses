import 'package:flutter_test/flutter_test.dart';
import 'package:material_ui/material_ui.dart';
import 'package:statuses/ui/widgets/shimmer_loading.dart';

void main() {
  Future<void> pumpShimmer(WidgetTester tester, ShimmerLoading shimmer) async {
    tester.view.physicalSize = const Size(1080, 1920);
    tester.view.devicePixelRatio = 3.0;
    addTearDown(tester.view.reset);
    await tester.pumpWidget(
      MaterialApp(home: Scaffold(body: shimmer)),
    );
    await tester.pump();
  }

  testWidgets(
      'el skeleton de cuadrícula usa celdas cuadradas y llena la pantalla',
      (tester) async {
    await pumpShimmer(tester, const ShimmerLoading());

    final grid = tester.widget<GridView>(find.byType(GridView));
    final delegate =
        grid.gridDelegate as SliverGridDelegateWithFixedCrossAxisCount;

    // Mismas medidas que StatusGridScreen: 3 columnas, separación 4 y celdas 1:1.
    expect(delegate.crossAxisCount, 3);
    expect(delegate.crossAxisSpacing, 4);
    expect(delegate.mainAxisSpacing, 4);
    expect(delegate.childAspectRatio, 1.0);

    // Antes se dibujaban solo 6 placeholders; ahora cubren la pantalla.
    expect(grid.childrenDelegate.estimatedChildCount, greaterThan(6));
  });

  testWidgets('el skeleton de lista usa filas en lugar de cuadrícula',
      (tester) async {
    await pumpShimmer(tester, const ShimmerLoading(isGrid: false));

    expect(find.byType(ListView), findsOneWidget);
    expect(find.byType(GridView), findsNothing);

    final list = tester.widget<ListView>(find.byType(ListView));
    expect(list.childrenDelegate.estimatedChildCount, greaterThan(6));
  });
}
