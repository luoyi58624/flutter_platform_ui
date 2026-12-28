import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;

import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show Style;
import '../../div/index.dart' show Div;
import '../../div/style/theme_mode.dart' show ThemeModeProvider;
import '../scroll.dart' show Refresher, RefreshIndicatorStatus, RefreshSnapshot;

// ---- 官方 CupertinoSliverRefreshControl / CupertinoActivityIndicator 常量 ----

/// 指示器在露出间隙中央时允许松手刷新。
const double _kTriggerPullDistance = 60.0;

/// _defaultRefreshIndicatorExtent。
const double _kIndicatorExtent = 60.0;

/// _kActivityIndicatorRadius（refresh control 用的加大号半径）。
const double _kSpinnerRadius = 14.0;

/// _kActivityIndicatorMargin：指示器距露出间隙顶部的固定边距。
const double _kIndicatorMargin = 16.0;

/// iOS 13.2 提取的 tick 亮度尾迹（相对 activeTick 的 alpha 序列）；
/// 长度即刻度数（官方 8 根，非 12）。
const List<int> _kTickAlphas = <int>[47, 47, 47, 47, 72, 97, 122, 147];

/// 拉出期部分点亮 tick 的统一 alpha（_partiallyRevealedAlpha）。
const int _kPartialAlpha = 147;

/// iOS 13.2 提取的 tick 亮色。
const Color _kTickColor = Color(0xFF3C3C44);

/// iOS 风格下拉刷新，视觉对齐官方 CupertinoSliverRefreshControl。
///
/// 内容跟手让出间隙，指示器钉在间隙顶部 16 像素处：拉出期 8 根刻度逐根点亮并淡入，
/// 到达触发距离开始旋转，刷新中内容停靠在 60 像素间隙下方，完成后弹簧送回，指示器随间隙塌缩连续缩小。
///
/// 触发时机不跟随官方：官方拉到距离即刷新并震动，这里只在松手时触发，回拉到阈值内再松手不触发。
class IosRefresher extends Refresher {
  /// 创建独立的内容让位式刷新器，可通过 [show] 主动刷新。
  IosRefresher({this._triggerExtent, this.color})
    : assert(_triggerExtent == null || _triggerExtent > 0),
      super(movesContent: true);

  /// 刷新指示器的刻度颜色。
  final Color? color;

  @override
  double get triggerExtent => _triggerExtent ?? _kTriggerPullDistance;
  final double? _triggerExtent;

  @override
  double get refreshingExtent => _kIndicatorExtent;

  /// 默认保留 250 像素的拉伸空间，不随默认触发距离收紧；显式指定触发距离时按 2.5 倍计算。
  @override
  double get maxPullExtent => math.max(_triggerExtent == null ? 250.0 : 0.0, triggerExtent * 2.5);

  @override
  bool get hapticOnTrigger => true;

  @override
  Widget buildIndicator(BuildContext context, ValueListenable<RefreshSnapshot> snapshot) {
    return _RefreshIndicator(
      snapshot: snapshot,
      refreshingExtent: refreshingExtent,
      color: color ?? (ThemeModeProvider.isDark(context) ? const Color(0xffebebf5) : _kTickColor),
    );
  }
}

class _RefreshIndicator extends StatelessWidget {
  const _RefreshIndicator({required this.snapshot, required this.refreshingExtent, required this.color});

  final ValueListenable<RefreshSnapshot> snapshot;
  final double refreshingExtent;
  final Color color;

  @override
  Widget build(BuildContext context) => ValueListenableBuilder<RefreshSnapshot>(
    valueListenable: snapshot,
    builder: (_, value, _) => _buildIndicator(value),
  );

  Widget _buildIndicator(RefreshSnapshot snapshot) {
    final status = snapshot.status;
    if (status == null) {
      return const Div(style: Style(width: 0, height: 0));
    }

    const opacityCurve = Interval(0.0, 0.35, curve: Curves.easeInOut);
    final dragPhase = status == RefreshIndicatorStatus.drag || status == RefreshIndicatorStatus.canceled;
    final scale = status == RefreshIndicatorStatus.done
        ? (snapshot.pulledExtent / refreshingExtent).clamp(0.0, 1.0)
        : 1.0;
    const diameter = _kSpinnerRadius * 2;
    return IgnorePointer(
      child: Div(
        style: const .new(alignment: .topCenter),
        child: Div(
          style: .new(
            width: diameter,
            height: diameter,
            opacity: dragPhase ? opacityCurve.transform(snapshot.progress) : 1.0,
            // 指示器钉在间隙顶部固定边距，随间隙展开逐渐揭示。
            margin: const .only(top: _kIndicatorMargin),
            transform: scale == 1.0 ? null : .scale(scale, scale),
          ),
          child: _IosRefreshSpinner(
            progress: snapshot.progress,
            // 达到触发距离时开始旋转，收起期间继续旋转。
            spinning: !dragPhase,
            color: color,
          ),
        ),
      ),
    );
  }
}

/// iOS 放射状 spinner，复刻官方 CupertinoActivityIndicator：8 根圆头刻度，
/// 拉出期按进度逐根点亮，旋转时每秒一圈步进，亮度尾迹用 iOS 13.2 提取的 alpha 序列。
class _IosRefreshSpinner extends StatefulWidget {
  const _IosRefreshSpinner({required this.progress, required this.spinning, required this.color});

