import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:liquid_glass_easy/liquid_glass_easy.dart';
import 'package:kumone_flutter/core/models/lyrics.dart';
import 'package:kumone_flutter/core/storage/settings_store.dart';
import 'package:kumone_flutter/ui/pages/now_playing_page.dart';
import 'package:kumone_flutter/ui/widgets/common.dart';
import 'package:kumone_flutter/ui/widgets/glass_category_chip.dart';
import 'package:kumone_flutter/ui/widgets/glass_side_navigation.dart';

void main() {
  setUp(() {
    SharedPreferencesAsyncPlatform.instance =
        InMemorySharedPreferencesAsync.empty();
  });
  testWidgets('immersive lyrics really resize plain, karaoke and furigana text',
      (tester) async {
    final settings = SettingsStore()..verbatim = false;
    const line = LyricLine(
        startMs: 0,
        text: '歌声',
        translation: 'Translation',
        romaji: 'romaji',
        words: [LyricWord('歌声', 0, 1000)],
        furigana: [FuriganaSegment('歌声', 'うたごえ')]);
    await tester.pumpWidget(ChangeNotifierProvider.value(
      value: settings,
      child: MaterialApp(
          home: Scaffold(
              body: Consumer<SettingsStore>(
        builder: (_, settings, __) => KumoneImmersiveLyricLine(
            line: line, current: true, settings: settings, playbackMs: 500),
      ))),
    ));
    expect(tester.widget<Text>(find.text('歌声')).style!.fontSize, 28.6);
    settings.previewLyricFontScale(1.8);
    await tester.pump();
    expect(tester.widget<Text>(find.text('歌声')).style!.fontSize,
        closeTo(46.8, .001));
    expect(tester.widget<Text>(find.text('Translation')).style!.fontSize,
        closeTo(28.8, .001));
    settings.verbatim = true;
    settings.previewLyricFontScale(.8);
    await tester.pump();
    // The default flowing renderer uses painted glyphs and a transparent
    // Text for layout; it must respect the same immersive font scale.
    expect(settings.flowingWordHighlight, isTrue);
    final flowing = find.byWidgetPredicate((widget) => widget is Text &&
        widget.data == '歌声' && widget.style?.color == Colors.transparent);
    expect(flowing, findsOneWidget);
    expect(tester.widget<Text>(flowing).style!.fontSize, closeTo(20.8, .001));
    final paint = find.ancestor(of: flowing, matching: find.byType(CustomPaint)).first;
    expect(tester.widget<CustomPaint>(paint).painter, isNotNull);
    final smallHeight = tester.getSize(paint).height;
    settings.previewLyricFontScale(1.8);
    await tester.pump();
    expect(tester.widget<Text>(flowing).style!.fontSize, closeTo(46.8, .001));
    expect(tester.getSize(paint).height, greaterThan(smallHeight));
    expect(tester.takeException(), isNull);
    // Keep checking the original renderer when the user disables flowing mode.
    await settings.setFlowingWordHighlight(false);
    settings.previewLyricFontScale(.8);
    await tester.pump();
    final karaoke = tester
        .widgetList<Text>(find.byType(Text))
        .firstWhere((t) => t.textSpan != null);
    final spans = (karaoke.textSpan! as TextSpan).children!.cast<TextSpan>();
    expect(spans.first.style!.fontSize, closeTo(20.8, .001));
    settings.verbatim = false;
    settings.annotation = LyricsAnnotationMode.furigana;
    settings.previewLyricFontScale(1.8);
    await tester.pump();
    expect(tester.widget<Text>(find.text('うたごえ')).style!.fontSize,
        closeTo(19.8, .001));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });

  testWidgets('flowing and original karaoke keep identical wrap at phone widths', (tester) async {
    final settings = SettingsStore()..verbatim = true;
    const texts = ['世界不再 你依然在站台', 'woman to man'];
    for (final text in texts) {
      for (final scale in [.8, 1.0, 1.1, 1.4, 1.8]) {
        final singleLine = TextPainter(text: TextSpan(children: [
          for (final char in text.characters) TextSpan(text: char,
            style: TextStyle(fontSize: 26 * scale, height: 1.3, fontWeight: FontWeight.w800)),
        ]), textDirection: TextDirection.ltr)..layout();
        final boundary = singleLine.width;
        singleLine.dispose();
        for (final width in [210.0, 280.0, 320.0, 354.0, 370.0, 402.0,
            boundary - .5, boundary + .5]) {
          settings.previewLyricFontScale(scale);
          Widget host() => ChangeNotifierProvider.value(value: settings,
            child: MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: width,
              child: KumoneImmersiveLyricLine(line: LyricLine(startMs: 0, text: text,
                translation: 'Translation below', words: [LyricWord(text, 0, 4000)]),
                current: true, settings: settings, playbackMs: 1000))))));
          await settings.setFlowingWordHighlight(false);
          await tester.pumpWidget(host());
          await tester.pump();
          final original = find.byWidgetPredicate((w) => w is Text && w.textSpan != null);
          final originalSize = tester.getSize(original);
          final translationY = tester.getTopLeft(find.text('Translation below')).dy;
          await settings.setFlowingWordHighlight(true);
          await tester.pumpWidget(host());
          await tester.pump();
          final transparent = find.byWidgetPredicate((w) => w is Text &&
            w.data == text && w.style?.color == Colors.transparent);
          final paint = find.ancestor(of: transparent, matching: find.byType(CustomPaint)).first;
          final size = tester.getSize(paint);
          final reason = '$text width=$width scale=$scale';
          expect(size.height, closeTo(originalSize.height, .01), reason: reason);
          expect(tester.getTopLeft(find.text('Translation below')).dy,
            closeTo(translationY, .01), reason: reason);
          expect(tester.getTopLeft(find.text('Translation below')).dy,
            greaterThanOrEqualTo(tester.getBottomLeft(paint).dy), reason: reason);
          expect(tester.takeException(), isNull, reason: reason);
        }
      }
    }
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });

  testWidgets('flowing CJK wrap reserves the painted multiline height', (tester) async {
    final settings = SettingsStore()..verbatim = true;
    const text = '世界不再 你依然在站台';
    await tester.pumpWidget(ChangeNotifierProvider.value(value: settings,
      child: MaterialApp(home: Scaffold(body: Center(child: SizedBox(width: 210,
        child: DefaultTextStyle.merge(maxLines: 1, child: KumoneImmersiveLyricLine(
          line: const LyricLine(startMs: 0, text: text,
            words: [LyricWord(text, 0, 4000)]),
          current: true, settings: settings, playbackMs: 1000))))))));
    final transparent = find.byWidgetPredicate((w) => w is Text &&
      w.data == text && w.style?.color == Colors.transparent);
    final paint = find.ancestor(of: transparent, matching: find.byType(CustomPaint)).first;
    final widget = tester.widget<Text>(transparent);
    final measure = TextPainter(text: TextSpan(text: text, style: widget.style),
      textDirection: TextDirection.ltr, textScaler: TextScaler.noScaling)
      ..layout(maxWidth: tester.getSize(paint).width);
    expect(measure.computeLineMetrics().length, greaterThan(1));
    expect(tester.getSize(paint).height, closeTo(measure.height, .01));
    measure.dispose();
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    settings.dispose();
  });

  testWidgets('top frost fades continuously without a heavy scrim and keeps its full extent',
      (tester) async {
    tester.view.padding = const FakeViewPadding(top: 28);
    tester.view.devicePixelRatio = 1;
    addTearDown(tester.view.resetPadding);
    addTearDown(tester.view.resetDevicePixelRatio);
    for (final brightness in Brightness.values) {
      for (final categories in [false, true]) {
        await tester.pumpWidget(MaterialApp(
          theme: ThemeData(brightness: brightness),
          home: KumoneTopBlurScrollScope(child: Scaffold(body: CustomScrollView(slivers: [
            KumoneGlassSliverAppBar(
              title: const Text('精选'),
              bottom: categories ? const PreferredSize(
                preferredSize: Size.fromHeight(54),
                child: SizedBox(height: 54)) : null,
            ),
            const SliverToBoxAdapter(child: SizedBox(height: 1200)),
          ]))),
        ));
        final finder = find.byType(LiquidGlassScrollEdge);
        final edge = tester.widget<LiquidGlassScrollEdge>(finder);
        expect(edge.blur, 0);
        expect(edge.color.a, 0);
        expect(edge.style, LiquidGlassScrollEdgeStyle.soft);
        expect(edge.blurCurve.transform(.25), greaterThan(0));
        expect(edge.blurCurve.transform(.5), closeTo(.5, .001));
        expect(edge.blurCurve.transform(.8), greaterThan(.8));
        expect(edge.blurCurve.transform(1), 1);
        expect(edge.curve.transform(.5), closeTo(edge.blurCurve.transform(.5), .001));
        expect(tester.getTopLeft(finder).dy, 0);
        expect(tester.getSize(finder).height,
            kToolbarHeight + 28 + (categories ? 54 : 0));
        tester.state<ScrollableState>(find.byType(Scrollable).first).position.jumpTo(180);
        await tester.pumpAndSettle();
        expect(tester.getSize(finder).height,
            kToolbarHeight + 28 + (categories ? 54 : 0));
        await tester.pumpWidget(const SizedBox());
      }
    }
  });

  testWidgets(
      'selected category uses neutral glass not a blue outline or check',
      (tester) async {
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: Center(
      child: GlassCategoryChip(label: '专辑', selected: true, onTap: () {}),
    ))));
    expect(find.byIcon(Icons.check), findsNothing);
    final context = tester.element(find.text('专辑'));
    expect(tester.widget<Text>(find.text('专辑')).style!.color,
        Theme.of(context).colorScheme.onSurface);
    expect(tester.takeException(), isNull);
  });

  testWidgets('expanded panel waits one second then drags without selecting',
      (tester) async {
    double? saved;
    bool? left;
    int? selected;
    await tester.pumpWidget(MaterialApp(
        home: Scaffold(
            body: KumoneGlassSideNavigation(
      selectedIndex: 0,
      onChanged: (i) => selected = i,
      onExpand: () {},
      expandedPosition: .5,
      onPositionChanged: (p, l) {
        saved = p;
        left = l;
      },
      labels: const ['推荐', '精选', '搜索', '我的'],
      icons: const [Icons.home, Icons.grid_view, Icons.search, Icons.person],
    ))));
    expect(find.byType(LiquidGlassMotionPill), findsOneWidget);
    final tab = find.byKey(const ValueKey('floating-tab-1'));
    final origin = tester.getCenter(tab);
    final gesture = await tester.startGesture(origin);
    await tester.pump(const Duration(milliseconds: 990));
    expect(saved, null);
    await tester.pump(const Duration(milliseconds: 20));
    await gesture.moveBy(const Offset(-650, -120));
    await tester.pump();
    expect(tester.getCenter(tab).dy, lessThan(origin.dy));
    await gesture.up();
    await tester.pumpAndSettle();
    expect(saved, lessThan(.5));
    expect(left, true);
    expect(selected, null);
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
  });
}
