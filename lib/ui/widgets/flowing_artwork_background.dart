import 'dart:typed_data';
import 'dart:ui' as ui;
import 'package:flutter/foundation.dart' show listEquals;
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Low-frequency artwork-colored motion, isolated from lyrics and controls.
class FlowingArtworkBackground extends StatefulWidget {
  final Color primary, secondary;
  final String cacheKey;
  final List<Color> representatives;
  final List<Color> meshColors;
  const FlowingArtworkBackground({super.key, required this.primary, required this.secondary, this.representatives = const [], this.cacheKey = '', this.meshColors = const []});
  @override
  State<FlowingArtworkBackground> createState() => _FlowingArtworkBackgroundState();
}
class _FlowingArtworkBackgroundState extends State<FlowingArtworkBackground>
    with TickerProviderStateMixin, WidgetsBindingObserver {
  static final _phases = <String, double>{};
  bool _foreground = true;
  void savePhase() {
    _phases[widget.cacheKey] = motion.value;
    if (_phases.length > 64) _phases.remove(_phases.keys.first);
  }
  void syncMotion() {
    if (_foreground && TickerMode.valuesOf(context).enabled) {
      if (!motion.isAnimating) motion.repeat();
    } else { motion.stop(); savePhase(); }
  }
  @override
  void initState() {
    super.initState();
    motion.value = _phases[widget.cacheKey] ?? 0;
    WidgetsBinding.instance.addObserver(this);
  }
  @override
  void didChangeDependencies() { super.didChangeDependencies(); syncMotion(); }
  @override
  void didChangeAppLifecycleState(AppLifecycleState state) {
    _foreground = state == AppLifecycleState.resumed;
    if (mounted) syncMotion();
  }
  late final motion = AnimationController(vsync: this,
    duration: const Duration(seconds: 32));
  late final transition = AnimationController(vsync: this,
    duration: const Duration(milliseconds: 800), value: 1);
  late ColorTween primary = ColorTween(begin: widget.primary, end: widget.primary);
  late ColorTween secondary = ColorTween(begin: widget.secondary, end: widget.secondary);
  Color current(ColorTween tween) => tween.transform(
    Curves.easeInOut.transform(transition.value))!;
  List<Color> palette(FlowingArtworkBackground source) =>
      source.representatives.isEmpty ? [source.primary, source.secondary] : source.representatives;
  late List<ColorTween> blobs = [for (final color in palette(widget)) ColorTween(begin: color, end: color)];
  late List<ColorTween> mesh = [for (final c in widget.meshColors) ColorTween(begin: c, end: c)];
  @override
  void didUpdateWidget(covariant FlowingArtworkBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.primary == widget.primary && oldWidget.secondary == widget.secondary &&
        listEquals(oldWidget.representatives, widget.representatives) &&
        listEquals(oldWidget.meshColors, widget.meshColors)) { return; }
    final oldMesh = mesh.map(current).toList();
    mesh = List.generate(widget.meshColors.length, (i) => ColorTween(
      begin: oldMesh.length == widget.meshColors.length ? oldMesh[i] : current(primary),
      end: widget.meshColors[i]));
    final targets = palette(widget);
    final previous = blobs.map(current).toList();
    blobs = List.generate(targets.length, (i) => ColorTween(
      begin: previous[i % previous.length], end: targets[i]));
    final fromPrimary = current(primary), fromSecondary = current(secondary);
    primary = ColorTween(begin: fromPrimary, end: widget.primary);
    secondary = ColorTween(begin: fromSecondary, end: widget.secondary);
    transition.forward(from: 0);
  }
  @override
  void dispose() {
    savePhase();
    WidgetsBinding.instance.removeObserver(this);
    motion.dispose(); transition.dispose(); super.dispose();
  }
  @override
  Widget build(BuildContext context) => RepaintBoundary(child: CustomPaint(
    painter: _FlowPainter(motion, transition, primary, secondary, blobs, mesh),
    child: const SizedBox.expand()));
}
class _FlowPainter extends CustomPainter {
  final Animation<double> motion;
  final Animation<double> transition;
  final ColorTween primaryTween, secondaryTween;
  final List<ColorTween> blobs;
  final List<ColorTween> mesh;
  _FlowPainter(this.motion, this.transition, this.primaryTween, this.secondaryTween, this.blobs, this.mesh)
      : super(repaint: Listenable.merge([motion, transition]));
  @override
  void paint(Canvas canvas, Size size) {
    final blend = Curves.easeInOut.transform(transition.value);
    final secondary = secondaryTween.transform(blend)!;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = secondary);
    final t = motion.value * math.pi * 2;
    if (mesh.length == 81) {
      final positions = <Offset>[];
      final colors = <Color>[];
      final samples = [for (final color in mesh) color.transform(blend)!];
      final indices = <int>[];
      final angle = .42 * math.sin(t);
      final cosAngle = math.cos(angle), sinAngle = math.sin(angle);
      final sampleX = .10 * (1 - math.cos(t));
      final sampleY = -.10 * math.sin(t);
      // Overscan keeps moving edges outside the viewport. Integer frequencies
      // ensure that the 32-second animation loop has no discontinuity.
      for (var y = 0; y <= 8; y++) {
        for (var x = 0; x <= 8; x++) {
          final u = x / 8, v = y / 8;
          // Broad drift carries entire color regions across the viewport.
          // Taper local distortion at boundaries to keep the mesh covered.
          final envelope = math.sin(u * math.pi) * math.sin(v * math.pi);
          // Keep the main local wave in phase with the drift at the center.
          final dx = .13 * math.sin(t) + envelope *
              (.075 * math.sin(t + (v - .5) * math.pi) +
                  .025 * math.sin(2 * t - u * math.pi * 2));
          final dy = .13 * math.cos(t) + envelope *
              (.075 * math.cos(t - (u - .5) * math.pi) +
                  .025 * math.sin(2 * t + v * math.pi * 2));
          positions.add(Offset(size.width * (-.28 + 1.56 * u + dx),
            size.height * (-.28 + 1.56 * v + dy)));
          // Drift through the existing color field without re-decoding artwork.
          final a = u - .5, b = v - .5;
          colors.add(_sampleMesh(samples,
              .5 + a * cosAngle - b * sinAngle + sampleX,
              .5 + a * sinAngle + b * cosAngle + sampleY));
          if (x < 8 && y < 8) {
            final a = y * 9 + x;
            indices.addAll([a, a + 1, a + 9, a + 1, a + 10, a + 9]);
          }
        }
      }
      canvas.save();
      canvas.clipRect(rect);
      final vertices = ui.Vertices(ui.VertexMode.triangles, positions,
        colors: colors, indices: indices);
      canvas.drawVertices(vertices, BlendMode.srcOver, Paint());
      vertices.dispose();
      canvas.restore();
      canvas.drawRect(rect, Paint()..shader = const LinearGradient(
        begin: Alignment.topCenter, end: Alignment.bottomCenter,
        colors: [Color(0x10000000), Color(0x55000000)]).createShader(rect));
      return;
    }
    final colors = blobs.map((tween) => tween.transform(blend)!).toList();
    for (var i = 0; i < colors.length; i++) {
      final phase = t + i * math.pi * 2 / colors.length;
      final center = Offset(size.width * (.5 + .38 * math.cos(phase)),
        size.height * (.5 + .38 * math.sin(phase * (i == 1 ? -1 : 1))));
      final radius = size.longestSide * .8;
      canvas.drawRect(rect, Paint()..shader = RadialGradient(
        colors: [colors[i].withValues(alpha: .72), colors[i].withValues(alpha: 0)])
        .createShader(Rect.fromCircle(center: center, radius: radius)));
    }
    canvas.drawRect(rect, Paint()..shader = const LinearGradient(
      begin: Alignment.topCenter, end: Alignment.bottomCenter,
      colors: [Colors.transparent, Color(0x55000000)]).createShader(rect));
  }
  static Color _sampleMesh(List<Color> samples, double u, double v) {
    // Mirror at the edges rather than leaving gaps or pinning a flat band.
    double gridCoordinate(double value) => (1 - ((value % 2) - 1).abs()) * 8;
    final x = gridCoordinate(u), y = gridCoordinate(v);
    final x0 = x.floor(), y0 = y.floor();
    final x1 = math.min(x0 + 1, 8), y1 = math.min(y0 + 1, 8);
    final top = Color.lerp(samples[y0 * 9 + x0], samples[y0 * 9 + x1], x - x0);
    final bottom = Color.lerp(samples[y1 * 9 + x0], samples[y1 * 9 + x1], x - x0);
    return Color.lerp(top, bottom, y - y0)!;
  }

  @override
  bool shouldRepaint(_FlowPainter old) => primaryTween != old.primaryTween || secondaryTween != old.secondaryTween || blobs != old.blobs || mesh != old.mesh;
}

