import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

/// 等间隔历史图。新值从右侧进入，[samples] 和 [secondary] 必须按时间从旧到新传入快照。
///
/// 值按 [maximum] 归一化，越界值贴边，非有限值作为采样缺口。小图可以隐藏网格。
/// [phase] 是网格向左滚动的采样数；组件本身不启动计时器。
class const WinHistoryChart({
  super.key,
  required final List<double> samples,
  final List<double>? secondary,
  final double maximum = 100,
  final Color? color,
  final Color? secondaryColor,

  /// 使用经典资源监视器的黑底、绿色网格和实线辅助曲线。高对比度时仍遵从系统颜色。
  final bool darkGrid = false,
  final int phase = 0,

  /// 网格等分数，设为 0 时隐藏网格。
  final int divisions = 10,
  final String? semanticLabel,
  final String? semanticValue,
}) extends StatelessWidget {
  this : assert(maximum > 0 && maximum < double.infinity), assert(divisions >= 0 && divisions <= 120);

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final plot = _HistoryPainter(this, skin, skin.lineExtent(context));
    // 外框和网格以同一物理原点绘制。位置变化时只移动缓存的绘图区，不重画曲线。
    return Div(
      semantics: .new(
        label: semanticLabel,
        value: semanticValue ?? (samples.isNotEmpty && samples.last.isFinite ? samples.last.toStringAsFixed(1) : '—'),
      ),
      style: .new(
        options: skin.classic ? const .new(pixelSnap: true, physicalPixels: true, isAntiAlias: false) : null,
        bgColor: plot.paper,
        clipBehavior: .hardEdge,
        border: .all(borderColor: plot.monitor ? const .new(0xff888888) : plot.ink),
      ),
      child: RepaintBoundary(
        child: CustomPaint(size: const .new(160, 80), painter: plot),
      ),
    );
  }
}

/// 画布内的直线和外框使用同一物理线宽，曲线仍按逻辑线宽抗锯齿绘制。
class _HistoryPainter(final WinHistoryChart chart, final ControlSkin skin, final double pixel) extends CustomPainter {
  late final monitor = chart.darkGrid && !skin.contrast;
  late final paper = monitor ? const Color(0xff000000) : skin.paper;
  late final ink = skin.contrast ? skin.ink : chart.color ?? (monitor ? const Color(0xff00ff00) : skin.accent);
  late final second = skin.contrast
      ? skin.ink
      : chart.secondaryColor ?? (monitor ? const Color(0xff3091ff) : Color.lerp(ink, skin.ink, .24)!);
  late final steps = math.max(1, math.max(chart.samples.length, chart.secondary?.length ?? 0) - 1);

  // 按采样步数取余，隐藏或跨过整格时不重绘。
  int get _phaseStep => chart.phase % steps * chart.divisions % steps;

  @override
  void paint(Canvas canvas, Size size) {
    final rect = (Offset.zero & size).deflate(pixel / 2);
    if (rect.isEmpty) return;
    final divisions = chart.divisions;
    if (divisions > 0) {
      final lines = Paint()
        ..color = monitor ? const .new(0xff006600) : Color.lerp(paper, ink, skin.dark ? .31 : .20)!
        ..isAntiAlias = false;
      // 仅关闭抗锯齿不能保证 Windows 合成时不分摊到相邻像素。按物理列/行填满一格。
      double start(double center) => (center / pixel).floorToDouble() * pixel;
      final dx = rect.width / divisions;
      // 按采样步数取余，整格时右侧只画边框。不要先把网格线取整到逻辑像素。
      final phaseStep = _phaseStep;
      final shift = phaseStep * dx / steps;
      final columns = phaseStep == 0 ? divisions - 1 : divisions;
      for (var i = 1; i <= columns; i++) {
        final x = start(rect.left + i * dx - shift);
        canvas.drawRect(.fromLTWH(x, 0, pixel, size.height), lines);
      }
      final count = math.min(divisions, math.max(1, (rect.height / 10).floor()));
      for (var i = 1; i < count; i++) {
        final y = start(rect.top + rect.height * i / count);
        canvas.drawRect(.fromLTWH(0, y, size.width, pixel), lines);
      }
    }
    _plot(canvas, rect, chart.samples, ink, filled: true);
    if (chart.secondary case final values?) _plot(canvas, rect, values, second, filled: false);
  }

  void _plot(Canvas canvas, Rect rect, List<double> values, Color color, {required bool filled}) {
    if (values.isEmpty) return;
    final pen = Paint()
      ..color = color
      ..style = .stroke
      ..strokeJoin = .round
      ..strokeWidth = skin.contrast || monitor && !filled
          ? 2
          : monitor
          ? .9
          : 1.15;
    late final dot = Paint()..color = color;
    late final area = Paint()
      ..color = color.withValues(
        alpha: monitor
            ? .36
            : skin.dark
            ? .23
            : .115,
      );
    final path = Path();
    final dx = rect.width / steps;
    var start = 0.0, end = 0.0, previousY = 0.0;
    var points = 0;
    void flush() {
      if (points == 0) return;
      if (points == 1) {
        canvas.drawCircle(.new(end, previousY), 1.5, dot);
      } else if (filled) {
        canvas.drawPath(path, pen);
        path
          ..lineTo(end, rect.bottom)
          ..lineTo(start, rect.bottom)
          ..close();
        canvas.drawPath(path, area);
      } else if (monitor) {
        canvas.drawPath(path, pen);
      } else {
        // 次要序列采用短虚线，在高对比度模式下也能区分收发、读写两条线。
        for (final metric in path.computeMetrics()) {
          final length = metric.length;
          for (double d = 0; d < length; d += 6) {
            canvas.drawPath(metric.extractPath(d, math.min(d + 3.5, length)), pen);
          }
        }
      }
      path.reset();
      points = 0;
    }

    for (var i = 0; i < values.length; i++) {
      final value = values[i];
      if (!value.isFinite) {
        flush();
        continue;
      }
      end = rect.right - (values.length - 1 - i) * dx;
      previousY = rect.bottom - rect.height * (value / chart.maximum).clamp(0.0, 1.0);
      if (points++ == 0) {
        start = end;
        path.moveTo(end, previousY);
      } else {
        path.lineTo(end, previousY);
      }
    }
    flush();
  }

  @override
  bool shouldRepaint(_HistoryPainter old) =>
      pixel != old.pixel ||
      chart.samples != old.chart.samples ||
      chart.secondary != old.chart.secondary ||
      chart.maximum != old.chart.maximum ||
      chart.divisions != old.chart.divisions ||
      _phaseStep != old._phaseStep ||
      ink != old.ink ||
      (chart.secondary != null && second != old.second) ||
      paper != old.paper ||
      monitor != old.monitor ||
      skin.dark != old.skin.dark ||
      skin.contrast != old.skin.contrast;
}
