import 'dart:math' as math;

import 'package:flutter/widgets.dart';

import 'skin.dart';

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
  final bool showGrid = true,
  final int phase = 0,
  final int divisions = 10,
  final String? semanticLabel,
  final String? semanticValue,
}) extends StatelessWidget {
  this : assert(maximum > 0 && maximum < double.infinity), assert(divisions > 0 && divisions <= 120);

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final contrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final monitor = darkGrid && !contrast;
    final ink = contrast ? skin.ink : color ?? (monitor ? const Color(0xff00ff00) : skin.accent);
    return Semantics(
      label: semanticLabel,
      value: semanticValue ?? (samples.isNotEmpty && samples.last.isFinite ? samples.last.toStringAsFixed(1) : '—'),
      child: RepaintBoundary(
        child: CustomPaint(
          size: const Size(160, 80),
          painter: _HistoryPainter(
            primary: samples,
            secondary: secondary,
            maximum: maximum,
            ink: ink,
            second: contrast
                ? skin.ink
                : secondaryColor ?? (monitor ? const Color(0xff3091ff) : Color.lerp(ink, skin.ink, .24)!),
            paper: monitor ? const Color(0xff000000) : skin.paper,
            monitor: monitor,
            dark: skin.dark,
            showGrid: showGrid,
            phase: phase,
            divisions: divisions,
            contrast: contrast,
          ),
        ),
      ),
    );
  }
}

class _HistoryPainter extends CustomPainter {
  _HistoryPainter({
    required this.primary,
    required this.secondary,
    required this.maximum,
    required this.ink,
    required this.second,
    required this.paper,
    required this.monitor,
    required this.dark,
    required this.showGrid,
    required this.phase,
    required this.divisions,
    required this.contrast,
  });
  final List<double> primary;
  final List<double>? secondary;
  final double maximum;
  final Color ink, second, paper;
  final bool dark, showGrid, contrast, monitor;
  final int phase, divisions;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    canvas.save();
    canvas.clipRect(Offset.zero & size);
    canvas.drawColor(paper, BlendMode.srcOver);
    final rect = (Offset.zero & size).deflate(.5);
    if (!rect.isEmpty) {
      final steps = math.max(1, math.max(primary.length, secondary?.length ?? 0) - 1);
      if (showGrid) {
        final lines = Paint()
          ..color = monitor ? const Color(0xff006600) : Color.lerp(paper, ink, dark ? .31 : .20)!
          ..strokeWidth = 1
          ..isAntiAlias = false;
        final dx = rect.width / divisions;
        for (var i = 1; i <= divisions; i++) {
          final x = (rect.left + i * dx - (phase % steps) * rect.width / steps % dx).floor() + .5;
          canvas.drawLine(Offset(x, rect.top), Offset(x, rect.bottom), lines);
        }
        final count = math.min(divisions, math.max(1, (rect.height / 10).floor()));
        for (var i = 1; i < count; i++) {
          final y = (rect.top + rect.height * i / count).floor() + .5;
          canvas.drawLine(Offset(rect.left, y), Offset(rect.right, y), lines);
        }
      }
      _plot(canvas, rect, primary, steps, ink, filled: true);
      if (secondary case final values?) _plot(canvas, rect, values, steps, second, filled: false);
      canvas.drawRect(
        rect,
        Paint()
          ..color = monitor ? const Color(0xff888888) : ink
          ..style = PaintingStyle.stroke
          ..strokeWidth = 1
          ..isAntiAlias = false,
      );
    }
    canvas.restore();
  }

  void _plot(Canvas canvas, Rect rect, List<double> values, int steps, Color color, {required bool filled}) {
    final pen = Paint()
      ..color = color
      ..style = PaintingStyle.stroke
      ..strokeJoin = StrokeJoin.round
      ..strokeWidth = contrast || monitor && !filled
          ? 2
          : monitor
          ? .9
          : 1.15;
    final area = Paint()
      ..color = color.withValues(
        alpha: monitor
            ? .36
            : dark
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
        canvas.drawCircle(Offset(end, previousY), 1.5, Paint()..color = color);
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
      previousY = rect.bottom - rect.height * (value / maximum).clamp(0.0, 1.0);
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
  bool shouldRepaint(_HistoryPainter oldDelegate) =>
      primary != oldDelegate.primary ||
      secondary != oldDelegate.secondary ||
      maximum != oldDelegate.maximum ||
      ink != oldDelegate.ink ||
      second != oldDelegate.second ||
      paper != oldDelegate.paper ||
      monitor != oldDelegate.monitor ||
      dark != oldDelegate.dark ||
      showGrid != oldDelegate.showGrid ||
      phase != oldDelegate.phase ||
      divisions != oldDelegate.divisions ||
      contrast != oldDelegate.contrast;
}
