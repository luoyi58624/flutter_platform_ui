import 'dart:math' as math;

import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/rendering.dart' show RenderSliverSingleBoxAdapter;

import '../../../app/index.dart';
import '../../feedback/activity_indicator/index.dart';

/// 使用 Flutter Sliver 布局的下拉刷新。放在竖直、正向且允许越界回弹的视口顶部。
/// 对 core_widgets 的 Scroll 请直接传 onRefresh，避免两层同时消费下拉。
///
/// 超过 [refreshTriggerPullDistance] 时触发一次，等待任务完成后收回指示器。
class const IosSliverRefreshControl({
  super.key,

  /// 触发刷新的异步任务，同一轮回弹中不会再次执行。
  required final Future<void> Function() onRefresh,

  /// 达到阈值所需的实际越界距离与加载时保留的间隙。
  final double refreshTriggerPullDistance = 100,
  final double refreshIndicatorExtent = 60,

  /// 加载指示器颜色和读屏名称。
  final Color? color,
  final String semanticLabel = '正在刷新',
}) extends StatefulWidget {
  this : assert(refreshIndicatorExtent > 0), assert(refreshTriggerPullDistance >= refreshIndicatorExtent);

  @override
  State<IosSliverRefreshControl> createState() => _SliverRefreshState();
}

class _SliverRefreshState extends State<IosSliverRefreshControl> with SingleTickerProviderStateMixin {
  // 顶端停靠时任务仍在进行，任务结束后反向收起；完全收起后才重新接受下拉。
  late final _hold = AnimationController(vsync: this, duration: const .new(milliseconds: 220));
  bool _armed = true;

  /// Sliver 在布局期间给出拉伸距离。推迟到帧末再启动外部任务，允许调用方同步更新列表。
  void _trigger() {
    _armed = false;
    WidgetsBinding.instance.addPostFrameCallback((_) async {
      if (!mounted) return;
      _hold.value = 1;
      try {
        await widget.onRefresh();
      } finally {
        if (mounted) _hold.reverse();
      }
    });
  }

  @override
  Widget build(BuildContext context) {
    IosComponents.of(context);
    return AnimatedBuilder(
      animation: _hold,
      builder: (context, _) => SliverLayoutBuilder(
        builder: (context, constraints) {
          assert(
            constraints.axisDirection == .down && constraints.growthDirection == .forward,
            'IosSliverRefreshControl 只适用于从上向下排列的竖向视口。',
          );
          final pull = math.max(0.0, -constraints.overlap);
          final progress = (pull / widget.refreshTriggerPullDistance).clamp(0.0, 1.0);
          final reserve = Curves.easeOut.transform(_hold.value) * widget.refreshIndicatorExtent;
          if (_hold.isDismissed) {
            if (progress < .1) _armed = true;
            if (_armed && progress >= 1) _trigger();
          }
          return _RefreshGap(
            reserved: reserve,
            child: Center(
              child: _hold.isCompleted
                  ? IosActivityIndicator(color: widget.color, semanticLabel: widget.semanticLabel)
                  : IosActivityIndicator.partiallyRevealed(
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

class const _RefreshGap({required final double reserved, required super.child}) extends SingleChildRenderObjectWidget {
  @override
  _RenderRefreshGap createRenderObject(BuildContext context) => .new(reserved);

  @override
  void updateRenderObject(BuildContext context, _RenderRefreshGap renderObject) {
    if (renderObject.reserved == reserved) return;
    renderObject
      ..reserved = reserved
      ..markNeedsLayout();
  }
}

/// 先在视口已经拉出的空间内绘制，回弹时只补足停靠所需的差值，不给正文叠加第二段位移。
class _RenderRefreshGap(this.reserved) extends RenderSliverSingleBoxAdapter {
  double reserved;

  @override
  void performLayout() {
    final pull = math.max(0.0, -constraints.overlap);
    final height = math.max(reserved, pull);
    final extra = height - pull;
    final visible = (height - constraints.scrollOffset).clamp(0.0, constraints.remainingPaintExtent);
    child!.layout(constraints.asBoxConstraints(minExtent: height, maxExtent: height));
    geometry = .new(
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
