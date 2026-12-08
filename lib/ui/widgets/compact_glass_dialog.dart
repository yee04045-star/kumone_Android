import 'package:flutter/material.dart';
import 'package:provider/provider.dart';
import '../../core/storage/settings_store.dart';
import 'liquid_surface.dart';

class KumoneCompactGlassDialog extends StatelessWidget {
  const KumoneCompactGlassDialog({super.key, required this.children});
  final List<Widget> children;

  @override
  Widget build(BuildContext context) {
    final settings = context.watch<SettingsStore>();
    return Dialog(
      backgroundColor: Colors.transparent,
      elevation: 0,
      insetPadding: const EdgeInsets.symmetric(horizontal: 24, vertical: 24),
      child: ConstrainedBox(
        constraints: const BoxConstraints(maxWidth: 340),
        child: KumoneLiquidSurface(
          radius: 24,
          interactive: false,
          blur: settings.songMenuBlur,
          backingOpacity: settings.menuBackingOpacity,
          padding: const EdgeInsets.all(24),
          child: Column(mainAxisSize: MainAxisSize.min, children: children),
        ),
      ),
    );
  }
}
