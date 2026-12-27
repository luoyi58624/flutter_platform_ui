import 'dart:math' as math;

import 'package:flutter/widgets.dart';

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
    final skin = ControlSkin.of(context);
    final contrast = MediaQuery.maybeHighContrastOf(context) ?? false;
    final motion = !(MediaQuery.maybeDisableAnimationsOf(context) ?? false);
    final progress = value?.clamp(0.0, 1.0);
    final fill = color ?? (skin.aero ? const Color(0xff0eac18) : skin.accent);
    final track = background ?? Color(skin.dark ? 0xff454545 : 0xffe6e6e6);
    final border = outlined || contrast ? Border.all(color: contrast ? skin.ink : skin.edge) : null;
    return Semantics(
      label: semanticLabel,
      value: progress == null ? '进行中' : '${(progress * 100).round()}%',
      child: Container(
        height: height,
        decoration: BoxDecoration(
          color: track,
          border: border,
          borderRadius: skin.aero ? BorderRadius.circular(2) : null,
        ),
        child: progress == null && motion
            ? _Busy(color: fill)
            : FractionallySizedBox(
                alignment: progress == null ? AlignmentDirectional.center : AlignmentDirectional.centerStart,
                widthFactor: progress ?? .34,
                heightFactor: 1,
                child: ColoredBox(color: fill),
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
    return Semantics(
      label: semanticLabel,
      value: progress == null ? '进行中' : '${(progress * 100).round()}%',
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
  final Animation<double>? clock;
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

class const _Busy({required final Color color}) extends StatefulWidget {
  @override
  State<_Busy> createState() => _BusyState();
}

class _BusyState extends State<_Busy> with SingleTickerProviderStateMixin {
  late final _clock = AnimationController(duration: const Duration(milliseconds: 1450), vsync: this)..repeat();

  @override
  void dispose() {
    _clock.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) => ClipRect(
    child: RepaintBoundary(
      child: AlignTransition(
        alignment: AlignmentTween(
          begin: const Alignment(-2, 0),
          end: const Alignment(2, 0),
        ).animate(Directionality.of(context) == TextDirection.rtl ? ReverseAnimation(_clock) : _clock),
        child: FractionallySizedBox(widthFactor: .32, heightFactor: 1, child: ColoredBox(color: widget.color)),
      ),
    ),
  );
}
