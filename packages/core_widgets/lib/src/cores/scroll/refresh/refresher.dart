import 'dart:math' show max, pi;

import 'package:flutter/foundation.dart' show ValueListenable;

import '../../../../flutter_widgets.dart';
import '../../../styles/style/style.dart' show Style;
import '../../div/index.dart' show Div;
import '../../progress/index.dart' show Progress;

/// 在当前列表的视口内选择刷新器，可通过 Scrollable.of(context) 读取本层滚动位置。
typedef RefresherBuilder = Refresher Function(BuildContext context);

/// 下拉刷新状态；未激活时使用 null。
enum RefreshIndicatorStatus {
  /// 正在下拉，尚未达到触发距离。
  drag,

  /// 已达到触发距离，松手后刷新。
  armed,

  /// 正在刷新，停靠动画与请求并行。
  refresh,

  /// 请求已结束，不区分成功与失败，等待指示器收起。
  done,

  /// 下拉已取消，正在收起。
  canceled,
}

/// 提供给指示器的不可变刷新状态。
@immutable
class RefreshSnapshot {
  /// 创建一份刷新状态。
  const RefreshSnapshot({required this.status, required this.pulledExtent, required this.triggerExtent});

  /// 当前刷新状态，null 表示未激活。
  ///
  /// drag / armed / canceled / refresh / done 分别对应拉出、待释放、取消、刷新中和收起。
  final RefreshIndicatorStatus? status;

  /// 当前拉出距离：内容让位时为真实间隙，悬浮时为指示器接收的手指行程。
  final double pulledExtent;

  /// 松手触发刷新的拉出阈值。
  final double triggerExtent;

  /// 0..1 的触发进度。
  double get progress => triggerExtent <= 0 ? 0.0 : (pulledExtent / triggerExtent).clamp(0.0, 1.0);

  @override
  bool operator ==(Object other) =>
      other is RefreshSnapshot &&
      other.status == status &&
      other.pulledExtent == pulledExtent &&
      other.triggerExtent == triggerExtent;

  @override
  int get hashCode => Object.hash(status, pulledExtent, triggerExtent);
}

/// 一份不可变的下拉刷新配置：声明距离策略并构建指示器。
///
/// 默认悬浮显示箭头，达到阈值后翻转，松手刷新时显示旋转圆弧。
/// 配置可以复用，每个启用刷新的 Scroll 持有自己的状态与指示器子树。
class Refresher {
  /// 创建刷新配置。需要为指示器让出空间时，设置 [movesContent] 为 true。
  const Refresher({this.movesContent = false});

  /// 下拉时内容是否让出刷新间隙。
  ///
  /// true 时指示器画在间隙里、位于内容之下，回位由弹簧驱动；false 时指示器悬浮在内容之上，内容不动。
  final bool movesContent;

  /// 松手触发刷新的拉出阈值，默认 72 逻辑像素，不大于 0 时不响应下拉。
  double get triggerExtent => 72;

  /// 刷新进行期间保留的拉出距离。
  double get refreshingExtent => triggerExtent;

  /// 内容让位时的拉出上限，null 表示不限制；必须大于 [triggerExtent]，否则拉不到待释放状态。
  double? get maxPullExtent => triggerExtent * 2.5;

  /// 松手触发刷新时是否给一次触觉反馈。
  ///
  /// 刷新只在松手时触发：拉到阈值只代表松手会刷新，回拉后再松手不触发，因此反馈也放在松手这一刻。
  bool get hapticOnTrigger => false;

  /// 刷新完成后在停靠位停留多久再收起，用来展示完成态的文案或图标。
  Duration get finishDelay => Duration.zero;

  static const _diameter = 32.0;

  /// 构建指示器。箭头方向跟随当前状态，回拉到阈值以内时恢复原方向。
  ///
  /// 返回的节点铺满视口且不参与命中，需要自行对齐到滚动起点一侧。
  Widget buildIndicator(BuildContext context, ValueListenable<RefreshSnapshot> snapshot) {
    // 统一按顶部下拉绘制，横向滚动时连同停靠位置一起转到起点一侧。
    final turns = switch (Scrollable.maybeOf(context)?.axisDirection) {
      .right => -1,
      .left => 1,
      .up => 2,
      _ => 0,
    };
    final inset = max(0.0, (refreshingExtent - _diameter) / 2);
    return RotatedBox(
      quarterTurns: turns,
      child: ValueListenableBuilder<RefreshSnapshot>(
        valueListenable: snapshot,
        builder: (_, value, _) {
          final status = value.status;
          if (status == null) return const SizedBox.shrink();
          final spinning = status == .refresh || status == .done;
          return Div(
            style: Style(
              alignment: Alignment.topCenter,
              padding: .only(top: inset * value.progress),
            ),
            child: Div(
              style: Style(
                width: _diameter,
                height: _diameter,
                alignment: Alignment.center,
                borderRadius: .circular(_diameter / 2),
                bgColor: const Color(0xe6222933),
                opacity: value.progress,
              ),
              child: spinning
                  ? const Progress.circle(color: Color(0xffffffff), strokeWidth: 2, style: Style(width: 18, height: 18))
                  : Div(
                      style: Style(
                        transform: .rotate(status == .armed ? pi : 0),
                        transition: const [.field(.transform, Duration(milliseconds: 150), Curves.easeOut)],
                      ),
                      child: const CustomPaint(size: Size.square(_diameter), painter: _RefreshArrowPainter()),
                    ),
            ),
          );
        },
      ),
    );
  }
}

/// 只绘制静态箭头，翻转交给外层 Div，加载动画由 Progress.circle 提供。
final class _RefreshArrowPainter extends CustomPainter {
  const _RefreshArrowPainter();

  @override
  void paint(Canvas canvas, Size size) {
    final center = size.center(Offset.zero);
    final paint = Paint()
      ..color = const Color(0xffffffff)
      ..style = PaintingStyle.stroke
      ..strokeWidth = 2
      ..strokeCap = StrokeCap.round
      ..strokeJoin = StrokeJoin.round;
    final arrow = Path()
      ..moveTo(center.dx, center.dy - 7)
      ..lineTo(center.dx, center.dy + 7)
      ..moveTo(center.dx - 6, center.dy + 1)
      ..lineTo(center.dx, center.dy + 7)
      ..lineTo(center.dx + 6, center.dy + 1);
    canvas.drawPath(arrow, paint);
  }

  @override
  bool shouldRepaint(_RefreshArrowPainter oldDelegate) => false;
}
