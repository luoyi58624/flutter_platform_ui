import 'dart:math' as math;

import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart' show RenderSliverSingleBoxAdapter, SliverGeometry;

import '../../../app/index.dart';
import '../../feedback/activity_indicator/index.dart';

/// 使用 Flutter Sliver 布局的下拉刷新。放在竖直、正向且允许越界回弹的视口顶部。
/// 对 core_widgets 的 Scroll 请直接传 onRefresh，避免两层同时消费下拉。
class CupertinoSliverRefreshControl extends StatefulWidget {
  /// 超过 [refreshTriggerPullDistance] 时触发一次，等待任务完成后收回指示器。
  const CupertinoSliverRefreshControl({
    super.key,
    required this.onRefresh,
    this.refreshTriggerPullDistance = 100,
    this.refreshIndicatorExtent = 60,
    this.color,
    this.semanticLabel = '正在刷新',
  }) : assert(refreshIndicatorExtent > 0),
       assert(refreshTriggerPullDistance >= refreshIndicatorExtent);

  /// 触发刷新的异步任务，同一轮回弹中不会再次执行。
  final Future<void> Function() onRefresh;

  /// 达到阈值所需的实际越界距离与加载时保留的间隙。
  final double refreshTriggerPullDistance, refreshIndicatorExtent;

  /// 加载指示器颜色和读屏名称。
  final Color? color;
  final String semanticLabel;

  @override
  State<CupertinoSliverRefreshControl> createState() => _SliverRefreshState();
}

class _SliverRefreshState extends State<CupertinoSliverRefreshControl> with SingleTickerProviderStateMixin {
  late final _hold = AnimationController(vsync: this, duration: const .new(milliseconds: 220));
  bool _armed = true;
  bool _running = false;

  /// Sliver 在布局期间给出拉伸距离。推迟到帧末再启动外部任务，允许调用方同步更新列表。
  void _trigger() {
    _armed = false;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      setState(() => _running = true);
      _hold.value = 1;
      try {
        await widget.onRefresh();
      } finally {
        if (mounted) {
          setState(() => _running = false);
          _hold.reverse();
        }
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    CupertinoComponents.of(context);
    return AnimatedBuilder(
      animation: _hold,
      builder: (context, _) => SliverLayoutBuilder(
        builder: (context, constraints) {
          assert(
            constraints.axisDirection == .down && constraints.growthDirection == .forward,
            'CupertinoSliverRefreshControl 只适用于从上向下排列的竖向视口。',
          );
          final pull = math.max(0.0, -constraints.overlap);
          final progress = (pull / widget.refreshTriggerPullDistance).clamp(0.0, 1.0);
          final reserve = Curves.easeOut.transform(_hold.value) * widget.refreshIndicatorExtent;
          if (!_running && _hold.isDismissed) {
            if (progress < .1) _armed = true;
            if (_armed && progress >= 1) _trigger();
          }
          return _RefreshGap(
            reserved: reserve,
            child: Center(
              child: _running
                  ? CupertinoActivityIndicator(color: widget.color, semanticLabel: widget.semanticLabel)
                  : CupertinoActivityIndicator.partiallyRevealed(
                      progress: math.max(progress, _hold.value),
                      color: widget.color,
                    ),
            ),
          );
        },
      ),
    );
  }

  @override
  void dispose() {
    _hold.dispose();
    super.dispose();
  }
}

class _RefreshGap extends SingleChildRenderObjectWidget {
  const _RefreshGap({required this.reserved, required super.child});
  final double reserved;

  @override
  _RenderRefreshGap createRenderObject(BuildContext context) => _RenderRefreshGap(reserved);

  @override
  void updateRenderObject(BuildContext context, _RenderRefreshGap renderObject) => renderObject.reserved = reserved;
}

/// 先在视口已经拉出的空间内绘制，回弹时只补足停靠所需的差值，不给正文叠加第二段位移。
class _RenderRefreshGap extends RenderSliverSingleBoxAdapter {
  _RenderRefreshGap(this._reserved);
  double _reserved;

  set reserved(double value) {
    if (value == _reserved) return;
    _reserved = value;
    markNeedsLayout();
  }

  @override
  void performLayout() {
    final pull = math.max(0.0, -constraints.overlap);
    final height = math.max(_reserved, pull);
    final extra = height - pull;
    final visible = (height - constraints.scrollOffset).clamp(0.0, constraints.remainingPaintExtent);
    child!.layout(constraints.asBoxConstraints(minExtent: height, maxExtent: height));
    geometry = SliverGeometry(
      scrollExtent: extra,
      paintOrigin: -pull,
      paintExtent: visible,
      layoutExtent: (visible - pull).clamp(0.0, extra),
      maxPaintExtent: height,
      hasVisualOverflow: constraints.scrollOffset > 0,
    );
    setChildParentData(child!, constraints, geometry!);
  }
}
