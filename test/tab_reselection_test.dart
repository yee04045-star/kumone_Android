import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumone_flutter/core/storage/settings_store.dart';
import 'package:kumone_flutter/ui/widgets/status_bar_scroll_top.dart';
import 'package:kumone_flutter/ui/widgets/top_tab_chrome.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';

void main() {
  test('tap-to-top defaults off and is persisted independently', () async {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
    final settings = SettingsStore();
    addTearDown(settings.dispose);
    await settings.load();
    expect(settings.tabTapToTop, isFalse);
    await settings.setTabTapToTop(true);
    final restored = SettingsStore();
    addTearDown(restored.dispose);
    await restored.load();
    expect(restored.tabTapToTop, isTrue);
    expect(restored.statusBarDoubleTapToTop, isTrue);
  });

  for (final mode in ['disabled', 'during animation', 'at top', 'no scroll']) {
    testWidgets('active detail tab returns home: $mode', (tester) async {
      final navigator = GlobalKey<NavigatorState>();
      final rootScroll = ScrollController(initialScrollOffset: 300);
      final detailScroll = ScrollController(initialScrollOffset: 300);
      final reselect = TabReselection();
      addTearDown(rootScroll.dispose);
      addTearDown(detailScroll.dispose);
      Widget list(ScrollController controller) => ListView(
            controller: controller,
            children: const [SizedBox(height: 1600)],
          );
      await tester.pumpWidget(MaterialApp(
        navigatorKey: navigator,
        home: Scaffold(body: list(rootScroll)),
      ));
      final state = navigator.currentState!;
      final root =
          ModalRoute.of(tester.element(find.byType(ListView))) as PageRoute;
      reselect.handle(state, root, atRoot: true, scrollChildPage: false);
      await tester.pumpAndSettle();
      expect(rootScroll.offset, 0);
      rootScroll.jumpTo(200);
      final detail = MaterialPageRoute<void>(
          builder: (_) => Scaffold(
                body: mode == 'no scroll'
                    ? const Text('detail')
                    : list(detailScroll),
              ));
      state.push(detail);
      await tester.pumpAndSettle();
      void tapDetail() => reselect.handle(state, detail,
          atRoot: false, scrollChildPage: mode != 'disabled');
      tapDetail();
      if (mode == 'during animation' || mode == 'at top') {
        expect(detail.isCurrent, isTrue);
        if (mode == 'at top') {
          await tester.pumpAndSettle();
          expect(detailScroll.offset, 0);
        } else {
          await tester.pump();
          await tester.pump(const Duration(milliseconds: 90));
          expect(detailScroll.offset, inExclusiveRange(0, 300));
        }
        tapDetail();
      }
      await tester.pumpAndSettle();
      expect(root.isCurrent, isTrue);
      expect(rootScroll.offset, 200);
    });
  }

  testWidgets('one reselect resets both nested body and collapsed header', (tester) async {
    final navigator = GlobalKey<NavigatorState>();
    final nested = GlobalKey<NestedScrollViewState>();
    await tester.pumpWidget(MaterialApp(navigatorKey: navigator,
      home: Scaffold(body: NestedScrollView(key: nested,
        headerSliverBuilder: (_, scrolled) => const [
          SliverAppBar(title: Text('Search'), expandedHeight: 160),
        ],
        body: ListView.builder(itemCount: 100,
          itemBuilder: (_, i) => SizedBox(height: 50, child: Text('$i'))),
      )),
    ));
    await tester.fling(find.byType(ListView), const Offset(0, -900), 1500);
    await tester.pumpAndSettle();
    expect(nested.currentState!.outerController.offset, greaterThan(0));
    expect(nested.currentState!.innerController.offset, greaterThan(0));
    final route = ModalRoute.of(tester.element(find.byType(NestedScrollView))) as PageRoute;
    TabReselection().handle(navigator.currentState!, route,
      atRoot: true, scrollChildPage: false);
    await tester.pumpAndSettle();
    expect(nested.currentState!.outerController.offset, 0);
    expect(nested.currentState!.innerController.offset, 0);
    expect(tester.takeException(), isNull);
  });

  testWidgets('top tab shadow gets its own bounds without resizing the tab',
      (tester) async {
    const key = Key('tabs');
    await tester.pumpWidget(const MaterialApp(
        home: Center(
      child: SizedBox(
          width: 224,
          height: 42,
          child: KumoneTopTabChrome(visible: true, child: SizedBox(key: key))),
    )));
    await tester.pumpAndSettle();
    final tab = tester.getRect(find.byKey(key));
    final shadow = find.descendant(
        of: find.byType(KumoneTopTabChrome),
        matching: find.byType(CustomPaint));
    expect(tab.size, const Size(224, 42));
    expect(tester.getRect(shadow), tab.inflate(16));
    final reveal = find.descendant(
        of: find.byType(KumoneTopTabChrome), matching: find.byType(ClipRect));
    final clip = tester.widget<ClipRect>(reveal).clipper!.getClip(tab.size);
    expect(clip.contains(const Offset(-15, 57)), isTrue);
    expect(clip.contains(const Offset(239, -15)), isTrue);
  });
}
