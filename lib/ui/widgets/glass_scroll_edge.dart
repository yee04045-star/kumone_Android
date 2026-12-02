import 'dart:ui' as ui;
import 'package:flutter/material.dart';

/// Edge treatment above glass, never a saveLayer around refractive children.
class GlassScrollEdge extends StatelessWidget {
  final bool enabled;
  final Widget child;
  const GlassScrollEdge({super.key, required this.enabled, required this.child});
  @override
  Widget build(BuildContext context) => Stack(children: [
    Positioned.fill(child: child),
    if (enabled) Positioned(right: 0, top: 0, bottom: 0, width: 20,
      child: IgnorePointer(child: ClipRect(child: Stack(fit: StackFit.expand, children: [
        ShaderMask(blendMode: BlendMode.dstIn,
          shaderCallback: (rect) => const LinearGradient(
            colors: [Colors.transparent, Colors.white]).createShader(rect),
          child: BackdropFilter(filter: ui.ImageFilter.blur(sigmaX: 1.2, sigmaY: 1.2),
            child: const SizedBox.expand())),
        DecoratedBox(decoration: BoxDecoration(gradient: LinearGradient(
          colors: [Theme.of(context).colorScheme.surface.withValues(alpha: 0),
            Theme.of(context).colorScheme.surface.withValues(alpha: .85)]))),
      ])))),
  ]);
}
