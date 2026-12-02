import 'package:flutter/foundation.dart' show listEquals;
import 'dart:math' as math;
import 'package:flutter/material.dart';

/// Low-frequency artwork-colored motion, isolated from lyrics and controls.
class FlowingArtworkBackground extends StatefulWidget {
  final Color primary, secondary;
  final String cacheKey;
  final List<Color> representatives;
  const FlowingArtworkBackground({super.key, required this.primary, required this.secondary, this.representatives = const [], this.cacheKey = ''});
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
  @override
  void didUpdateWidget(covariant FlowingArtworkBackground oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.primary == widget.primary && oldWidget.secondary == widget.secondary &&
        listEquals(oldWidget.representatives, widget.representatives)) { return; }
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
    painter: _FlowPainter(motion, transition, primary, secondary, blobs),
    child: const SizedBox.expand()));
}
class _FlowPainter extends CustomPainter {
  final Animation<double> motion;
  final Animation<double> transition;
  final ColorTween primaryTween, secondaryTween;
  final List<ColorTween> blobs;
  _FlowPainter(this.motion, this.transition, this.primaryTween, this.secondaryTween, this.blobs)
      : super(repaint: Listenable.merge([motion, transition]));
  @override
  void paint(Canvas canvas, Size size) {
    final blend = Curves.easeInOut.transform(transition.value);
    final secondary = secondaryTween.transform(blend)!;
    final rect = Offset.zero & size;
    canvas.drawRect(rect, Paint()..color = secondary);
    final t = motion.value * math.pi * 2;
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
  @override
  bool shouldRepaint(_FlowPainter old) => primaryTween != old.primaryTween || secondaryTween != old.secondaryTween || blobs != old.blobs;
}
