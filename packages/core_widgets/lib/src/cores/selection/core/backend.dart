import 'package:flutter/foundation.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/rendering.dart';

import 'core.dart';

/// 正文选择的内容粒度，具体边界由内容实现解释。
enum SelectionUnit { character, word, paragraph }

/// 由宿主执行的焦点与输入激活，不参与公共手势状态管理。
enum SelectionActivation { pointerDown, caret, caretDrag, range, contextMenu }

/// 一次内容命中；位置数据不由公共交互层解释。
@immutable
class const SelectionHit({
  required final Object value,
  final RenderObject? source,
  final bool selectable = true,
  final bool clearOnConfirmedTap = false,
  final bool? menuAllowed,
  final Object? menuSource,

  /// 文档右键是否落在逻辑选区内，包含没有绘制高亮的段间空白。
  final bool menuOnSelection = false,
});

/// 两种内容只实现范围、位置和几何，不创建路由、滚动任务或附属层。
abstract interface class SelectionBackend {
  bool get attached;
  bool get enabled;
  Object get bindingIdentity;
  bool get supportsCaret;
  bool get isCollapsed;
  ValueListenable<SelectionEndpointsInfo?> get endpointsListenable;

  /// 全部几何依赖，包含不能用于拖选接力的裁剪与滚动祖先。
  Iterable<Listenable> get geometryDependencies;

  SelectionHit? hitTest(Offset global, {bool secondary = false});
  bool isPositionSelected(Offset global);

  /// 准备固定端与内容粒度，不改变当前范围。
  Object? prepareSelection(SelectionHit hit, SelectionUnit unit, {required bool extendFromAnchor});

  /// 验证或按内容合同重定位锚点；失败后由公共会话统一结束交互。
  bool isAnchorValid(Object anchor);

  /// 应用初始或后续位置；tap 表示已确认的光标定位或文档清除。
  bool applySelection(Object anchor, Offset global, {required bool initial, required bool tap});

  /// 准备句柄固定端，返回值只由本内容实现使用。
  Object? prepareHandle(SelectionHandleSide side);
  ({bool changed, SelectionHandleSide side}) moveHandle(Object anchor, SelectionHandleSide side, Offset global);

  /// 保存位置身份，用于判断触感反馈和在重排后恢复端点。
  Object? capturePosition(SelectionHandleSide side);
  bool restorePosition(Object anchor, SelectionHandleSide side, Object position);

  List<SelectionScrollTarget> scrollTargets(SelectionHit? origin);
  void refreshGeometry();

  /// 查询指定活动端；null 表示正文拖选的 extent，后端不读取会话状态。
  SelectionMagnifierFocus? magnifierLineGeometry(SelectionHandleSide? side);
  void clearSelection();
}

/// 每次请求具有独立身份，相同位置重复右键也会通知宿主。
@immutable
class const SelectionMenuRequest({
  required final int id,
  required final Offset globalPosition,
  final bool selection = true,
  final PointerDeviceKind? kind,
  final Object? source,
});

/// 按下时冻结本轮交互参数。外观和可见性独立更新。
@immutable
class const SelectionSessionPolicy({
  final double dragThreshold = defaultDragThreshold,
  final double? tapCancelDistance,
  final Duration longPressDelay = touchLongPressDelay,
  final LongPressSelection longPressSelection = .word,
  final double longPressAutoScrollThreshold = defaultLongPressAutoScrollThreshold,
  final bool clearOnTapOutside = true,
  final bool clearOnEsc = true,
  final bool longPressHaptics = false,
  final bool handleHaptics = false,
  final bool enableContextMenu = true,
  final bool useNativeContextMenu = false,
  final bool enableInteractiveSelection = true,
  final bool placeCaretOutsideRangeOnMouseDown = false,
  final bool touchCaretDrag = false,
  final Set<PointerDeviceKind>? precisePointerKinds,
  final SelectionAutoScrollConfig touchAutoScroll = .touch,
  final SelectionAutoScrollConfig? mouseAutoScroll,
}) {
  /// 文档和编辑器共用的精确指针起拖距离，单位为逻辑像素。
  static const double defaultDragThreshold = 4;

  /// 长按后从按下点移动满此距离才允许边缘滚动，单位为逻辑像素。
  static const double defaultLongPressAutoScrollThreshold = 100;

  bool matches(SelectionSessionPolicy other) =>
      dragThreshold == other.dragThreshold &&
      tapCancelDistance == other.tapCancelDistance &&
      longPressDelay == other.longPressDelay &&
      longPressSelection == other.longPressSelection &&
      longPressAutoScrollThreshold == other.longPressAutoScrollThreshold &&
      clearOnTapOutside == other.clearOnTapOutside &&
      clearOnEsc == other.clearOnEsc &&
      longPressHaptics == other.longPressHaptics &&
      handleHaptics == other.handleHaptics &&
      enableContextMenu == other.enableContextMenu &&
      useNativeContextMenu == other.useNativeContextMenu &&
      enableInteractiveSelection == other.enableInteractiveSelection &&
      placeCaretOutsideRangeOnMouseDown == other.placeCaretOutsideRangeOnMouseDown &&
      touchCaretDrag == other.touchCaretDrag &&
      setEquals(precisePointerKinds, other.precisePointerKinds) &&
      touchAutoScroll == other.touchAutoScroll &&
      mouseAutoScroll == other.mouseAutoScroll;
}
