import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';

import 'skin.dart';

/// 文件复制与磁盘容量的进度条。进度是 0 到 1 的比例，null 为不定进度。
/// 确定进度不创建时钟；系统关闭动画时，不定进度也显示静态色块。
class const WinProgressBar({
  super.key,
  final double? value,
  final double height = 12,
  final Color? color,
  final Color? background,
  final bool outlined = true,
  final String? semanticLabel,
}) extends StatelessWidget {
  this : assert(value == null || value >= 0 && value <= 1), assert(height > 0);

  @override
  Widget build(BuildContext context) {
    final progress = value?.clamp(0.0, 1.0);
    final motion = progress == null && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    return Div(
      semantics: .new(label: semanticLabel, value: progress == null ? '进行中' : '${(progress * 100).round()}%'),
      child: motion ? _Busy(bar: this) : _paint(context, progress: progress),
    );
  }

  /// 经典进度框使用系统的进度绿。磁盘容量等业务色与设置页的细线不跟着变色。
  /// 没有横向约束时不擅自占用无限宽度。
  Widget _paint(BuildContext context, {double? progress, AnimationController? clock}) {
    final skin = ControlSkin.of(context);
    final classic = skin.classic && outlined;
    final Color defaultInk = skin.aero
        ? const .new(0xff0eac18)
        : classic
        ? const .new(0xff06b025)
        : skin.accent;
    return LimitedBox(
      maxWidth: 0,
      child: CustomPaint(
        size: .fromHeight(height),
        painter: _Bar(
          fill: skin.contrast ? skin.ink : color ?? defaultInk,
          track: skin.contrast ? skin.paper : background ?? Color(skin.dark ? 0xff454545 : 0xffe6e6e6),
          edge: classic && !skin.dark ? const .new(0xffbcbcbc) : skin.edge,
          line: classic
              ? 1 / (MediaQuery.maybeDevicePixelRatioOf(context) ?? 1)
              : outlined || skin.contrast
              ? 1
              : 0,
          rounded: skin.aero,
          rtl: Directionality.of(context) == .rtl,
          progress: progress,
          clock: clock,
        ),
      ),
    );
  }
}

/// 用于磁盘容量与任务等待的环形指示。给定 [value] 时从正上方按顺时针方向
/// 显示 0～1 的精确比例；省略时使用 Windows 转动圆点，禁用动画后静止。
class const WinProgressRing({
  super.key,
  final double? value,
  final double size = 28,
  final double strokeWidth = 3,
  final Color? color,
  final Color? background,
  final String? semanticLabel,
}) extends StatelessWidget {
  this : assert(value == null || value >= 0 && value <= 1), assert(size > 0), assert(strokeWidth > 0);

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final progress = value?.clamp(0.0, 1.0);
    final motion = progress == null && !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final accent = skin.contrast ? skin.ink : color ?? skin.accent;
    final track = skin.contrast ? skin.paper : background ?? Color(skin.dark ? 0xff505050 : 0xffe6e6e6);
    return Div(
      semantics: .new(label: semanticLabel, value: progress == null ? '进行中' : '${(progress * 100).round()}%'),
      child: SizedBox.square(
        dimension: size,
        child: motion
            ? _Orbit(ink: accent, diameter: strokeWidth)
            : CustomPaint(
                painter: _Ring(accent, strokeWidth, progress: progress, track: track),
              ),
      ),
    );
  }
}

class const _Orbit({required final Color ink, required final double diameter}) extends StatefulWidget {
  @override
  State<_Orbit> createState() => _OrbitState();
}

class _OrbitState extends State<_Orbit> with SingleTickerProviderStateMixin {
  late final clock = AnimationController(vsync: this, duration: const Duration(milliseconds: 1760))..repeat();

