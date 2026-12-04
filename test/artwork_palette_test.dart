import 'dart:typed_data';
import 'package:flutter/material.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:kumone_flutter/ui/widgets/artwork_palette.dart';
import 'package:kumone_flutter/ui/widgets/flowing_artwork_background.dart';

void main() {
  test('mesh preserves cover color positions and has safe transparent fallback', () {
    final bytes = Uint8List(32 * 32 * 4);
    for (var y = 0; y < 32; y++) {
      for (var x = 0; x < 32; x++) {
        final i = (y * 32 + x) * 4;
        bytes[i] = x < 16 ? 240 : 20;
        bytes[i + 2] = x < 16 ? 20 : 240;
        bytes[i + 3] = 255;
      }
    }
    final mesh = sampleArtworkMesh(bytes, 32, 32);
    expect(mesh, hasLength(81));
    expect(mesh[36].r, greaterThan(mesh[36].b));
    expect(mesh[44].b, greaterThan(mesh[44].r));
    expect(sampleArtworkMesh(Uint8List(4), 1, 1).length, 81);
    expect(sampleArtworkMesh(Uint8List(0), 0, 0), isEmpty);
  });
  testWidgets('mesh background paints and releases its animation', (tester) async {
    await tester.pumpWidget(const Directionality(textDirection: TextDirection.ltr,
      child: FlowingArtworkBackground(primary: Colors.blue, secondary: Colors.black,
        meshColors: <Color>[Colors.blue, Colors.red])));
    await tester.pump(const Duration(milliseconds: 100));
    await tester.pumpWidget(Directionality(textDirection: TextDirection.ltr,
      child: FlowingArtworkBackground(primary: Colors.blue, secondary: Colors.black,
        meshColors: List.filled(81, Colors.blue))));
    await tester.pump(const Duration(milliseconds: 100));
    expect(tester.takeException(), isNull);
    await tester.pumpWidget(const SizedBox());
    expect(tester.takeException(), isNull);
  });
  ArtworkPalette palette(List<(Color, int)> regions) {
    final bytes = <int>[];
    for (final (color, count) in regions) {
      for (var i = 0; i < count; i++) {
        final argb = color.toARGB32();
        bytes.addAll([(argb >> 16) & 255, (argb >> 8) & 255, argb & 255, 255]);
      }
    }
    return ArtworkPalette.extract(Uint8List.fromList(bytes), bytes.length ~/ 4, 1);
  }
  test('cyan border is not averaged into skin-tone brown', () {
    final result = palette([(const Color(0xFF35B8EF), 40),
      (const Color(0xFF123047), 25), (const Color(0xFFE3D2B0), 20),
      (const Color(0xFFFFFFFF), 15)]);
    expect(HSVColor.fromColor(result.primary).hue, inInclusiveRange(185, 210));
    expect(HSVColor.fromColor(result.secondary).hue,
      closeTo(HSVColor.fromColor(result.primary).hue, 1));
  });
  test('dark cover keeps red and blue instead of becoming all grey', () {
    final result = palette([(Colors.black, 55), (const Color(0xFF9C1834), 20),
      (const Color(0xFF557CA3), 20), (Colors.grey, 5)]);
    final hues = result.representatives.map(HSVColor.fromColor).toList();
    expect(hues.any((c) => c.hue > 330 && c.saturation > .5), isTrue);
    expect(hues.any((c) => c.hue > 195 && c.hue < 225), isTrue);
  });
  test('tiny orange logo does not recolor a monochrome cover', () {
    final result = palette([(Colors.black, 60), (Colors.grey, 30),
      (Colors.white, 9), (Colors.orange, 1)]);
    expect(HSVColor.fromColor(result.primary).saturation, lessThan(.05));
  });
  test('empty input has a safe fallback', () {
    expect(ArtworkPalette.extract(Uint8List(0), 0, 0).representatives, isEmpty);
  });
}
