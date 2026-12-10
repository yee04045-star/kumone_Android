import 'package:flutter/material.dart';
import 'package:flutter/cupertino.dart';
import 'package:kumone_flutter/ui/widgets/player_queue_icon.dart';
import 'package:audio_service/audio_service.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:provider/provider.dart';
import 'package:shared_preferences_platform_interface/shared_preferences_async_platform_interface.dart';
import 'package:shared_preferences_platform_interface/in_memory_shared_preferences_async.dart';
import 'package:kumone_flutter/core/models/models.dart';
import 'package:kumone_flutter/core/models/lyrics.dart';
import 'package:kumone_flutter/core/player/player_controller.dart';
import 'package:kumone_flutter/core/storage/account_store.dart';
import 'package:kumone_flutter/core/storage/settings_store.dart';
import 'package:kumone_flutter/ui/pages/now_playing_page.dart';
import 'package:kumone_flutter/ui/widgets/common.dart';

const track = Track(id: 1, name: 'Song', artists: [ArtistRef(id: 1, name: 'Artist')],
  album: AlbumRef(id: 1, name: 'Album'), durationMs: 180000);
class TestPlayer extends ChangeNotifier implements PlayerController {
  Duration? lastSeek;
  @override Future<void> seek(Duration target) async { lastSeek = target; playbackPosition = target; }
  @override Track get currentTrack => track;
  Duration playbackPosition = Duration.zero;
  @override Duration get position => playbackPosition;
  @override Duration get duration => const Duration(minutes: 3);
  @override double get volume => .5;
  @override bool get isPlaying => false;
  @override bool get shuffle => false;
  @override AudioServiceRepeatMode get repeatMode => AudioServiceRepeatMode.none;
  @override IconData get playbackModeIcon => Icons.repeat;
  @override String get playbackModeLabel => '顺序播放';
  @override dynamic noSuchMethod(Invocation invocation) => super.noSuchMethod(invocation);
}
void main() {
  setUp(() => SharedPreferencesAsyncPlatform.instance = InMemorySharedPreferencesAsync.empty());
  testWidgets('cover artwork tracks intermediate animation size in both directions', (tester) async {
    final player = TestPlayer();
    final settings = SettingsStore();
    final account = AccountStore();
    var lyricsVisible = false;
    late StateSetter update;
    await tester.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider.value(value: settings),
      ChangeNotifierProvider.value(value: account),
      ChangeNotifierProvider<PlayerController>.value(value: player),
    ], child: MaterialApp(home: Scaffold(body: StatefulBuilder(builder: (context, setState) {
      update = setState;
      return kumonePlayerPortraitForTest(track: track, player: player,
        showLyrics: lyricsVisible);
    })))));
    await tester.pumpAndSettle();
    double coverSize() => tester.widget<Artwork>(find.byType(Artwork).first).size;
    final large = coverSize();
    expect(large, greaterThan(62));
    update(() => lyricsVisible = true);
    await tester.pump();
    expect(coverSize(), closeTo(large, .01));
    await tester.pump(const Duration(milliseconds: 210));
    expect(coverSize(), greaterThan(62));
    expect(coverSize(), lessThan(large));
    await tester.pumpAndSettle();
    expect(coverSize(), closeTo(62, .01));
    update(() => lyricsVisible = false);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 210));
    expect(coverSize(), greaterThan(62));
    expect(coverSize(), lessThan(large));
    await tester.pumpAndSettle();
    expect(coverSize(), closeTo(large, .01));
    await tester.pumpWidget(const SizedBox());
    player.dispose(); settings.dispose(); account.dispose();
  });
  testWidgets('preview first row stays top aligned for two and three rows', (tester) async {
    final player = TestPlayer();
    const lyrics = ParsedLyrics([
      LyricLine(startMs: 0, text: 'Line A'),
      LyricLine(startMs: 1000, text: 'Line B'),
      LyricLine(startMs: 2000, text: 'Line C'),
    ]);
    Future<void> show() => tester.pumpWidget(MultiProvider(providers: [
      ChangeNotifierProvider.value(value: SettingsStore()),
      ChangeNotifierProvider.value(value: AccountStore()),
      ChangeNotifierProvider<PlayerController>.value(value: player),
    ], child: MaterialApp(home: Scaffold(body: kumonePlayerPortraitForTest(
      track: track, player: player, lyrics: lyrics)))));
    await show();
    await tester.pump();
    final firstTop = tester.getTopLeft(find.descendant(of: find.byKey(const ValueKey('portrait-preview')), matching: find.text('Line A'))).dy;
    player.playbackPosition = const Duration(milliseconds: 1500);
    await show();
    await tester.pump();
    expect(tester.getTopLeft(find.descendant(of: find.byKey(const ValueKey('portrait-preview')), matching: find.text('Line A'))).dy, closeTo(firstTop, .01));
    expect(find.descendant(of: find.byKey(const ValueKey('portrait-preview')), matching: find.text('Line C')), findsOneWidget);
    await tester.pumpWidget(const SizedBox());
    player.dispose();
  });
  test('removed switches load enabled despite old saved off values', () async {
    final settings = SettingsStore();
    for (final key in ['ambient', 'freezeOutgoingPage', 'backgroundExtend',
      'landscapeDualPane', 'songMenuFocus']) {
      await settings.prefs.setBool(key, false);
    }
    await settings.prefs.setString('nowPlaying', 'vinyl');
    await settings.load();
    expect([settings.ambient, settings.freezeOutgoingPage, settings.backgroundExtend,
      settings.landscapeDualPane, settings.songMenuFocus], everyElement(isTrue));
    expect(settings.nowPlaying, NowPlayingMode.minimal);
  });
  for (final minimal in [false, true]) {
    testWidgets('portrait drag boundary minimal=$minimal preserves taps', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(393, 800);
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final player = TestPlayer();
      var dismissals = 0;
      await tester.pumpWidget(MultiProvider(providers: [
        ChangeNotifierProvider.value(value: SettingsStore()),
        ChangeNotifierProvider.value(value: AccountStore()),
        ChangeNotifierProvider<PlayerController>.value(value: player),
      ], child: MaterialApp(home: kumonePlayerDragDismissForTest(
        onDismiss: () => dismissals++, child: Scaffold(body: kumonePlayerPortraitForTest(
          track: track, player: player, minimal: minimal))))));
      final cover = tester.getRect(find.byType(Artwork).first);
      final heading = tester.getRect(find.byType(TrackActionMenu));
      final boundary = minimal ? heading.bottom + 10 : cover.bottom;
      await tester.dragFrom(Offset(15, boundary + 20), const Offset(0, 90));
      await tester.pumpAndSettle();
      expect(dismissals, 0);
      await tester.dragFrom(Offset(15, boundary - 20), const Offset(0, 90));
      await tester.pumpAndSettle();
      expect(dismissals, 1);
      await tester.tap(find.byIcon(Icons.more_horiz_rounded));
      await tester.pump(const Duration(milliseconds: 400));
      expect(find.text('下一首播放'), findsOneWidget);
      await tester.tapAt(const Offset(10, 780));
      await tester.pumpWidget(const SizedBox());
      player.dispose();
    });
  }
  testWidgets('queue uses the Cupertino glyph with bold typography', (tester) async {
    await tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr,
      child: PlayerQueueIcon(size: 24, color: Colors.white)));
    final span = tester.widget<RichText>(find.byType(RichText)).text as TextSpan;
    expect(span.text, String.fromCharCode(CupertinoIcons.list_bullet.codePoint));
    expect(span.style!.fontWeight, FontWeight.w700);
  });
  for (final minimal in [false, true]) {
    testWidgets('lyrics menu remains content-sized minimal=$minimal', (tester) async {
      await tester.binding.setSurfaceSize(const Size(393, 800));
      addTearDown(() => tester.binding.setSurfaceSize(null));
      final player = TestPlayer();
      await tester.pumpWidget(MultiProvider(providers: [
        ChangeNotifierProvider.value(value: SettingsStore()),
        ChangeNotifierProvider.value(value: AccountStore()),
        ChangeNotifierProvider<PlayerController>.value(value: player),
      ], child: MaterialApp(home: Scaffold(body: kumonePlayerPortraitForTest(
        track: track, player: player, minimal: minimal, showLyrics: true)))));
      final more = find.byIcon(Icons.more_horiz_rounded);
      final anchor = tester.getRect(more);
      await tester.tap(more);
      await tester.pump(const Duration(milliseconds: 400));
      final window = tester.getRect(find.byKey(const ValueKey('player-glass-menu-window')));
      expect(window.top, greaterThan(anchor.bottom));
      expect(window.height, lessThan(400));
      expect(window.bottom - tester.getRect(find.textContaining('Artist').last).bottom,
        lessThan(40));
      await tester.tapAt(const Offset(10, 780));
      await tester.pumpWidget(const SizedBox());
      player.dispose();
    });
  }
  test('lyric scale saves and restores up to 220 percent', () async {
    final settings = SettingsStore();
    settings.previewLyricFontScale(3);
    expect(settings.lyricFontScale, 2.2);
    await settings.saveLyricFontScale(2.2);
    final restored = SettingsStore();
    await restored.load();
    expect(restored.lyricFontScale, 2.2);
    settings.dispose(); restored.dispose();
  });
  test('minimal is the default but saved mode is respected', () async {
    final settings = SettingsStore();
    expect(settings.nowPlaying, NowPlayingMode.minimal);
    await settings.load();
    expect(settings.nowPlaying, NowPlayingMode.minimal);
    await settings.prefs.setString('nowPlaying', 'immersive');
    await settings.load();
    expect(settings.nowPlaying, NowPlayingMode.immersive);
    settings.dispose();
  });
  for (final size in [const Size(740, 280), const Size(1200, 800)]) {
    testWidgets('wide player $size switches the right panel and follows the more button', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = size;
      addTearDown(tester.view.resetPhysicalSize);
      addTearDown(tester.view.resetDevicePixelRatio);
      final player = TestPlayer();
      final account = AccountStore();
      final settings = SettingsStore();
      var showingQueue = false;
      await tester.pumpWidget(MultiProvider(providers: [
        ChangeNotifierProvider.value(value: settings),
        ChangeNotifierProvider.value(value: account),
        ChangeNotifierProvider<PlayerController>.value(value: player),
      ], child: MaterialApp(home: Scaffold(body: StatefulBuilder(builder: (context, update) =>
        kumonePlayerDualPaneForTest(track: track, player: player,
          queueSelected: showingQueue,
          onPanelChanged: (next) => update(() => showingQueue = next),
          lyrics: const Text('Lyrics pane'), queue: const Text('Queue pane')))))));
      expect(tester.takeException(), isNull);
      final queue = find.byType(PlayerQueueIcon);
      final lyricIcon = find.byIcon(CupertinoIcons.quote_bubble_fill);
      final compact = size.height < 560;
      if (compact) {
        expect(lyricIcon, findsNothing);
        final y = tester.getCenter(queue).dy;
        for (final icon in [CupertinoIcons.backward_fill, CupertinoIcons.play_fill,
          CupertinoIcons.forward_fill, Icons.repeat]) {
          expect(tester.getCenter(find.byIcon(icon)).dy, closeTo(y, .01));
        }
        expect(tester.getCenter(queue).dx,
          lessThan(tester.getCenter(find.byIcon(CupertinoIcons.backward_fill)).dx));
        expect(tester.getSize(find.byType(Slider)).width,
          greaterThan(tester.getSize(find.byType(Artwork)).width));
      } else {
        expect(tester.widget<Icon>(lyricIcon).color, const Color(0xFFFF5A66));
      }
      expect(tester.widget<PlayerQueueIcon>(queue).color, Colors.white);
      await tester.tap(queue);
      await tester.pump();
      expect(find.text('Queue pane'), findsOneWidget);
      if (!compact) expect(tester.widget<Icon>(lyricIcon).color, Colors.white);
      await tester.tap(compact ? queue : lyricIcon);
      await tester.pump();
      expect(find.text('Lyrics pane'), findsOneWidget);
      if (!compact) expect(tester.widget<Icon>(lyricIcon).color, const Color(0xFFFF5A66));
      final more = find.byIcon(Icons.more_horiz_rounded);
      final anchor = tester.getRect(more);
      await tester.tap(more);
      await tester.pump(const Duration(milliseconds: 300));
      final menu = tester.getRect(find.text('下一首播放'));
      expect(menu.left, greaterThan(anchor.right));
      final window = tester.getRect(find.byKey(const ValueKey('player-glass-menu-window')));
      expect(window.height, lessThan(400));
      expect(tester.takeException(), isNull);
      await tester.tapAt(Offset(size.width - 20, 20));
      await tester.pumpWidget(const SizedBox());
      player.dispose(); account.dispose(); settings.dispose();
    });
  }
  for (final size in [const Size(360, 640), const Size(393, 800), const Size(430, 920), const Size(820, 1180)]) {
    for (final minimal in [false, true]) {
      testWidgets('portrait $size minimal=$minimal fits with thumb-free sliders', (tester) async {
        tester.view.devicePixelRatio = 1;
        tester.view.physicalSize = size;
        addTearDown(tester.view.resetPhysicalSize);
        addTearDown(tester.view.resetDevicePixelRatio);
        final player = TestPlayer();
        var closed = false;
        await tester.pumpWidget(MultiProvider(providers: [
          ChangeNotifierProvider.value(value: SettingsStore()),
          ChangeNotifierProvider.value(value: AccountStore()),
          ChangeNotifierProvider<PlayerController>.value(value: player),
        ], child: MaterialApp(home: Scaffold(body: kumonePlayerPortraitForTest(
          track: track, player: player, minimal: minimal, onClose: () => closed = true)))));
        expect(tester.takeException(), isNull);
        expect(find.byType(Slider), findsNWidgets(2));
        for (final slider in tester.elementList(find.byType(Slider))) {
          expect(SliderTheme.of(slider).thumbShape, SliderComponentShape.noThumb);
        }
        if (size.width >= 600) {
          expect(tester.getSize(find.byType(Slider).first).width, closeTo(size.width * .72, 1));
          expect(tester.getSize(find.byType(Slider).last).width, greaterThan(440));
        }
        final timeline = find.byType(Slider).first;
        final rect = tester.getRect(timeline);
        final cover = tester.getRect(find.byType(Artwork).first);
        final title = tester.getRect(find.text('Song').first);
        if (minimal) {
          expect(cover.bottom, lessThan(title.top));
          expect(title.bottom, lessThan(rect.top));
        } else {
          expect(title.bottom, lessThan(cover.top));
        }
        expect(tester.getCenter(find.byType(PlayerQueueIcon)).dx - size.width / 2,
            closeTo((rect.width * .915).clamp(0, 320) / 3, 1));
        await tester.dragFrom(Offset(rect.left + 8, rect.center.dy),
            Offset(rect.width * .6, 0));
        await tester.pump();
        expect(player.lastSeek, isNotNull);
        expect(player.lastSeek!.inSeconds, greaterThan(60));
        final more = find.byIcon(Icons.more_horiz_rounded);
        final anchor = tester.getRect(more);
        await tester.tap(more);
        await tester.pump(const Duration(milliseconds: 400));
        final window = tester.getRect(find.byKey(const ValueKey('player-glass-menu-window')));
        expect(window.height, lessThan(400));
        if (minimal) {
          expect(window.bottom, lessThan(anchor.top));
        } else {
          expect(window.top, greaterThan(anchor.bottom));
        }
        await tester.tapAt(Offset(10, size.height - 20));
        await tester.pump();
        await tester.drag(find.bySemanticsLabel('下拉关闭播放页'), const Offset(0, 70));
        await tester.pump();
        expect(closed, true);
        await tester.pumpWidget(const SizedBox());
        player.dispose();
      });
    }
  }
}