/// Spatially blurred cover samples, independent from the static palette.
/// This is an original CPU sampler, not a port of AMLL source code.
List<Color> sampleArtworkMesh(Uint8List rgba, int width, int height) {
  if (width <= 0 || height <= 0 || rgba.length < width * height * 4) return const [];
  final result = <Color>[];
  final sigma = math.max(width, height) * .16;
  for (var gy = 0; gy < 9; gy++) {
    for (var gx = 0; gx < 9; gx++) {
      final cx = gx * (width - 1) / 8, cy = gy * (height - 1) / 8;
      var red = 0.0, green = 0.0, blue = 0.0, total = 0.0;
      for (var y = 0; y < height; y++) {
        for (var x = 0; x < width; x++) {
          final i = (y * width + x) * 4;
          final pixel = HSVColor.fromColor(Color.fromARGB(255, rgba[i], rgba[i+1], rgba[i+2]));
          final chromaWeight = .22 + .78 * pixel.saturation;
          final weight = chromaWeight * math.exp(-((x-cx)*(x-cx)+(y-cy)*(y-cy)) /
            (2*sigma*sigma)) * rgba[i+3] / 255;
          red += rgba[i]*weight; green += rgba[i+1]*weight;
          blue += rgba[i+2]*weight; total += weight;
        }
      }
      if (total <= 0) { result.add(const Color(0xFF292933)); continue; }
      final hsv = HSVColor.fromColor(Color.fromARGB(255,
        (red/total).round(), (green/total).round(), (blue/total).round()));
      // Retain local hue; moderate chroma recovery compensates for blur mixing.
      result.add(hsv.withSaturation((hsv.saturation * 1.25).clamp(0.0, .92))
        .withValue((hsv.value * .72).clamp(.06, .72)).toColor());
    }
  }
  return List.unmodifiable(result);
}
