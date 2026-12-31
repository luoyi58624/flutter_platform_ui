import 'dart:math' as math;

import 'package:flutter/foundation.dart' show ValueListenable;

import '../../../../flutter_widgets.dart';
import '../../div/index.dart' show Div;
import '../../div/style/theme_mode.dart' show ThemeModeProvider;
import 'refresher.dart' show Refresher, RefreshSnapshot;

// ---- 官方 CupertinoSliverRefreshControl / CupertinoActivityIndicator 常量 ----

/// 指示器在露出间隙中央时允许松手刷新。
const double _kTriggerPullDistance = 60.0;

/// _defaultRefreshIndicatorExtent。
const double _kIndicatorExtent = 60.0;

/// 刷新指示器使用加大号半径 14，盒子和画布共用同一直径。
const double _kDiameter = 28;

/// _kActivityIndicatorMargin：指示器距露出间隙顶部的固定边距。
const double _kIndicatorMargin = 16.0;

/// iOS 13.2 提取的 tick 亮度尾迹（相对 activeTick 的 alpha 序列）；
/// 长度即刻度数（官方 8 根，非 12）。
const List<int> _kTickAlphas = <int>[47, 47, 47, 47, 72, 97, 122, 147];

/// 拉出期部分点亮 tick 的统一 alpha（_partiallyRevealedAlpha）。
const int _kPartialAlpha = 147;

/// iOS 13.2 提取的 tick 亮色。
const Color _kTickColor = .new(0xFF3C3C44);

/// iOS 风格下拉刷新，视觉对齐官方 CupertinoSliverRefreshControl。
///
/// 内容跟手让出间隙，指示器钉在间隙顶部 16 像素处：拉出期 8 根刻度逐根点亮并淡入，
/// 到达触发距离开始旋转，刷新中内容停靠在 60 像素间隙下方，完成后弹簧送回，指示器随间隙塌缩连续缩小。
///
/// 触发时机不跟随官方：官方拉到距离即刷新并震动，这里只在松手时触发，回拉到阈值内再松手不触发。
class IosRefresher extends Refresher {
  /// 创建可共享的内容让位式刷新配置。
  const IosRefresher({this._triggerExtent, this.color})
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
    final ink = color ?? (ThemeModeProvider.isDark(context) ? const Color(0xffebebf5) : _kTickColor);
    const opacityCurve = Interval(0.0, 0.35, curve: Curves.easeInOut);
    return ValueListenableBuilder(
      valueListenable: snapshot,
      builder: (_, value, _) {
        final status = value.status;
        if (status == null) return const SizedBox.shrink();
        final dragging = status == .drag || status == .canceled;
        // 按实际停靠高度收缩，不能按触发距离缩放，否则完成首帧会突然变小。
        final scale = status == .done ? (value.pulledExtent / refreshingExtent).clamp(0.0, 1.0) : 1.0;
        return Div(
          style: const .new(alignment: .topCenter),
          child: Div(
            style: .new(
              width: _kDiameter,
              height: _kDiameter,
              opacity: dragging ? opacityCurve.transform(value.progress) : 1.0,
              margin: const .only(top: _kIndicatorMargin),
              transform: scale == 1.0 ? null : .scale(scale, scale),
            ),
            // 达到触发距离时开始旋转，收起期间继续旋转。
            child: _IosRefreshSpinner(ink, value.progress, !dragging),
          ),
        );
      },
    );
  }
}

/// iOS 放射状 spinner，复刻官方 CupertinoActivityIndicator：8 根圆头刻度，
/// 拉出期按进度逐根点亮，旋转时每秒一圈步进，亮度尾迹用 iOS 13.2 提取的 alpha 序列。
class const _IosRefreshSpinner(final Color color, final double progress, final bool spinning) extends StatefulWidget {
  @override
  State<_IosRefreshSpinner> createState() => _IosRefreshSpinnerState();
}

class _IosRefreshSpinnerState extends State<_IosRefreshSpinner> with SingleTickerProviderStateMixin {
  late final _spin = AnimationController(vsync: this, duration: const .new(seconds: 1));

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

  /// 宿主 Div 传松约束，无子节点的画布必须显式指定直径，不能退化成 Size.zero。
  @override
  Widget build(BuildContext context) => CustomPaint(size: const .square(_kDiameter), painter: _Ticks(widget, _spin));
}

/// 动画只驱动重绘，不再逐帧重建、转发绘制属性和重新测量。
class _Ticks extends CustomPainter {
  _Ticks(this.spinner, this.phase) : super(repaint: phase);

  final _IosRefreshSpinner spinner;
  final ValueListenable<double> phase;

  @override
  bool shouldRepaint(_Ticks old) =>
      phase != old.phase ||
      spinner.color != old.spinner.color ||
      spinner.spinning != old.spinner.spinning ||
      !spinner.spinning && spinner.progress != old.spinner.progress;

  @override
  bool hitTest(Offset position) => false;

  @override
  void paint(Canvas canvas, Size size) {
    final radius = size.shortestSide / 2;
    final center = size.center(.zero);
    // 圆头刻度从半径的 1/3 延伸至边缘，端点各内缩半个线宽。
    final paint = Paint()
      ..strokeWidth = radius * .2
      ..strokeCap = .round;
    final inner = radius / 3 + radius * .1;
    final outer = radius * .9;
    final count = _kTickAlphas.length;
    final active = (phase.value * count).floor();
    final revealed = spinner.spinning ? count : (spinner.progress * count).ceil();
    for (var i = 0; i < revealed; i++) {
      final alpha = spinner.spinning ? _kTickAlphas[(i - active) % count] : _kPartialAlpha;
      paint.color = spinner.color.withAlpha(alpha);
      // 从竖直向上的刻度起，沿顺时针每 1/8 圈步进。
      final angle = i / count * 2 * math.pi - math.pi / 2;
      final dir = Offset(math.cos(angle), math.sin(angle));
      canvas.drawLine(center + dir * inner, center + dir * outer, paint);
    }
  }
}
