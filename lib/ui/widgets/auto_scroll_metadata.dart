import 'metadata_scroll_sync.dart';
import 'dart:async';
import 'scroll_text_edges.dart';
import 'package:flutter/material.dart';

// Keeps artist/album links individually tappable while scrolling their row.
class AutoScrollMetadata extends StatefulWidget {
  final Widget child;
  final Object identity;
  final bool centered;
  const AutoScrollMetadata(
      {super.key, required this.child, required this.identity,
      this.centered = false});
  @override
  State<AutoScrollMetadata> createState() => _AutoScrollMetadataState();
}

class _AutoScrollMetadataState extends State<AutoScrollMetadata> {
  final _scroll = ScrollController();
  Timer? _timer;
  int _epoch = 0;
  bool _enabled = false;
  double _travel = 0;
  void _start() {
    final epoch = ++_epoch;
    _timer?.cancel();
    _timer = Timer(const Duration(seconds: 3), () async {
      if (!mounted || epoch != _epoch || !_scroll.hasClients || !_enabled) {
        return;
      }
      final distance = _scroll.position.maxScrollExtent;
      if (distance <= 1) return;
      await _scroll.animateTo(distance,
          duration: Duration(milliseconds: ((_travel > distance ? _travel : distance) / (28 * .75) * 1000).round()),
          curve: Curves.easeInOutSine);
      if (!mounted || epoch != _epoch) return;
      _timer = Timer(const Duration(seconds: 2), () async {
        if (!mounted || epoch != _epoch || !_scroll.hasClients || !_enabled) return;
        await _scroll.animateTo(0,
          duration: Duration(milliseconds: ((_travel > distance ? _travel : distance) / (28 * .75) * 1000).round()),
          curve: Curves.easeInOutSine);
        if (!mounted || epoch != _epoch || !_enabled) return;
        _start();
      });
    });
  }

  @override
  void didUpdateWidget(covariant AutoScrollMetadata oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.identity != widget.identity) {
      ++_epoch;
      _timer?.cancel();
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _scroll.hasClients) {
          _scroll.jumpTo(0);
          if (_enabled) _start();
        }
      });
    }
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    final enabled = !MediaQuery.disableAnimationsOf(context) &&
        TickerMode.valuesOf(context).enabled;
    if (_enabled == enabled) return;
    _enabled = enabled;
    if (enabled) {
      _start();
    } else {
      ++_epoch;
      _timer?.cancel();
      if (_scroll.hasClients) _scroll.jumpTo(_scroll.offset);
    }
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final timing = MetadataScrollSync.of(context);
        final travel = timing?.distance ?? 0;
        if (_travel != travel) {
          _travel = travel;
          WidgetsBinding.instance.addPostFrameCallback((_) {
            if (mounted && _enabled) _start();
          });
        }
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _scroll.hasClients) {
            timing?.report('subtitle', _scroll.position.maxScrollExtent);
          }
        });
        return SizedBox(
          width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
          child: AnimatedBuilder(animation: _scroll,
            builder: (context, child) {
              final position = _scroll.hasClients ? _scroll.position : null;
              final offset = position?.hasContentDimensions == true ? position!.pixels : 0.0;
              final remaining = position?.hasContentDimensions == true
                  ? position!.maxScrollExtent - offset : 0.0;
              return ScrollTextEdges(left: (offset / 14).clamp(0.0, 1.0),
                right: (remaining / 14).clamp(0.0, 1.0), child: child!);
            },
            child: SingleChildScrollView(
            controller: _scroll,
            scrollDirection: Axis.horizontal,
            physics: const BouncingScrollPhysics(),
            child: widget.centered && constraints.hasBoundedWidth
                ? ConstrainedBox(
                    constraints: BoxConstraints(minWidth: constraints.maxWidth),
                    child: Row(mainAxisSize: MainAxisSize.min,
                      mainAxisAlignment: MainAxisAlignment.center,
                      children: [widget.child]))
                : widget.child,
          )), 
        );
      });
  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() {});
    });
  }

  @override
  void dispose() {
    ++_epoch;
    _timer?.cancel();
    _scroll.dispose();
    super.dispose();
  }
}
