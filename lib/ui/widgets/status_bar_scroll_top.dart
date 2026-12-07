import 'package:flutter/gestures.dart';
import 'package:flutter/material.dart';

// Observe only events delivered by Android; never place a hit-test overlay
// above the OS status bar or request accessibility/overlay permissions.
class StatusBarScrollTop extends StatefulWidget {
  final bool enabled;
  final VoidCallback onDoubleTap;
  final Widget child;
  const StatusBarScrollTop({super.key, required this.enabled,
    required this.onDoubleTap, required this.child});
  @override State<StatusBarScrollTop> createState() => _StatusBarScrollTopState();
}
class _StatusBarScrollTopState extends State<StatusBarScrollTop> {
  Offset? down, lastTap;
  Duration? downTime, lastTime;
  int? pointer;
  @override void initState() {
    super.initState();
    GestureBinding.instance.pointerRouter.addGlobalRoute(event);
  }
  void event(PointerEvent event) {
    if (!mounted || !widget.enabled) { reset(); return; }
    final top = MediaQuery.viewPaddingOf(context).top;
    if (event is PointerDownEvent) {
      if (event.position.dy < 0 || event.position.dy >= top || pointer != null) {
        reset(); return;
      }
      pointer = event.pointer; down = event.position; downTime = event.timeStamp;
    } else if (event.pointer == pointer && event is PointerMoveEvent) {
      if ((event.position - down!).distance > 18) reset();
    } else if (event.pointer == pointer && event is PointerUpEvent) {
      final valid = down != null && (event.position - down!).distance <= 18 &&
        event.timeStamp - downTime! < const Duration(milliseconds: 250);
      pointer = null; down = null;
      if (!valid) { reset(); return; }
      if (lastTime != null && event.timeStamp - lastTime! <= const Duration(milliseconds: 350) &&
          (event.position - lastTap!).distance <= 40) {
        reset(); widget.onDoubleTap();
      } else { lastTime = event.timeStamp; lastTap = event.position; }
    } else if (event is PointerCancelEvent) { reset(); }
  }
  void reset() { pointer = null; down = null; downTime = null; lastTap = null; lastTime = null; }
  @override void didUpdateWidget(StatusBarScrollTop oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (oldWidget.enabled != widget.enabled) reset();
  }
  @override Widget build(BuildContext context) => widget.child;
  @override void dispose() {
    GestureBinding.instance.pointerRouter.removeGlobalRoute(event);
    super.dispose();
  }
}

void scrollVisibleRouteToTop(PageRoute<dynamic>? route) {
  if (route == null || !route.isCurrent) return;
  for (final position in _positionsBelowTop(route)) {
    _animateToTop(position);
  }
}

class TabReselection {
  final _returning = <Route<dynamic>>{};

  void handle(NavigatorState navigator, PageRoute<dynamic> route, {
    required bool atRoot,
    required bool scrollChildPage,
  }) {
    if (!route.isCurrent) return;
    if (!atRoot && (!scrollChildPage || _returning.contains(route))) {
      navigator.popUntil((route) => route.isFirst);
      return;
    }
    if (_returning.contains(route)) return;
    final positions = _positionsBelowTop(route);
    if (positions.isEmpty) {
      if (!atRoot) navigator.popUntil((route) => route.isFirst);
      return;
    }
    _returning.add(route);
    Future.wait(positions.map(_animateToTop))
        .whenComplete(() => _returning.remove(route));
  }
}

Future<void> _animateToTop(ScrollPosition position) => position.animateTo(
      position.minScrollExtent,
      duration: const Duration(milliseconds: 380),
      curve: Curves.easeOutCubic,
    );

Set<ScrollPosition> _positionsBelowTop(PageRoute<dynamic> route) {
  final positions = <ScrollPosition>{};
  final subtree = route.subtreeContext;
  if (subtree == null || !subtree.mounted ||
      const ['/now-playing', '/wallpaper-crop'].contains(route.settings.name)) {
    return positions;
  }
  void visit(Element element) {
    if (element.widget is Offstage && (element.widget as Offstage).offstage) return;
    if (element is StatefulElement && element.state is NestedScrollViewState) {
      final nested = element.state as NestedScrollViewState;
      final outer = nested.outerController;
      final inner = nested.innerController;
      final scrolled = [...outer.positions, ...inner.positions].any((position) =>
          position.hasContentDimensions &&
          position.pixels > position.minScrollExtent);
      if (scrolled && outer.hasClients) positions.add(outer.position);
      // A nested position animates the entire coordinator. Starting another
      // animation on its inner position cancels/replaces the first one.
      return;
    }
    if (element is StatefulElement && element.state is ScrollableState) {
      final position = (element.state as ScrollableState).position;
      if (axisDirectionToAxis(position.axisDirection) == Axis.vertical &&
          position.hasContentDimensions && position.pixels > position.minScrollExtent) {
        positions.add(position);
      }
    }
    element.visitChildren(visit);
  }
  subtree.visitChildElements(visit);
  return positions;
}
