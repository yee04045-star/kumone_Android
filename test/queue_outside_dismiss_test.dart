import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:kumone_flutter/core/storage/settings_store.dart';
import 'package:kumone_flutter/ui/pages/queue_page.dart';

void main() {
  testWidgets('queue flex is handle-only and shares menu blur for custom content', (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    await tester.pumpWidget(ChangeNotifierProvider.value(value: settings,
      child: MaterialApp(home: Scaffold(body: QueuePage(content: ListView.builder(
        itemCount: 60, itemBuilder: (_, i) => SizedBox(height: 48, child: Text('Match $i'))))))));
    final lensFinder = find.byType(LiquidGlassLens);
    final lens = tester.widget<LiquidGlassLens>(lensFinder);
    expect(lens.touchRegionHeight, 28);
    expect(lens.touch!.flex!.holdScale, 0);
    expect(lens.touch!.flex!.tapScale, 0);
    expect(lens.style.blur, settings.songMenuBlur);
    final box = tester.getRect(lensFinder);
    await tester.dragFrom(Offset(box.center.dx, box.top + 120), const Offset(0, -80));
    await tester.pumpAndSettle();
    expect(tester.getRect(lensFinder).height, closeTo(box.height, .1));
    expect(tester.widget<LiquidGlassLens>(lensFinder).style.blur, settings.songMenuBlur);
    await tester.dragFrom(Offset(box.center.dx, box.top + 10), const Offset(0, -100));
    await tester.pumpAndSettle();
    expect(tester.getRect(lensFinder).height, greaterThan(box.height));
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });
  testWidgets('queue ignores interior blank taps and closes on exterior tap', (tester) async {
    SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    await tester.pumpWidget(ChangeNotifierProvider.value(value: settings,
      child: MaterialApp(home: Builder(builder: (context) => Scaffold(
        body: TextButton(onPressed: () => showModalBottomSheet<void>(
          context: context, isScrollControlled: true,
          backgroundColor: Colors.transparent,
          builder: (_) => const QueuePage(content: SizedBox.expand())),
          child: const Text('Queue')),
      ))),
    ));
    await tester.tap(find.text('Queue'));
    await tester.pumpAndSettle();
    await tester.tapAt(const Offset(400, 400));
    await tester.pumpAndSettle();
    expect(find.byType(QueuePage), findsOneWidget);
    await tester.tapAt(const Offset(400, 40));
    await tester.pumpAndSettle();
    expect(find.byType(QueuePage), findsNothing);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });
}
