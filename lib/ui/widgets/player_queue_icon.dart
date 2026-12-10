import 'package:flutter/cupertino.dart';
import 'package:flutter/widget_previews.dart';

// Use the Cupertino list.bullet glyph, not an independently drawn lookalike.
// cupertino_icons is a single-weight font; w700 requests engine-synthesized
// bold. It is not a separately licensed SF Symbols Bold asset.
class PlayerQueueIcon extends StatelessWidget {
  const PlayerQueueIcon({super.key, required this.size, required this.color});
  final double size;
  final Color color;

  @override
  Widget build(BuildContext context) {
    const glyph = CupertinoIcons.list_bullet;
    return SizedBox.square(dimension: size, child: Center(child: ExcludeSemantics(
      child: RichText(textDirection: TextDirection.ltr, textScaler: TextScaler.noScaling,
        text: TextSpan(text: String.fromCharCode(glyph.codePoint),
          style: TextStyle(fontFamily: glyph.fontFamily,
            package: glyph.fontPackage, fontSize: size,
            fontWeight: FontWeight.w700, height: 1, color: color))))));
  }
}

@Preview(name: 'Cupertino list.bullet · bold', size: Size(80, 60))
Widget playerQueueIconPreview() => const ColoredBox(
  color: Color(0xFF25383D),
  child: Center(child: PlayerQueueIcon(size: 24, color: Color(0xFFFFFFFF))),
);