  final double progress;
  final bool spinning;
  final Color color;

  @override
  State<_IosRefreshSpinner> createState() => _IosRefreshSpinnerState();
}

class _IosRefreshSpinnerState extends State<_IosRefreshSpinner> with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: const Duration(seconds: 1));

  @override
  void initState() {
    super.initState();
    if (widget.spinning) _spin.repeat();
  }

  @override
  void didUpdateWidget(_IosRefreshSpinner oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.spinning == oldWidget.spinning) return;
    widget.spinning ? _spin.repeat() : _spin.stop();
  }

  @override
  void dispose() {
    _spin.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => AnimatedBuilder(
    animation: _spin,
    builder: (_, _) =>
        _IosSpinnerPaint(color: widget.color, progress: widget.progress, spinning: widget.spinning, phase: _spin.value),
  );
}

/// spinner 自绘节点。自持 RenderObject 而非 `CustomPaint`：一是包内零官方
/// widget 红线，二是 `CustomPaint` 无 child 时尺寸恒 `Size.zero`——宿主
/// `Div` 向子传的是**松约束**，spinner 曾因此完全不可见（直径量得 0）。
class _IosSpinnerPaint extends LeafRenderObjectWidget {
  const _IosSpinnerPaint({required this.color, required this.progress, required this.spinning, required this.phase});

  final Color color;
  final double progress;
  final bool spinning;
  final double phase;

  @override
  _RenderIosSpinner createRenderObject(BuildContext context) {
    return _RenderIosSpinner(color: color, progress: progress, spinning: spinning, phase: phase);
  }

  @override
  void updateRenderObject(BuildContext context, _RenderIosSpinner renderObject) {
    renderObject
      ..color = color
      ..progress = progress
      ..spinning = spinning
      ..phase = phase;
  }
}

class _RenderIosSpinner extends RenderBox {
  _RenderIosSpinner({required this._color, required this._progress, required this._spinning, required this._phase});

  Color _color;

  Color get color => _color;

  set color(Color value) {
    if (_color == value) return;
    _color = value;
    markNeedsPaint();
  }

  double _progress;

  double get progress => _progress;

  set progress(double value) {
    if (_progress == value) return;
    _progress = value;
    markNeedsPaint();
  }

  bool _spinning;

  bool get spinning => _spinning;

  set spinning(bool value) {
    if (_spinning == value) return;
    _spinning = value;
    markNeedsPaint();
  }

  double _phase;

  double get phase => _phase;

  set phase(double value) {
    if (_phase == value) return;
    _phase = value;
    markNeedsPaint();
  }

  /// 官方 radius 14 → 固有直径 28。宿主给松约束时自撑该尺寸，
  /// 给紧约束（或更小的上界）时收敛到约束内。
  static const double _intrinsicDiameter = _kSpinnerRadius * 2;

  @override
  double computeMinIntrinsicWidth(double height) => _intrinsicDiameter;

  @override
  double computeMaxIntrinsicWidth(double height) => _intrinsicDiameter;

  @override
  double computeMinIntrinsicHeight(double width) => _intrinsicDiameter;

  @override
  double computeMaxIntrinsicHeight(double width) => _intrinsicDiameter;

  @override
  Size computeDryLayout(BoxConstraints constraints) {
    return constraints.constrain(const Size(_intrinsicDiameter, _intrinsicDiameter));
  }

  @override
  void performLayout() {
    size = computeDryLayout(constraints);
  }

  @override
  bool hitTestSelf(Offset position) => false;

  @override
  void paint(PaintingContext context, Offset offset) {
    _paintSpinner(context.canvas, offset, size, color, progress, spinning, phase);
  }
}

/// 官方 CupertinoActivityIndicator 的刻度绘制口径。
void _paintSpinner(Canvas canvas, Offset offset, Size size, Color color, double progress, bool spinning, double phase) {
  final radius = size.shortestSide / 2;
  final tickCount = _kTickAlphas.length;
  final paint = Paint()
    // 官方 tick 几何（RRect 全圆角端等价圆头线段）：径向跨 r/3..r、
    // 宽 2·r/10；圆头线段端点内缩半宽。
    ..strokeWidth = radius * 0.2
    ..strokeCap = StrokeCap.round;
  final inner = radius / 3 + radius * 0.1;
  final outer = radius - radius * 0.1;
  final center = size.center(offset);
  // 官方 activeTick 步进（每 1/8 圈跳一格）。
  final activeTick = spinning ? (phase * tickCount).floor() : 0;
  final revealed = spinning ? tickCount.toDouble() : progress * tickCount;
  for (var i = 0; i < revealed && i < tickCount; i++) {
    final alpha = spinning ? _kTickAlphas[(i - activeTick) % tickCount] : _kPartialAlpha;
    paint.color = color.withAlpha(alpha);
    // 官方从竖直向上的 tick 起、顺时针排布。
    final angle = (i / tickCount) * 2 * math.pi - math.pi / 2;
    final dir = Offset(math.cos(angle), math.sin(angle));
    canvas.drawLine(center + dir * inner, center + dir * outer, paint);
  }
}
