part of '../scroll.dart';

/// 为每个列表创建独立刷新器。由 [Scroll] 调用时，可通过 [ScrollScope.maybeOf] 读取本层滚动位置。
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

/// 下拉刷新器的抽象基类。子类定义触发距离并实现 [buildIndicator]。
///
/// 默认由 [Components.refresherBuilder] 根据平台创建具体实现。
/// 一个实例同时只能绑定一个启用了 [Scroll.onRefresh] 的列表。
/// 请求和动画由视口管理，更换实例不会重启请求，卸载后自动解绑，无需手动释放。
abstract class Refresher {
  /// 供子类初始化。需要为指示器让出空间时，设置 [movesContent] 为 true。
  Refresher({this.movesContent = false});

  _RefreshMotion? _motion;

  /// 触发 [Scroll.onRefresh]，等待本次刷新结束，不等待完成提示和收起动画。
  ///
  /// 刷新中重复调用返回同一 Future，回调异常原样传递给调用方。
  /// 未绑定或当前无法触发时立即完成。
  Future<void> show() => _motion?.show() ?? .value();

  /// 提前收起指示器，不取消已发出的请求。未绑定时无操作。
  void close() => _motion?.close();

  /// 操作只能指向一个视口，避免实例被第二个列表静默接管。
  void _attach(_RefreshMotion motion) {
    if (_motion != null && !identical(_motion, motion)) {
      throw StateError('一个 Refresher 不能同时绑定多个列表，请为每个列表创建独立实例');
    }
    _motion = motion;
  }

  void _detach(_RefreshMotion motion) {
    if (identical(_motion, motion)) _motion = null;
  }

  /// 下拉时内容是否让出刷新间隙。
  ///
  /// true 时指示器画在间隙里、位于内容之下，回位由弹簧驱动；false 时指示器悬浮在内容之上，内容不动。
  final bool movesContent;

  /// 松手触发刷新的拉出阈值，单位为逻辑像素。不大于 0 时不响应下拉或主动刷新。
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
