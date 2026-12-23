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
  Widget buildContent(BuildContext context, Animation<double> animation, Widget child) =>
      _ExpandContent(transition: this, animation: animation, child: child);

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

class _ExpandContent extends StatefulWidget {
  const _ExpandContent({required this.transition, required this.animation, required this.child});

  final _Expand transition;
  final Animation<double> animation;
  final Widget child;

  @override
  State<_ExpandContent> createState() => _ExpandContentState();
}

class _ExpandContentState extends State<_ExpandContent> with SingleTickerProviderStateMixin {
  // 独立驱动整块内容，让淡入在面板展开后继续。
  late final _opacity = AnimationController(vsync: this);
  (bool, bool, bool)? _lastPhase;

  @override
  void dispose() {
    _opacity.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final geometry = ElPopup.watch(context)?.geometry;
    final transition = widget.transition;
    final timing = switch (transition) {
      final PopupLayoutTiming measured => measured.timings(
        geometry?.panelRect.size ?? Size.zero,
        MediaQuery.of(context),
      ),
      _ => null,
    };
    _opacity
      ..duration = (timing?.enter ?? transition.duration) * 2
      ..reverseDuration = (timing?.leave ?? transition.reverseDuration) * 2;
    final reduced = timing != null && MediaQuery.disableAnimationsOf(context);
    final closing = widget.animation.status == AnimationStatus.reverse || widget.animation.isDismissed;
    // 面板逐帧重建，仅在方向、减弱动画设置或测量状态变化时重新驱动。
    final phase = (closing, reduced, timing != null && geometry != null);
    if (phase != _lastPhase) {
      _lastPhase = phase;
      if (reduced) {
        _opacity.value = 1;
      } else if (closing) {
        _opacity.animateBack(0, curve: const _ContentCurve(0, .2));
      } else {
        _opacity.animateTo(1, curve: const _ContentCurve(.33, 1));
      }
    }
    return FadeTransition(opacity: _opacity, alwaysIncludeSemantics: true, child: widget.child);
  }
}

class _ExpandFrame extends StatefulWidget {
  const _ExpandFrame({required this.transition, required this.animation, required this.child});

  final _Expand transition;
  final Animation<double> animation;
  final Widget child;

  @override
  State<_ExpandFrame> createState() => _ExpandFrameState();
}

class _ExpandFrameState extends State<_ExpandFrame> {
  late CurvedAnimation progress = _createProgress();

  CurvedAnimation _createProgress() => CurvedAnimation(
    parent: widget.animation,
    curve: const Cubic(0, 0, .2, 1),
    reverseCurve: const Cubic(0, 0, .6, 1),
  );

  @override
  void didUpdateWidget(_ExpandFrame oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (!identical(oldWidget.animation, widget.animation)) {
      progress.dispose();
      progress = _createProgress();
    }
  }

  @override
  void dispose() {
    progress.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final transition = widget.transition;
    final animation = widget.animation;
    final geometry = ElPopup.watch(context)?.geometry;
    final reduced = transition is PopupLayoutTiming && MediaQuery.disableAnimationsOf(context);
    final start = transition.startScale(geometry);
    final (origin, delta) = transition.anchor(context, geometry);
    final remaining = reduced ? 0.0 : 1 - progress.value;
    final blocked = transition is PopupLayoutTiming ? !animation.isCompleted : progress.value < .9;
    final shift = delta * remaining;
    return ElView(
      style: ElStyle(
        pointerEvents: blocked ? .none : .auto,
        opacity: progress.value,
        transform: ElTransform.matrix(
          1 - (1 - start.width) * remaining,
          0,
          0,
          1 - (1 - start.height) * remaining,
          shift.dx,
          shift.dy,
          origin: origin,
        ),
      ),
      child: widget.child,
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
