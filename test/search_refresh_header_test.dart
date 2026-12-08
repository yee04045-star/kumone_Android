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
          child: ListView(
            physics: const AlwaysScrollableScrollPhysics(parent: ClampingScrollPhysics()),
            children: const [SizedBox(height: 100, child: Text('Result'))],
          ),
        ),
      ),
    )));
    final before = tester.getTopLeft(find.byKey(headerKey));
    await tester.drag(find.text('Result'), const Offset(0, 420));
    await tester.pumpAndSettle();
    expect(refreshed, 1);
    expect(tester.getTopLeft(find.byKey(headerKey)), before);
    expect(find.byType(CircularProgressIndicator), findsNothing);
  });
}
