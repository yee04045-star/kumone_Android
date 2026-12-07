import 'dart:ui' as ui;
import 'package:flutter/rendering.dart';
import 'package:flutter/material.dart';

/// Transparent edge fade; children must not use live backdrop refraction.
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

/// Masks only foreground artwork/text; the live glass remains outside this layer.
class GlassForegroundFade extends SingleChildRenderObjectWidget {
  final bool enabled;
  const GlassForegroundFade({super.key, required this.enabled, required super.child});
  @override
  RenderObject createRenderObject(BuildContext context) => _ForegroundFade(enabled);
  @override
  void updateRenderObject(BuildContext context, covariant RenderObject renderObject) {
    (renderObject as _ForegroundFade).enabled = enabled;
  }
}
class _ForegroundFade extends RenderProxyBox {
  _ForegroundFade(this._enabled);
  bool _enabled;
  set enabled(bool value) { if (_enabled != value) { _enabled = value; markNeedsPaint(); } }
  final LayerHandle<_ForegroundFadeLayer> _layer = LayerHandle<_ForegroundFadeLayer>();
  @override
  bool get alwaysNeedsCompositing => _enabled;
  @override
  void paint(PaintingContext context, Offset offset) {
    if (!_enabled) { super.paint(context, offset); return; }
    final layer = _layer.layer ??= _ForegroundFadeLayer();
    layer.ownerBox = this;
    layer.paintOffset = offset;
    context.pushLayer(layer, super.paint, offset);
  }
  @override
  void dispose() { _layer.layer?.ownerBox = null; _layer.layer = null; super.dispose(); }
}
class _ForegroundFadeLayer extends ContainerLayer {
  _ForegroundFade? ownerBox;
  Offset paintOffset = Offset.zero;
  @override
  bool get alwaysNeedsAddToScene => true;
  @override
  void addToScene(ui.SceneBuilder builder) {
    final box = ownerBox;
    if (box == null || !box.attached) return;
    final viewportObject = RenderAbstractViewport.maybeOf(box);
    final RenderBox? viewport = viewportObject is RenderBox ? viewportObject as RenderBox : null;
    if (viewport == null || !viewport.hasSize) { addChildrenToScene(builder); return; }
    final transform = box.getTransformTo(viewport);
    final inverse = Matrix4.tryInvert(transform);
    if (inverse == null) { addChildrenToScene(builder); return; }
    final bounds = MatrixUtils.transformRect(inverse, Offset.zero & viewport.size);
    final right = bounds.right;
    final width = 48 / transform.storage[0].abs().clamp(.001, double.infinity);
    final shader = const LinearGradient(colors: [Colors.white, Colors.transparent])
      .createShader(Rect.fromLTRB(right-width, 0, right, box.size.height));
    engineLayer = builder.pushShaderMask(shader, paintOffset & box.size, BlendMode.dstIn,
      oldLayer: engineLayer as ui.ShaderMaskEngineLayer?);
    addChildrenToScene(builder);
    builder.pop();
  }
}
