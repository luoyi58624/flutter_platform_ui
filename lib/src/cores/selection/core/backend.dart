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
class SelectionHit {
  const SelectionHit({required this.value, this.source, this.selectable = true, this.clearOnConfirmedTap = false});

  final Object value;
  final RenderObject? source;
  final bool selectable;
  final bool clearOnConfirmedTap;
}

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

  /// 保存完整位置身份；恢复失败时保留当前有效范围。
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
class SelectionMenuRequest {
  const SelectionMenuRequest({required this.id, required this.globalPosition, this.selection = true, this.kind});

  final int id;
  final Offset globalPosition;

  /// 是否命中已选内容并提供选区动作；为 false 时宿主只并入外层右键菜单的条目。
  final bool selection;

  /// 触发的指针种类。
  final PointerDeviceKind? kind;
}

/// 已解析的公共交互配置，视觉控件继续使用原有注入入口。
@immutable
class SelectionSessionPolicy {
  SelectionSessionPolicy({
    this.behavior = const ElSelectionBehavior(),
    this.dragThreshold = 4,
    this.tapCancelDistance,
    this.longPressDelay = const Duration(milliseconds: 400),
    this.longPressSelection = LongPressSelection.word,
    this.longPressAutoScrollThreshold = 100,
    this.clearOnTapOutside = true,
    this.clearOnEsc = true,
    this.longPressHaptics = false,
    this.handleHaptics = false,
    this.enableContextMenu = true,
    this.useNativeContextMenu = false,
    this.enableInteractiveSelection = true,
    this.placeCaretOutsideRangeOnMouseDown = false,
    this.touchCaretDrag = false,
    this.precisePointerKinds,
    ElSelectionAutoScrollConfig? touchAutoScroll,
    ElSelectionAutoScrollConfig? mouseAutoScroll,
  }) : touchAutoScroll = touchAutoScroll ?? ElSelectionAutoScrollConfig.touch,
       mouseAutoScroll = mouseAutoScroll ?? ElSelectionAutoScrollConfig.documentMouse;

  final ElSelectionBehavior behavior;
  final double dragThreshold;
  final double? tapCancelDistance;
  final Duration longPressDelay;
  final LongPressSelection longPressSelection;
  final double longPressAutoScrollThreshold;
  final bool clearOnTapOutside;
  final bool clearOnEsc;
  final bool longPressHaptics;
  final bool handleHaptics;
  final bool enableContextMenu;
  // 原生菜单只借用右键落位，不注册会取消浏览器菜单的次键手势。
  final bool useNativeContextMenu;
  final bool enableInteractiveSelection;
  final bool placeCaretOutsideRangeOnMouseDown;
  final bool touchCaretDrag;
  final Set<PointerDeviceKind>? precisePointerKinds;
  final ElSelectionAutoScrollConfig touchAutoScroll;
  final ElSelectionAutoScrollConfig mouseAutoScroll;
}
