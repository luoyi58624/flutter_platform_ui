part of 'index.dart';

/// 分段、页内标签和底部标签共用按压节奏。
const _liftTransition = <TransitionStyle>[.field(.transform, .new(milliseconds: 220), Curves.easeInOut)];

typedef _Jump = ({Rect from, Rect to, double drag});

extension on _Jump {
  /// 指尖微颤不中断起跳。真正拖动时逐渐消掉剩余行程，到拖动阈值就完全交给指针。
  /// 接管比例只增不减，反向移动也不会倒放起跳动画。
  _Jump? follow(Offset position) {
    final distance = (position - to.center).distance;
    if (distance <= kTouchSlop * .2) return this;
    final t = (distance / kTouchSlop - .2) / .8;
    if (t >= 1) return null;
    final fraction = t * t * (3 - 2 * t);
    return fraction <= drag ? this : (from: from, to: to, drag: fraction);
  }
}

/// 位移与玻璃的抬升分别承接速度。松手可以立即提交操作，无需等待镜面落地。
class _GlassMotion extends StatefulWidget {
  const _GlassMotion({required this.plate, required this.paint});

  final _Plate? plate;
  final Widget Function(_Plate, Rect, double) paint;

  @override
  State<_GlassMotion> createState() => _GlassMotionState();
}

class _GlassMotionState extends State<_GlassMotion> with TickerProviderStateMixin {
  // 按 SwiftUI spring(duration:bounce:) 的感知时长调节节奏，不按固定毫秒数截断弹簧。
  static final SpringDescription _slide = .withDurationAndBounce(duration: const .new(milliseconds: 500), bounce: .15);
  static final SpringDescription _surface = .withDurationAndBounce(duration: const .new(milliseconds: 360));
  late final _travel = AnimationController.unbounded(vsync: this, value: 1);
  late final _lift = AnimationController.unbounded(vsync: this);
  late final _motion = Listenable.merge([_travel, _lift]);
  _Plate? _shown;
  Rect? _from, _drawn;
  bool _jumping = false;

  @override
  void initState() {
    super.initState();
    _retarget(null);
  }

  @override
  void didUpdateWidget(_GlassMotion oldWidget) {
    super.didUpdateWidget(oldWidget);
    _retarget(oldWidget.plate);
  }

  /// 很短的轻点也要看见玻璃抬起。沿原弹簧升到一半就开始收回，不延迟点击回调。
  void _release() {
    if (_lift.value < .5) return;
    _lift.removeListener(_release);
    _lift.animateWith(_spring(_surface, _lift.value, 0, _lift.velocity));
  }

  /// 同一目标轻点松手不中断位移。反向连按时，将旧行程的速度换算到新行程，
  /// 而不是把进度清零后从静止重新出发。
  void _retarget(_Plate? previous) {
    final next = widget.plate;
    final pressed = next?.pressed == true;
    if (pressed != (previous?.pressed == true)) {
      if (pressed) {
        _lift.removeListener(_release);
        _lift.animateWith(_spring(_surface, _lift.value, 1, _lift.velocity));
      } else if (_lift.value < .5) {
        _lift.addListener(_release);
      } else {
        _release();
      }
    }
    // 工具栏没有常驻底板，退场时仍要在上一块玻璃上完成位移和收光。
    if (next == null) return;
    final last = _shown;
    _shown = next;
    // 第一帧就可能合并了手指微移，只有确认拖动接管才跳过位移弹簧。
    if (next.dragging && (next.jump == null || previous?.pressed == true)) {
      if (next.jump == null && _travel.isAnimating) _travel.value = 1;
      return;
    }
    if (last?.rect == next.rect && (last?.jump?.drag ?? 0) == (next.jump?.drag ?? 0)) return;
    final from = _drawn ?? next.jump?.from;
    if (from == null) return;
    final dx = next.rect.center.dx - from.center.dx;
    final speed = last != null && _from != null
        ? _travel.velocity * (last.rect.center.dx - _from!.center.dx) * (1 - (last.jump?.drag ?? 0))
        : 0.0;
    _from = from;
    _jumping = next.jump != null;
    _travel.animateWith(_spring(_slide, 0, 1, dx.abs() < 1 ? 0 : speed / dx));
  }

  SpringSimulation _spring(SpringDescription spring, double start, double end, double speed) =>
      .new(spring, start, end, speed, snapToEnd: true, tolerance: const .new(distance: .0008, velocity: .02));

  @override
  void dispose() {
    _travel.dispose();
    _lift.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _motion,
    builder: (_, _) {
      final plate = _shown;
      if (plate == null || widget.plate == null && !_lift.isAnimating && !_travel.isAnimating) {
        _drawn = null;
        _shown = null;
        return const SizedBox.shrink();
      }
      final target = plate.rect;
      final start = _from ?? target;
      final drag = plate.jump?.drag ?? 0;
      final travel = _travel.value + (1 - _travel.value) * drag;
      final progress = travel.clamp(0.0, 1.0);
      final dx = target.center.dx - start.center.dx;
      // 宽高不越界。轻点走一段浅弧，拖选松手只吸附，不再起跳。
      final arc = _jumping ? 4 * progress * (1 - progress) : 0.0;
      final rise = math.min(4.0, dx.abs() * .05) * arc;
      final rect = Rect.lerp(start, target, progress)!.shift(.new(dx * (travel - progress), -rise));
      _drawn = rect;
      return widget.paint(plate, rect, _lift.value);
    },
  );
}

extension on _SelectionState {
  /// 保留少量纵向弹性，离开整栏也不会让指示器远离轨道。
  double _drift(Offset position, Rect rect) =>
      (position.dy - rect.center.dy).clamp(-rect.height / 2, rect.height / 2) * .18;

  /// 只拉伸透明底板，不改变文字或热区。对称拉伸避免反向连按时镜面中心突然偏移。
  _Indicator _ios26(
    _Plate plate,
    Rect rect,
    Color rest,
    double lift, {
    required bool dark,
    required bool reduce,
    required bool contrast,
  }) {
    final glass = lift > .01 && !contrast;
    final scale = reduce ? 0.0 : lift;
    final lag = (plate.rect.center.dx - rect.center.dx).abs().clamp(0.0, 32.0) * (1 - scale.clamp(0, 1));
    final expansion = (4 + lag * .15) * scale;
    final shape = Rect.fromLTRB(
      rect.left - expansion,
      rect.top - 4 * scale,
      rect.right + expansion,
      rect.bottom + 4 * scale,
    );
    final tint = Color(dark ? 0x18ffffff : 0x28ffffff);
    return (
      rect: shape,
      style: .new(
        borderRadius: .circular(widget.skin.selectionRadius),
        opacity: _selected == null ? lift.clamp(0, 1) : null,
        bgColor: glass ? Color.lerp(rest, tint, lift.clamp(0, 1)) : rest,
        backdropFilter: glass ? glassFilter : null,
        gradient: glass ? GlassSurface.glow(plate.light, dark: dark, lift: lift) : null,
        boxShadow: glass ? GlassSurface.reflections : _restingShadow,
      ),
    );
  }
}
