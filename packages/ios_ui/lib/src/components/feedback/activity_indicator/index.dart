import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../../app/index.dart';

/// 不确定耗时的进度指示器。两套预设都使用八段逐级淡出的短线。
class CupertinoActivityIndicator extends StatefulWidget {
  /// 停止动画时保留当前帧和布局尺寸。
  const CupertinoActivityIndicator({super.key, this.radius = 10, this.color, this.animating = true, this.semanticLabel})
    : progress = null,
      assert(radius > 0 && radius < double.infinity);

  /// 按下拉进度逐段显露，不启动时钟。到达阈值后可换回默认的旋转状态。
  const CupertinoActivityIndicator.partiallyRevealed({
    super.key,
    this.radius = 10,
    this.color,
    double this.progress = 1,
    this.semanticLabel,
  }) : animating = false,
       assert(progress >= 0 && progress <= 1),
       assert(radius > 0 && radius < double.infinity);

  /// 0 到 1 对应显露的刻度比例。普通加载指示器为 null。
  final double? progress;

  /// 外接圆半径，单位为逻辑像素。
  final double radius;

  /// 最亮一段的颜色，默认跟随明暗外观。
  final Color? color;

  /// 是否运转。系统要求减少动态效果时自动暂停。
  final bool animating;

  /// 任务的本地化读屏描述；旁边已有进度文字时可省略。
  final String? semanticLabel;

  @override
  State<CupertinoActivityIndicator> createState() => _ActivityState();
}

class _ActivityState extends State<CupertinoActivityIndicator> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(vsync: this, duration: const .new(milliseconds: 800));

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _sync();
  }

  @override
  void didUpdateWidget(CupertinoActivityIndicator oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.animating != oldWidget.animating) _sync();
  }

  /// 只在运转时请求帧；停止后不需要靠透明动画维持占位。
  void _sync() {
    final running = widget.animating && MediaQuery.maybeDisableAnimationsOf(context) != true;
    if (running == _clock.isAnimating) return;
    if (running) {
      _clock.repeat();
    } else {
      _clock.stop();
    }
  }

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    CupertinoComponents.of(context);
    final color = widget.color ?? Color(Div.of(context).isDark ? 0xffababaf : 0xff737378);
    return Div(
      semantics: widget.semanticLabel == null ? null : .new(label: widget.semanticLabel),
      child: CustomPaint(size: .square(widget.radius * 2), painter: _Ticks(_clock, color, widget.progress)),
    );
  }
}

/// 时钟只驱动绘制，按整段轮换亮度，不逐帧重建周围的控件。
class _Ticks extends CustomPainter {
  _Ticks(this.clock, this.color, this.progress) : super(repaint: clock);

  final AnimationController clock;
  final Color color;
  final double? progress;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final brush = Paint()
      ..strokeWidth = radius * .21
      ..strokeCap = .round;
    canvas.save();
    canvas.translate(size.width / 2, size.height / 2);
    if (progress == null) canvas.rotate((clock.value * 8).floor() * math.pi / 4);
    final count = ((progress ?? 1) * 8).ceil();
    for (var i = 0; i < count; i++) {
      brush.color = progress == null ? color.withValues(alpha: color.a * (1 - i * .11)) : color;
      canvas.drawLine(.new(0, -radius * .48), .new(0, -radius * .88), brush);
      canvas.rotate(-math.pi / 4);
    }
    canvas.restore();
  }

  @override
  bool shouldRepaint(_Ticks oldDelegate) =>
      oldDelegate.color != color || oldDelegate.clock != clock || oldDelegate.progress != progress;
}
