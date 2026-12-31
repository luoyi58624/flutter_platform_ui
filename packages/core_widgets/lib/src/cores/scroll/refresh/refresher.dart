import 'package:flutter/foundation.dart' show ValueListenable, immutable;

import '../../../../flutter_widgets.dart' show BuildContext, Widget;

/// 为当前滚动区域选择下拉刷新的样式，例如根据平台返回不同的指示器。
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

/// 指示器绘制时用到的信息：现在处于哪个阶段、拉了多远、还差多少触发刷新。
@immutable
class const RefreshSnapshot({
  /// 当前刷新阶段。没有下拉也没有刷新时为 null。
  required final RefreshIndicatorStatus? status,

  /// 当前拉出距离：内容让位时为真实间隙，悬浮时为指示器接收的手指行程。
  required final double pulledExtent,

  /// 松手触发刷新的拉出阈值。
  required final double triggerExtent,
}) {
  /// 下拉进度，从 0 到 1。达到 1 表示松手即可刷新，不是网络请求的完成进度。
  double get progress => triggerExtent <= 0 ? 0.0 : (pulledExtent / triggerExtent).clamp(0.0, 1.0);

  (RefreshIndicatorStatus?, double, double) get _value => (status, pulledExtent, triggerExtent);

  @override
  bool operator ==(Object other) => other is RefreshSnapshot && _value == other._value;

  @override
  int get hashCode => _value.hashCode;
}

/// 决定下拉多远可以刷新，以及刷新指示器长什么样。
///
/// 自定义样式时，指定 [triggerExtent] 并实现 [buildIndicator]。
/// 多个列表可以共用同一个样式，各自的刷新任务互不影响。更换样式不会重新发起请求。
///
/// 要刷新的操作写在 `Scroll.onRefresh` 里。主动刷新用 `ScrollState.showRefresh()`，
/// 只想收起指示器用 `ScrollState.closeRefresh()`。
@immutable
abstract class Refresher {
  /// 供子类初始化。需要为指示器让出空间时，设置 [movesContent] 为 true。
  const Refresher({this.movesContent = false});

  /// 下拉时内容是否让出刷新间隙。
  ///
  /// true 时指示器画在间隙里、位于内容之下，回位由弹簧驱动；false 时指示器悬浮在内容之上，内容不动。
  final bool movesContent;

  /// 松手触发刷新的拉出阈值，单位为逻辑像素。仅有限正数响应下拉或主动刷新。
  double get triggerExtent;

  /// 刷新进行期间保留的拉出距离。
  double get refreshingExtent => triggerExtent;

  /// 内容让位时的拉出上限，null 表示不限制；必须大于 [triggerExtent]，否则拉不到待释放状态。
  double? get maxPullExtent => triggerExtent * 2.5;

  /// 松手触发刷新时是否给一次触觉反馈。
  ///
  /// 刷新只在松手时触发：拉到阈值只代表松手会刷新，回拉后再松手不触发，因此反馈也放在松手这一刻。
  bool get hapticOnTrigger => false;

  /// 刷新完成后在停靠位停留多久再收起，用来展示完成态的文案或图标。
  Duration get finishDelay => .zero;

  /// 根据 [snapshot] 构建刷新指示器。返回的节点铺满视口且不参与命中，
  /// 由子类自行对齐到滚动起点一侧。
  Widget buildIndicator(BuildContext context, ValueListenable<RefreshSnapshot> snapshot);
}
