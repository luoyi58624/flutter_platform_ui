import 'dart:math' as math;

import 'package:core_widgets/cores.dart' show ProgressState, ProgressValue;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/animation.dart' show Animation;

import '../../skin/index.dart';

/// 磁盘和文件传输共用进度组件。定量进度直接更新，等待时使用 Windows 的圆点或色带。
class WinProgressState extends ProgressState {
  late ControlSkin _skin;
  late Color _accent;

  @override
  Style buildDefaultStyle() {
    final local = super.buildDefaultStyle();
    _skin = ControlSkin.of(context);
    if (widget.shape == .circle) {
      _accent = _skin.accent;
      return local.width == null && local.height == null ? local.copyWith(width: 28) : local;
    }
    // 显式的零宽边框用于无框进度条；高对比度仍保留边界。
    final outlined = _skin.contrast || local.border?.borderTop.borderWidth != 0;
    final classic = _skin.classic && outlined;
    final inset = classic
        ? _skin.lineExtent(context)
        : outlined
        ? 1.0
        : 0.0;
    _accent = _skin.aero
        ? const .new(0xff0eac18)
        : classic
        ? const .new(0xff06b025)
        : _skin.accent;
    final style = Style(
      height: 12,
      borderRadius: _skin.aero ? .circular(2) : .zero,
      padding: .all(inset),
      border: .all(borderWidth: inset, borderColor: classic && !_skin.dark ? const .new(0xffbcbcbc) : _skin.edge),
    );
    return style.merge(_skin.contrast ? local.copyWith(border: null) : local);
  }

  @override
  (Color, Color, Color) get colors {
    final ink = _skin.contrast ? _skin.ink : widget.color ?? _accent;
    final track = _skin.dark
        ? widget.shape == .line
              ? 0xff454545
              : 0xff505050
        : 0xffe6e6e6;
    return (
      ink,
      _skin.contrast ? _skin.paper : widget.trackColor ?? Color(track),
      widget.bufferColor ?? ink.withValues(alpha: .35),
    );
  }

  double get _stroke => widget.strokeWidth ?? 3;

  @override
  double strokeWidth(double size) => _stroke;

  @override
  Duration get duration => widget.duration ?? .zero;

  @override
  Duration get period =>
      widget.motion != null ? super.period : .new(milliseconds: widget.shape == .circle ? 1760 : 1450);

  @override
  String? semanticValue(ProgressValue data) => super.semanticValue(data) ?? '进行中';

  @override
  CustomPainter? buildWaiting(Animation<double> clock, Color fill, Color track, bool rtl) => widget.motion != null
      ? null
      : _Waiting(
          clock,
          fill,
          track,
          rtl,
          widget.shape == .circle ? _stroke : null,
          MediaQuery.maybeDisableAnimationsOf(context) ?? false,
        );
}

/// 一条等待色带或六个错相的圆点。时钟只触发重绘，不重建中心内容。
class _Waiting(
  final Animation<double> clock,
  final Color ink,
  final Color track,
  final bool rtl,
  final double? stroke,
  final bool still,
) extends CustomPainter {
  this : super(repaint: clock);

  @override
  void paint(Canvas canvas, Size size) {
    if (size.isEmpty) return;
    final paint = Paint()..color = ink;
    if (stroke case final diameter?) {
      final center = size.center(.zero);
      final width = math.min(size.shortestSide / 2, diameter);
      final radius = (size.shortestSide - width) / 2;
      for (var i = 0; i < 6; i++) {
        final phase = 2 * math.pi * ((still ? .6 : clock.value) - i * .043);
        final angle = phase - .56 * math.sin(phase) - math.pi / 2;
        canvas.drawCircle(center + Offset.fromDirection(angle, radius), width / 2, paint);
      }
      return;
    }
    final bounds = Offset.zero & size;
    canvas.drawRect(bounds, paint..color = track);
    final width = still ? .34 : .32;
    final start = (1 - width) * (still ? .5 : 2 * clock.value - .5);
    final left = (rtl ? 1 - start - width : start) * size.width;
    final band = Rect.fromLTWH(left, 0, width * size.width, size.height).intersect(bounds);
    if (!band.isEmpty) canvas.drawRect(band, paint..color = ink);
  }

  @override
  bool shouldRepaint(_Waiting old) =>
      ink != old.ink || track != old.track || rtl != old.rtl || stroke != old.stroke || still != old.still;
}
