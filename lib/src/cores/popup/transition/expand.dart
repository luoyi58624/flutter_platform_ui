part of 'index.dart';

class _Expand extends ElPopupTransition {
  const _Expand({
    super.duration = const Duration(milliseconds: 225),
    super.reverseDuration = const Duration(milliseconds: 125),
    this.begin,
  }) : assert(begin == null || (begin >= 0 && begin <= 1));

  final double? begin;

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) =>
      _ExpandFrame(transition: this, animation: animation, child: child);

  @override
  Widget buildContent(BuildContext context, Animation<double> animation, Widget child) => HookBuilder(
    builder: (context) {
      final geometry = ElPopup.watch(context)?.geometry;
      final timing = switch (this) {
        final PopupLayoutTiming measured => measured.timings(
          geometry?.panelRect.size ?? Size.zero,
          MediaQuery.of(context),
        ),
        _ => null,
      };
      final reduced = timing != null && MediaQuery.disableAnimationsOf(context);
      // 独立驱动整块内容，让淡入在面板展开后继续。
      final opacity = useAnimationController(
        duration: (timing?.enter ?? duration) * 2,
        reverseDuration: (timing?.leave ?? reverseDuration) * 2,
      );
      final closing = animation.status == AnimationStatus.reverse || animation.isDismissed;
      useEffect(() {
        if (reduced) {
          opacity.value = 1;
        } else if (closing) {
          opacity.animateBack(0, curve: const _ContentCurve(0, .2));
        } else {
          opacity.animateTo(1, curve: const _ContentCurve(.33, 1));
        }
        return null;
      }, [closing, reduced, timing != null && geometry != null]);
      return FadeTransition(opacity: opacity, alwaysIncludeSemantics: true, child: child);
    },
  );

  (Alignment, Offset) anchor(BuildContext context, ElPopupGeometry? geometry) {
    final panel = geometry?.panelRect ?? Rect.zero;
    final anchor = geometry?.anchorRect ?? Rect.zero;
    // 实际原点已考虑翻转和边界避让。外侧补齐间距，覆盖时从目标中心移至面板中心。
    final overlap = geometry?.direction == null || ElPopup.of(context).widget.overlapTarget;
    final origin = overlap ? Alignment.center : geometry!.origin;
    final pivot = origin.withinRect(panel);
    final target = overlap
        ? anchor.center
        : Offset(pivot.dx.clamp(anchor.left, anchor.right), pivot.dy.clamp(anchor.top, anchor.bottom));
    return (origin, target - pivot);
  }

  Size startScale(ElPopupGeometry? geometry) {
    final horizontal = switch (geometry?.direction) {
      AxisDirection.left || AxisDirection.right => true,
      _ => false,
    };
    final target = geometry?.anchorRect.size ?? Size.zero;
    final panel = geometry?.panelRect.size ?? Size.zero;
    final initial =
        begin ??
        (panel.isEmpty
            ? 0.0
            : (horizontal ? target.width / panel.width : target.height / panel.height).clamp(0.0, 1.0));
    return horizontal ? Size(initial, 1) : Size(1, initial);
  }
}

class _ExpandFrame extends HookWidget {
  const _ExpandFrame({required this.transition, required this.animation, required this.child});

  final _Expand transition;
  final Animation<double> animation;
  final Widget child;

  @override
  Widget build(BuildContext context) {
    final progress = useCurvedAnimation(
      parent: animation,
      curve: const Cubic(0, 0, .2, 1),
      reverseCurve: const Cubic(0, 0, .6, 1),
    );
    final geometry = ElPopup.watch(context)?.geometry;
    final reduced = transition is PopupLayoutTiming && MediaQuery.disableAnimationsOf(context);
    final start = transition.startScale(geometry);
    final (origin, delta) = transition.anchor(context, geometry);
    final remaining = reduced ? 0.0 : 1 - progress.value;
    return IgnorePointer(
      ignoring: transition is PopupLayoutTiming ? !animation.isCompleted : progress.value < .9,
      child: Opacity(
        opacity: progress.value,
        child: Transform.translate(
          offset: delta * remaining,
          child: Transform.scale(
            alignment: origin,
            scaleX: 1 - (1 - start.width) * remaining,
            scaleY: 1 - (1 - start.height) * remaining,
            child: child,
          ),
        ),
      ),
    );
  }
}

/// 关键帧作用在缓动后的进度上：进入时先保持透明，退出时先隐藏文字。
class _ContentCurve extends Curve {
  const _ContentCurve(this.begin, this.end);

  final double begin;
  final double end;

  @override
  double transformInternal(double t) => ((Curves.fastOutSlowIn.transform(t) - begin) / (end - begin)).clamp(0.0, 1.0);
}
