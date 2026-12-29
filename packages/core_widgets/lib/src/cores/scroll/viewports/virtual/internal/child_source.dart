import 'package:flutter/rendering.dart';

import '../../../../../../flutter_widgets.dart';

/// 渲染器取子项的唯一入口。常驻子项只需按序号读取盒子，按需来源另管窗口与换绑。
mixin VirtualSource {
  int get childCount;
  int get businessCount => childCount;
  int get rowStride => 1;
  Key? get listKey => null;
  ScrollCacheExtent? get cacheExtent => null;

  /// children 模式：全部常驻，内容没有变脏时不逐项布局。
  bool get mountsAll => true;

  /// 配置版本，变化时渲染器刷新当前窗口的语义。
  int get generation => 0;

  /// 读取锚点前调用：builder 按 Key 重排槽位，recycler 丢弃越界或类型失效的槽位。
  /// 返回是否存在增删通知无法解释的换序，此时不能仅按槽号迁移实测尺寸。
  bool beginLayout() => false;

  /// 预告本轮窗口：recycler 提前腾出窗口外的槽位，同一轮即可换绑。
  void prepareWindow(List<int> window, {bool sliding = false}) {}

  RenderBox layoutChild(int index, BoxConstraints constraints) =>
      childAt(index)!..layout(constraints, parentUsesSize: true);

  /// builder 销毁或保活，recycler 入池并停放，children 不做处理。
  void endLayout(List<int> window, {bool sliding = false}) {}

  RenderBox? childAt(int index);

  /// 按需模式当前绑定的槽位。按 Key 重排后旧窗口的序号已经失效。
  Iterable<Slot> get activeSlots => const [];

  /// 当前已挂载条目的业务 Key；无可靠反查或属于分隔项时返回 null。
  Key? keyAt(int index) => null;

  /// 将旧业务 Key 映射至本轮槽位。已删除或无法定位时返回 null。
  int? slotForKey(Key key) => null;
}

/// 按需模式下一个已挂载的子树及其当前绑定的序号。
class Slot(final Object? type, var int index) {
  Element? child;
  RenderBox? box;
  int generation = -1;
  bool active = false;

  /// 离开窗口时断开父级尺寸依赖，之后离屏子树自行布局，回访时再恢复依赖。
  void park() {
    final child = box;
    if (child != null && child.hasSize) child.layout(child.constraints, parentUsesSize: false);
  }
}

class VirtualItemParentData extends ContainerBoxParentData<RenderBox> with KeepAliveParentDataMixin {
  /// children 模式没有槽位，子项始终处于活跃状态。
  Slot? slot;
  double layoutOffset = 0;
  double crossAxisOffset = 0;
  double extent = 0;

  bool get active => slot?.active ?? true;

  @override
  bool get keptAlive => keepAlive && !active;
}
