import 'dart:math' as math;
import 'dart:typed_data';
import 'package:flutter/material.dart';

/// Coverage-ranked RGB clusters. Neutral pixels cannot rotate a color's hue.
class ArtworkPalette {
  final Color primary;
  final Color secondary;
  final List<Color> representatives;
  const ArtworkPalette(this.primary, this.secondary, this.representatives);

  static ArtworkPalette extract(Uint8List rgba, int width, int height) {
    const fallback = ArtworkPalette(Color(0xFF292933), Color(0xFF17171F), []);
    if (width <= 0 || height <= 0 || rgba.length < width * height * 4) {
      return fallback;
    }
    final bins = <int, List<Color>>{};
    var total = 0;
    for (var i = 0; i < width * height * 4; i += 4) {
      if (rgba[i + 3] < 128) continue;
      final color = Color.fromARGB(255, rgba[i], rgba[i + 1], rgba[i + 2]);
      final hsv = HSVColor.fromColor(color);
      total++;
      // Keep dark colors, but exclude near-black pixels with unstable hue.
      if (hsv.value < .07) continue;
      final key = (rgba[i] ~/ 32) * 64 + (rgba[i + 1] ~/ 32) * 8 + rgba[i + 2] ~/ 32;
      (bins[key] ??= []).add(color);
    }
    if (bins.isEmpty) return fallback;
    final clusters = bins.values.map((pixels) {
      final n = pixels.length;
      final color = Color.from(alpha: 1,
        red: pixels.fold<double>(0, (s, c) => s + c.r) / n,
        green: pixels.fold<double>(0, (s, c) => s + c.g) / n,
        blue: pixels.fold<double>(0, (s, c) => s + c.b) / n);
      final hsv = HSVColor.fromColor(color);
      // A broad coherent color wins over scattered skin/grey shades, while
      // a tiny saturated logo cannot beat the cover's actual coverage.
      final score = n * (.35 + .65 * hsv.saturation) * (.45 + .55 * hsv.value);
      return (color: color, count: n, score: score);
    }).toList()..sort((a, b) => b.score.compareTo(a.score));
    final selected = <Color>[];
    for (final cluster in clusters) {
      if (cluster.count < math.max(2, total * .02)) continue;
      final hsv = HSVColor.fromColor(cluster.color);
      if (selected.any((color) {
        final other = HSVColor.fromColor(color);
        final hue = (hsv.hue - other.hue).abs();
        return (hsv.saturation < .12 && other.saturation < .12) ||
          (math.min(hue, 360 - hue) < 28 &&
            (hsv.saturation - other.saturation).abs() < .3);
      })) { continue; }
      selected.add(cluster.color);
      if (selected.length == 4) break;
    }
    if (selected.isEmpty) selected.add(clusters.first.color);
    Color backdrop(Color color, double valueScale) {
      final hsv = HSVColor.fromColor(color);
      // Preserve hue, including blues/cyans and dark reds. Darken proportionally
      // rather than clipping every vivid cover to the same grey brightness.
      return hsv.withSaturation(hsv.saturation * .9)
        .withValue((hsv.value * valueScale).clamp(.12, .66)).toColor();
    }
    return ArtworkPalette(backdrop(selected.first, .64),
      backdrop(selected.first, .30),
      List.unmodifiable(selected.map((color) => backdrop(color, .76))));
  }
}
