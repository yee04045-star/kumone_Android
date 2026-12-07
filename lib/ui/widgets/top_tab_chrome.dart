import 'package:flutter/material.dart';

import 'shell_chrome_transition.dart';

class KumoneTopTabChrome extends StatelessWidget {
  const KumoneTopTabChrome({super.key, required this.visible, required this.child});

  final bool visible;
  final Widget child;
  static const double _shadowPadding = 16;
  static const double _radius = 21;

  @override
  Widget build(BuildContext context) => KumoneShellChromeTransition(
        visible: visible,
        paintOverflow: const EdgeInsets.all(_shadowPadding),
        child: Stack(
          fit: StackFit.expand,
          clipBehavior: Clip.none,
          children: [
            const Positioned(
              left: -_shadowPadding,
              top: -_shadowPadding,
              right: -_shadowPadding,
              bottom: -_shadowPadding,
              child: IgnorePointer(
                child: CustomPaint(painter: _TopTabShadowPainter()),
              ),
            ),
            ClipRRect(
              borderRadius: BorderRadius.circular(_radius),
              child: child,
            ),
          ],
        ),
      );
}

class _TopTabShadowPainter extends CustomPainter {
  const _TopTabShadowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(KumoneTopTabChrome._shadowPadding);
    if (rect.isEmpty) return;
    final capsule = RRect.fromRectAndRadius(
      rect, const Radius.circular(KumoneTopTabChrome._radius),
    );
    final outside = Path()
      ..fillType = PathFillType.evenOdd
      ..addRect(Offset.zero & size)
      ..addRRect(capsule);
    canvas.save();
    canvas.clipPath(outside);
    canvas.drawRRect(
      capsule.shift(const Offset(0, 3)),
      Paint()
        ..color = const Color(0x1F000000)
        ..maskFilter = const MaskFilter.blur(BlurStyle.normal, 3.5),
    );
    canvas.restore();
  }

  @override
  bool shouldRepaint(covariant _TopTabShadowPainter oldDelegate) => false;
}
