import 'dart:async' show scheduleMicrotask;

import 'package:flutter/foundation.dart' show ChangeNotifier, ValueListenable, internal;
import 'package:flutter/rendering.dart' show RenderOffstage;
import 'package:flutter/scheduler.dart' show SchedulerBinding, SchedulerPhase;
import 'package:flutter/services.dart' show HardwareKeyboard, LogicalKeyboardKey;

import '../../../flutter_widgets.dart';
import '../benchmark_probe.dart';
import '../../cores/div/event/engin.dart' show EventEngin;
import 'reason.dart';

export 'reason.dart' show FocusReason;

part 'indicator.dart';
part 'origin.dart';
part 'visibility.dart';

/// 跨组件的焦点操作。节点归属、遍历顺序和真正的焦点提交仍由 Flutter 管理。
abstract final class FocusUtil {
  /// 是否仍按着导航键。不把桌面鼠标使用的 traditional 模式当作键盘导航。
  static bool get keyboardNavigationInFlight => FocusOrigin.keyboardNavigationInFlight;

  /// 请求 [node] 聚焦。异步键盘操作应显式传入 [FocusReason.keyboard]。
  ///
  /// 默认不强制提交，也不滚动。[immediate] 在构建、布局和绘制阶段退回
  /// Flutter 的异步提交；[ensureVisible] 只对成功获焦的目标生效。
  /// 尚未挂接的节点仅转交 Flutter 延迟请求；需要来源或滚动时，请在挂接后调用。
  static void requestFocus(FocusNode node, {FocusReason? reason, bool immediate = false, bool ensureVisible = false}) {
    if (!node.canRequestFocus) return;
    node.requestFocus();
    if (node.parent == null) return;
    final manager = FocusManager.instance;
    final change = FocusOrigin._begin(manager, node, reason);
    _commit(manager, change, immediate: immediate, reveal: ensureVisible);
  }

  /// 释放当前节点或其子树的焦点。默认清空作用域历史；关闭弹层时可选择回到前一节点。
  static void unfocus(
    FocusNode node, {
    FocusReason? reason,
    UnfocusDisposition disposition = UnfocusDisposition.scope,
    bool immediate = false,
  }) {
    final manager = FocusManager.instance;
    if (!node.hasFocus && FocusOrigin._pending[manager]?.target != node) {
      // Flutter 也允许取消尚未提交的原生请求，不能误标另一个持焦节点。
      node.unfocus(disposition: disposition);
      return;
    }
    node.unfocus(disposition: disposition);
    // unfocus 会同步更新作用域历史，但稍后才切换主焦点。记下实际回落目标，
    // 否则同一轮外部控件直接 requestFocus 时会误继承这次失焦的原因。
    var scope = node.enclosingScope;
    while (scope != null && !scope.canRequestFocus) {
      scope = scope.enclosingScope;
    }
    if (scope == null) return;
    final change = FocusOrigin._begin(manager, scope, reason);
    _commit(manager, change, immediate: immediate, reveal: false);
  }

  /// 仅在允许的阶段同步提交。普通请求等 FocusManager 的微任务完成后再清理来源。
  static void _commit(FocusManager manager, _FocusChange change, {required bool immediate, required bool reveal}) {
    void finish() {
      if (identical(FocusOrigin._delivering[manager], change)) FocusOrigin._delivering[manager] = null;
      if (!identical(FocusOrigin._pending[manager], change)) return;
      FocusOrigin._pending[manager] = null;
      final target = change.target;
      if (reveal && target.hasPrimaryFocus) ensureVisible(target);
    }

    if (immediate &&
        FocusOrigin._delivering[manager] == null &&
        SchedulerBinding.instance.schedulerPhase != SchedulerPhase.persistentCallbacks) {
      try {
        manager.applyFocusChangesIfNeeded();
      } finally {
        finish();
      }
    } else {
      scheduleMicrotask(finish);
    }
  }

  /// 节点允许请求焦点、仍挂在渲染树上且不处于 Offstage 分支。
  /// 此检查不判断是否在滚动视口内；离屏但仍挂载的项允许先恢复焦点再滚动。
  static bool canRestoreFocus(FocusNode node) => node.canRequestFocus && _FocusTarget.renderOf(node) != null;

  /// 请求滚动祖先显示目标。未挂载或隐藏的目标不触发滚动。
  static void ensureVisible(FocusNode node) => _FocusTarget.renderOf(node)?.showOnScreen(duration: Duration.zero);
}
