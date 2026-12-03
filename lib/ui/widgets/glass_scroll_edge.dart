import 'package:flutter/material.dart';

/// Edge treatment above glass, never a saveLayer around refractive children.
class GlassScrollEdge extends StatelessWidget {
  final bool enabled;
  final Widget child;
  const GlassScrollEdge({super.key, required this.enabled, required this.child});
  @override
  Widget build(BuildContext context) => enabled ? ShaderMask(
    blendMode: BlendMode.dstIn,
    shaderCallback: (rect) {
      final edge = (48 / rect.width).clamp(0.0, 1.0);
      return LinearGradient(stops: [0, 1 - edge, 1],
        colors: const [Colors.white, Colors.white, Colors.transparent]).createShader(rect);
    }, child: child) : child;
}