  @override
  void dispose() {
    clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(
    child: CustomPaint(painter: _Ring(widget.ink, widget.diameter, clock: clock)),
  );
}

class _Ring extends CustomPainter {
  _Ring(this.ink, this.stroke, {this.progress, this.track, this.clock}) : super(repaint: clock);
  final AnimationController? clock;
  final double? progress;
  final Color ink;
  final Color? track;
  final double stroke;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final center = size.center(Offset.zero);
    final width = math.min(size.shortestSide / 2, stroke);
    final radius = (size.shortestSide - width) / 2;
    final paint = Paint()..color = ink;
    if (progress case final value?) {
      paint
        ..style = PaintingStyle.stroke
        ..strokeWidth = width
        ..color = track!;
      canvas.drawCircle(center, radius, paint);
      if (value == 0) return;
      paint.color = ink;
      if (value == 1) {
        canvas.drawCircle(center, radius, paint);
      } else {
        canvas.drawArc(
          Rect.fromCircle(center: center, radius: radius),
          -math.pi / 2,
          2 * math.pi * value,
          false,
          paint,
        );
      }
      return;
    }
    // 每颗圆点在同一条非匀速轨迹上错相运动，重复周期的首尾速度连续。
    for (var i = 0; i < 6; i++) {
      final phase = 2 * math.pi * ((clock?.value ?? .6) - i * .043);
      final angle = phase - .56 * math.sin(phase) - math.pi / 2;
      canvas.drawCircle(center + Offset.fromDirection(angle, radius), width / 2, paint);
    }
  }

  @override
  bool shouldRepaint(_Ring old) =>
      old.ink != ink || old.track != track || old.stroke != stroke || old.progress != progress || old.clock != clock;
}

class const _Busy({required final WinProgressBar bar}) extends StatefulWidget {
  @override
  State<_Busy> createState() => _BusyState();
}

class _BusyState extends State<_Busy> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(duration: const .new(milliseconds: 1450), vsync: this)..repeat();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => RepaintBoundary(child: widget.bar._paint(context, clock: _clock));
}

/// 前景、背景和描边共用一块画布。等待动画只通知重绘，定量更新也不再改变布局约束。
class _Bar extends CustomPainter {
  _Bar({
    required this.fill,
    required this.track,
    required this.edge,
    required this.line,
    required this.rtl,
    required this.rounded,
    required this.progress,
    required this.clock,
  }) : super(repaint: clock);

  final Color fill, track, edge;
  final double line;
  final bool rtl, rounded;
  final double? progress;
  final AnimationController? clock;

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final surface = Offset.zero & size;
    final paint = Paint()
      ..isAntiAlias = rounded
      ..color = track;
    if (rounded) {
      canvas.drawRRect(.fromRectAndRadius(surface, const .circular(2)), paint);
    } else {
      canvas.drawRect(surface, paint);
    }
    final inset = math.min(line, size.shortestSide / 2);
    if (inset > 0) {
      paint
        ..style = .stroke
        ..strokeWidth = inset
        ..color = edge;
      final outline = surface.deflate(inset / 2);
      if (rounded) {
        canvas.drawRRect(.fromRectAndRadius(outline, .circular(2 - inset / 2)), paint);
      } else {
        canvas.drawRect(outline, paint);
      }
    }
    final inner = surface.deflate(inset);
    if (inner.isEmpty) return;
    final double start, width;
    if (progress case final value?) {
      start = 0;
      width = value;
    } else if (clock case final animation?) {
      width = .32;
      start = (1 - width) * (2 * animation.value - .5);
    } else {
      width = .34;
      start = (1 - width) / 2;
    }
    final left = inner.left + (rtl ? 1 - start - width : start) * inner.width;
    final band = Rect.fromLTWH(left, inner.top, width * inner.width, inner.height).intersect(inner);
    if (!band.isEmpty) {
      canvas.drawRect(
        band,
        paint
          ..style = .fill
          ..color = fill,
      );
    }
  }

  @override
  bool shouldRepaint(_Bar old) =>
      fill != old.fill ||
      track != old.track ||
      edge != old.edge ||
      line != old.line ||
      rtl != old.rtl ||
      rounded != old.rounded ||
      progress != old.progress ||
      clock != old.clock;
}
