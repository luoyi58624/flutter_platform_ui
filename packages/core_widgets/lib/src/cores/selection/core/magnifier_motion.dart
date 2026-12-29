import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show TransitionStyle;
import 'transition.dart';

/// 两种文本宿主共用的位置跟随，在构建放大镜前统一采样与镜框的输入坐标。
class SelectionMagnifierMotion extends StatefulWidget {
  /// 首次显示直接落到目标，隐藏后重新开始一段跟随会话。
  const SelectionMagnifierMotion({
    super.key,
    required this.info,
    required this.builder,
    this.transition,
    this.duration = Duration.zero,
    this.curve = Curves.linear,
    this.trackHorizontal = false,
  });

  /// 最新的全局采样几何，为 null 时立即清除跟随状态。
  final MagnifierInfo? info;
  final TransitionStyle? transition;
  final Duration duration;
  final Curve curve;
  final bool trackHorizontal;

  /// 用同一帧的几何生成视觉与实际定位矩形。
  final Widget Function(BuildContext, MagnifierInfo?) builder;

  @override
  State<SelectionMagnifierMotion> createState() => _SelectionMagnifierMotionState();
}

class _SelectionMagnifierMotionState extends State<SelectionMagnifierMotion> with SingleTickerProviderStateMixin {
  late final AnimationController _animation;
  MagnifierInfo? _from, _target;

  Duration get _duration => widget.transition?.totalDuration ?? widget.duration;

  @override
  void initState() {
    super.initState();
    _target = widget.info;
    _animation = AnimationController(vsync: this, duration: widget.duration, value: 1);
  }

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _animation.duration = _duration;
  }

  @override
  void didUpdateWidget(SelectionMagnifierMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    _animation.duration = _duration;
    final next = widget.info, previous = _target;
    if (next == null || previous == null) {
      _from = null;
      _target = next;
      _animation
        ..stop()
        ..value = 1;
      return;
    }
    bool samePosition(Offset a, Offset b) => a.dy == b.dy && (!widget.trackHorizontal || a.dx == b.dx);
    final unchanged =
        samePosition(next.globalGesturePosition, previous.globalGesturePosition) &&
        samePosition(next.caretRect.topLeft, previous.caretRect.topLeft) &&
        samePosition(next.currentLineBoundaries.topLeft, previous.currentLineBoundaries.topLeft);
    if (unchanged) {
      // 行尺寸或视口变化即时生效，不打断仍在进行的位置动画。
      _target = next;
      return;
    }
    _from = _shownInfo;
    _target = next;
    _animation.forward(from: 0);
  }

  MagnifierInfo? get _shownInfo {
    final target = _target, from = _from;
    if (target == null || from == null || _animation.isCompleted) return target;
    final curve = widget.transition?.delayedCurve ?? widget.curve;
    final progress = curve.transform(_animation.value);
    Offset position(Offset a, Offset b) =>
        Offset(widget.trackHorizontal ? a.dx + (b.dx - a.dx) * progress : b.dx, a.dy + (b.dy - a.dy) * progress);
    Rect rect(Rect a, Rect b) => position(a.topLeft, b.topLeft) & b.size;
    return MagnifierInfo(
      globalGesturePosition: position(from.globalGesturePosition, target.globalGesturePosition),
      caretRect: rect(from.caretRect, target.caretRect),
      currentLineBoundaries: rect(from.currentLineBoundaries, target.currentLineBoundaries),
      fieldBounds: target.fieldBounds,
    );
  }

  @override
  void dispose() {
    _animation.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) =>
      AnimatedBuilder(animation: _animation, builder: (context, _) => widget.builder(context, _shownInfo));
}
