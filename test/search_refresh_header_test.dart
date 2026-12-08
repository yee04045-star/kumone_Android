import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumone_flutter/ui/widgets/glass_refresh.dart';

void main() {
  testWidgets('refresh below nested header does not pull header down', (tester) async {
    var refreshed = 0;
    const headerKey = Key('search header');
    await tester.pumpWidget(MaterialApp(home: Scaffold(
      body: NestedScrollView(
        physics: const ClampingScrollPhysics(),
        headerSliverBuilder: (_, __) => const [SliverToBoxAdapter(
          child: SizedBox(key: headerKey, height: 110, child: Text('Search and categories')),
        )],
        body: KumoneGlassRefresh.adaptive(
          onRefresh: () async { refreshed++; },
          child: Stack(children: [Positioned.fill(child: ListView(
            physics: const BouncingScrollPhysics(parent: AlwaysScrollableScrollPhysics()),
            children: const [SizedBox(height: 100, child: Text('Result'))],
          ))]),
        ),
      ),
    )));
    final before = tester.getTopLeft(find.byKey(headerKey));
    final resultBefore = tester.getTopLeft(find.text('Result'));
    final gesture = await tester.startGesture(tester.getCenter(find.text('Result')));
    await gesture.moveBy(const Offset(0, 180));
    await tester.pump();
    expect(tester.getTopLeft(find.text('Result')).dy, greaterThan(resultBefore.dy));
    expect(tester.getTopLeft(find.byKey(headerKey)), before);
    await gesture.moveBy(const Offset(0, 180));
    await tester.pump();
    await gesture.up();
    await tester.pumpAndSettle();
    expect(refreshed, 1);
    expect(tester.getTopLeft(find.byKey(headerKey)), before);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
