import 'package:flutter/foundation.dart' show ValueListenable;

import '../../../../flutter_widgets.dart';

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
/// 默认只触发刷新，不移动正文，也不显示指示器。子类可覆写 [buildIndicator] 提供外观。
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

  /// 构建指示器。
  ///
  /// 返回的节点铺满视口且不参与命中，需要自行对齐到滚动起点一侧。
  Widget buildIndicator(BuildContext context, ValueListenable<RefreshSnapshot> snapshot) => const SizedBox.shrink();
}
