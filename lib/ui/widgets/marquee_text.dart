import 'metadata_scroll_sync.dart';
import 'dart:async';
import 'scroll_text_edges.dart';
import 'package:flutter/material.dart';

// Single copy, edge-clipped marquee. No animation/timer when the text fits.
class MarqueeText extends StatefulWidget {
  final String text;
  final String syncKey;
  final TextStyle? style;
  final TextAlign textAlign;
  final double pixelsPerSecond;
  final bool scrollEnabled;
  final Duration startPause;
  final double? playbackProgress;
  final int? playbackDurationMs;
  final bool playbackRunning;
  const MarqueeText(this.text,
      {super.key, this.syncKey = 'title', this.style, this.textAlign = TextAlign.start, this.pixelsPerSecond = 28,
      this.scrollEnabled = true, this.playbackProgress, this.playbackDurationMs, this.playbackRunning = false, this.startPause = const Duration(seconds: 3)});
  @override
  State<MarqueeText> createState() => _MarqueeTextState();
}

class _MarqueeTextState extends State<MarqueeText>
    with SingleTickerProviderStateMixin {
  late final AnimationController _controller = AnimationController(vsync: this);
  final Stopwatch _playbackClock = Stopwatch();
  @override
  void didUpdateWidget(MarqueeText oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.playbackProgress != widget.playbackProgress ||
        oldWidget.text != widget.text || oldWidget.playbackRunning != widget.playbackRunning) {
      _playbackClock.reset();
    }
  }
  double? get _liveProgress {
    final progress = widget.playbackProgress;
    if (progress == null) return null;
    final duration = widget.playbackDurationMs;
    return (progress + (widget.playbackRunning && duration != null && duration > 0
      ? _playbackClock.elapsedMilliseconds / duration : 0)).clamp(0.0, 1.0);
  }
  Timer? _pause;
  String _signature = '';
  int _generation = 0;

  void _configure(String signature, double distance, double travelDistance) {
    if (_signature == signature) return;
    _signature = signature;
    final generation = ++_generation;
    _pause?.cancel();
    _controller.stop();
    _controller.value = 0;
    if (distance <= 0) { _playbackClock.stop(); return; }
    if (widget.playbackProgress != null) {
      if (widget.playbackRunning && widget.playbackDurationMs != null) {
        _playbackClock.start();
        _controller.duration = const Duration(seconds: 1);
        _controller.repeat();
      } else { _playbackClock.stop(); }
      return;
    }
    void cycle() {
      _pause = Timer(widget.startPause, () async {
        if (!mounted || generation != _generation) return;
        _controller.duration =
            Duration(milliseconds: (travelDistance / (widget.pixelsPerSecond * .75) * 1000).round());
        await _controller.forward(from: 0).orCancel.catchError((Object _) {});
        if (!mounted || generation != _generation) return;
        _pause = Timer(const Duration(seconds: 2), () async {
          if (!mounted || generation != _generation) return;
          await _controller.reverse(from: 1).orCancel.catchError((Object _) {});
          if (!mounted || generation != _generation) return;
          cycle();
        });
      });
    }

    cycle();
  }

  @override
  Widget build(BuildContext context) =>
      LayoutBuilder(builder: (context, constraints) {
        final style = DefaultTextStyle.of(context).style.merge(widget.style);
        final direction = Directionality.of(context);
        final painter = TextPainter(
            text: TextSpan(text: widget.text, style: style),
            textDirection: direction,
            textScaler: MediaQuery.textScalerOf(context),
            maxLines: 1)
          ..layout();
        final width = painter.width;
        final height = painter.height;
        painter.dispose();
        final reduce = !widget.scrollEnabled || MediaQuery.disableAnimationsOf(context) ||
            !TickerMode.valuesOf(context).enabled;
        final distance = constraints.hasBoundedWidth && !reduce
            ? (width - constraints.maxWidth).clamp(0.0, double.infinity)
            : 0.0;
        final timing = MetadataScrollSync.of(context);
        final travel = timing == null ? distance : timing.distance.clamp(distance, double.infinity);
        // Configure after layout, without marking widgets dirty during build.
        final signature =
            '${widget.text}|$style|${constraints.maxWidth}|$reduce|$direction|$travel|${widget.playbackRunning}|${widget.playbackDurationMs}';
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted) {
            timing?.report(widget.syncKey, distance);
            _configure(signature, distance, travel);
          }
        });
        if (distance <= 0) {
          return SizedBox(width: constraints.hasBoundedWidth ? constraints.maxWidth : null,
            child: Text(widget.text, style: style, maxLines: 1,
              overflow: TextOverflow.ellipsis, textAlign: widget.textAlign));
        }

        return Semantics(
            label: widget.text,
            child: ExcludeSemantics(
                child: ClipRect(
              child: SizedBox(
                  height: height,
                  child: AnimatedBuilder(
                    animation: _controller,
                    child: Text(widget.text, style: style, maxLines: 1, softWrap: false),
                    builder: (_, textChild) {
                      final progress = _liveProgress ?? Curves.easeInOutSine.transform(_controller.value);
                      return ScrollTextEdges(
                      left: (distance * progress / 14).clamp(0.0, 1.0),
                      right: (distance * (1 - progress) / 14).clamp(0.0, 1.0),
                      child: OverflowBox(
                      alignment: Alignment.centerLeft,
                      minWidth: width,
                      maxWidth: width,
                      child: Transform.translate(
                          offset: Offset(-distance * progress, 0),
                          child: RepaintBoundary(child: textChild!)),
                    ));
                    }, 
                  )),
            )));
      });
  @override
  void dispose() {
    ++_generation;
    _pause?.cancel();
    _playbackClock.stop();
    _controller.dispose();
    super.dispose();
  }
}
