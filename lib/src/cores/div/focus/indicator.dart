part of '../element/element.dart';

/// 焦点环的全局登记：按视图分桶记录亮环节点，指针按下或切到触摸模式时统一收环。
abstract final class _FocusRing {
  /// 本次**新获得**的焦点是否应点亮焦点指示（CSS `:focus-visible` 口径）。
  ///
  /// - [ElFocusReason.keyboard]：组件显式声明本次换焦来自键盘导航；
  /// - [ElFocusReason.programmatic]：仅当导航键仍在按下（F10 打开菜单、组件在
  ///   方向键回调里 requestFocus）；autofocus、窗口恢复、普通文字输入不点亮；
  /// - [ElFocusReason.pointer] / [ElFocusReason.lifecycle]：不点亮。
  ///
  /// 该判定只决定 `focusVisible` 这一位；[ElFocusReason] 本身照旧同步给渲染层，
  /// 焦点事件与 focused / focusWithin 语义与本判定无关。
  static bool visibleForReason(ElFocusReason reason) => switch (reason) {
    ElFocusReason.keyboard => true,
    ElFocusReason.programmatic => _FocusOrigin.keyboardNavigationInFlight,
    ElFocusReason.pointer => false,
    ElFocusReason.lifecycle => false,
  };

  /// 取不到 [View.viewId] 时的兜底桶：登记在这里的视图，任何 View 的指针按下都收环。
  ///
  /// 单个 [FlutterView] 的 viewId 恒为 0，与浏览器「一个 document 一个
  /// `:focus-visible`」同构；多 View（多窗口/多 embedding）各自收自己的环。
  static const int _globalViewId = -1;

  /// 正在显示焦点环的视图，按 [View.viewId] 分桶。
  ///
  /// 指针按下（同一 View 内任意位置）都要让它们立刻收环：焦点环属于「上一次键盘
  /// 导航」的产物，指针一落地就过期。用「无 View（单个 View 时就是全局）」一条
  /// 全局路由 + 按 viewId 分桶，而不是每个 ElView 各挂一个 handler，避免监听泄漏
  /// 和 O(n) 重复分发。
  static final Map<int, Set<VoidCallback>> _owners = <int, Set<VoidCallback>>{};
  static int _ownerCount = 0;
  static FocusManager? _focusManager;

  /// 视图点亮焦点环时登记；同一回调重复登记无副作用（幂等）。
  static void register(VoidCallback retract, {required int viewId}) {
    final owners = _owners.putIfAbsent(viewId, () => <VoidCallback>{});
    if (!owners.add(retract)) return;
    if (_ownerCount++ == 0) {
      GestureBinding.instance.pointerRouter.addGlobalRoute(_handleGlobalPointer);
      _focusManager = FocusManager.instance..addHighlightModeListener(_handleHighlightModeChanged);
      assert(() {
        BenchmarkProbe.focusHighlightListenerAddCount++;
        return true;
      }());
    }
  }

  /// 视图收环/卸载时注销；最后一个持有者离开即移除全局路由。
  static void unregister(VoidCallback retract, {required int viewId}) {
    final owners = _owners[viewId];
    if (owners == null || !owners.remove(retract)) return;
    if (owners.isEmpty) _owners.remove(viewId);
    if (--_ownerCount <= 0) {
      _ownerCount = 0;
      GestureBinding.instance.pointerRouter.removeGlobalRoute(_handleGlobalPointer);
      _focusManager!.removeHighlightModeListener(_handleHighlightModeChanged);
      _focusManager = null;
      assert(() {
        BenchmarkProbe.focusHighlightListenerRemoveCount++;
        return true;
      }());
    }
  }

  static void _handleHighlightModeChanged(FocusHighlightMode mode) {
    if (mode != FocusHighlightMode.touch) return;
    // 高亮模式是全局状态，收环时回调会注销自己，先取所有桶的快照。
    final retractors = [for (final owners in _owners.values) ...owners];
    for (final retract in retractors) {
      retract();
    }
  }

  // 多 FlutterView 各自收自己的环；单 View 场景下 viewId 恒为 0，等价于全局。
  static void _handleGlobalPointer(PointerEvent event) {
    if (event is! PointerDownEvent) return;
    _retract(event.viewId);
    if (event.viewId != _globalViewId) _retract(_globalViewId);
  }

  static void _retract(int viewId) {
    final owners = _owners[viewId];
    if (owners == null) return;
    // 拷贝一份：收环过程中回调会自己注销，直接遍历会并发修改。
    for (final retract in owners.toList(growable: false)) {
      retract();
    }
  }
}
