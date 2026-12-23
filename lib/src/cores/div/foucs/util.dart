import 'package:flutter/rendering.dart' show RenderOffstage;
import 'package:flutter/services.dart' show HardwareKeyboard, LogicalKeyboardKey;

import '../../../official_widgets.dart';

/// 焦点变化的来源。
enum ElFocusReason { programmatic, pointer, keyboard, lifecycle }

/// UI 内部共用的焦点请求、可见性检查与焦点原因传递工具。
class ElFocusUtil {
  ElFocusUtil._();

  /// 请求焦点、立即提交挂起的焦点变更，并把目标滚动到可见区域。
  ///
  /// 同步提交后，菜单等调用方才能立即读取本次请求后的焦点状态。
  static void requestFocus(FocusNode node) {
    node.requestFocus();
    FocusManager.instance.applyFocusChangesIfNeeded();
    final focusContext = node.context;
    if (focusContext == null) return;
    final renderObject = focusContext.findRenderObject();
    if (renderObject == null) return;
    renderObject.showOnScreen(duration: Duration.zero);
  }

  /// 检查节点能否请求焦点且仍位于已挂载、非 Offstage 的渲染分支。
  static bool isVisible(FocusNode node) {
    if (!node.canRequestFocus) return false;
    final context = node.context;
    if (context == null || !context.mounted) return false;
    var active = true;
    assert(() {
      if (context is Element) active = context.debugIsActive;
      return true;
    }());
    if (!active) return false;
    final renderObject = context.findRenderObject();
    if (renderObject == null || !renderObject.attached) return false;
    RenderObject? current = renderObject;
    while (current != null) {
      if (current is RenderOffstage && current.offstage) return false;
      current = current.parent;
    }
    return true;
  }

  /// 会发起「键盘导航」的按键：遍历键 + F10（菜单栏键盘模式）。
  ///
  /// 只认这些键，才符合 CSS `:focus-visible`：Tab / Shift+Tab / 方向键 / Home /
  /// End / PageUp / PageDown / F10 换焦点亮焦点环；Enter、Escape、空格和普通
  /// 字母键只做激活/取消/输入，不自行开启焦点指示。
  /// [LogicalKeyboardKey] 没有原始相等语义（`==` 按 keyId），因此不能用 const 集合。
  static final Set<LogicalKeyboardKey> _navigationKeys = <LogicalKeyboardKey>{
    LogicalKeyboardKey.tab,
    LogicalKeyboardKey.arrowLeft,
    LogicalKeyboardKey.arrowRight,
    LogicalKeyboardKey.arrowUp,
    LogicalKeyboardKey.arrowDown,
    LogicalKeyboardKey.home,
    LogicalKeyboardKey.end,
    LogicalKeyboardKey.pageUp,
    LogicalKeyboardKey.pageDown,
    LogicalKeyboardKey.f10,
  };

  /// 当前是否处于「导航键仍按下」的换焦过程中（= 本次焦点变化来自键盘导航）。
  ///
  /// ElView 据此判定 focus-visible；自行持有焦点节点的宿主（例如交给 RawRadio 的单选）
  /// 在获得焦点时读取它，与 ElView 的焦点指示保持同一口径。
  ///
  /// 这是焦点指示的输入模态来源，替代「看全局 [FocusManager.highlightMode]」的
  /// 旧口径：Flutter 的 `_HighlightModeManager.handlePointerEvent` 只把
  /// touch/stylus/invertedStylus 判为触摸形态，mouse/trackpad 什么都不做；而
  /// windows/linux/macos 的初始形态就是 `traditional`。桌面鼠标按下因此永远保持
  /// traditional，绝不等于「键盘交互」。
  ///
  /// 只读 [HardwareKeyboard] 的按下集合，不安装全局 handler，因此没有注册/注销
  /// 生命周期问题，也不会在 build 里留下监听泄漏。按键派发期间的 `requestFocus`
  /// 在 key up 之前落地（FocusManager 用 microtask 合并更新），所以该判定在
  /// 键盘换焦的同一帧内成立。
  ///
  /// Alt / Meta 组合不算导航：Alt+方向键、Cmd+方向键是历史/空间导航或组合键，
  /// 不应把焦点环点亮。
  static bool get keyboardNavigationInFlight {
    final keyboard = HardwareKeyboard.instance;
    if (keyboard.isAltPressed || keyboard.isMetaPressed) return false;
    for (final key in keyboard.logicalKeysPressed) {
      if (_navigationKeys.contains(key)) return true;
    }
    return false;
  }

  /// 按节点身份暂存原因，避免多节点并发请求时原因串味。
  static final Expando<ElFocusReason> _focusReasons = Expando<ElFocusReason>('ElView.focusReason');

  /// 在请求焦点前标记原因；帧末自动清除未被消费的标记，避免影响下次聚焦。
  static void markReason(FocusNode node, ElFocusReason reason) {
    _focusReasons[node] = reason;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (identical(_focusReasons[node], reason)) _focusReasons[node] = null;
    });
  }

  /// 读取并清空节点上的焦点原因；没有标记时返回 null。
  static ElFocusReason? takeReason(FocusNode node) {
    final reason = _focusReasons[node];
    _focusReasons[node] = null;
    return reason;
  }
}
