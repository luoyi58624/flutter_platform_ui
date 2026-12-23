import 'package:flutter/foundation.dart' show internal;

import '../../../official_widgets.dart';

/// 在区域内点击空白或按压 El 控件时，保持当前输入框的焦点和输入法连接。
///
/// 将输入框和关联控件一起放在 [child] 中。点击其他输入框、键盘遍历和显式请求焦点仍可切换焦点。
/// 输入框显式指定的 `tapRegionGroupId` 优先于区域的默认分组。
class ElKeepFocus extends StatelessWidget {
  const ElKeepFocus({super.key, required this.child});

  final Widget child;

  /// 供浮层等不在当前命中路径上的关联控件加入相同的 TapRegion 分组。
  static Object? groupOf(BuildContext context) => context.dependOnInheritedWidgetOfExactType<KeepFocusScope>()?.groupId;

  @override
  Widget build(BuildContext context) {
    // Element 在重建时保持身份，同一个 const 组件挂载多次也有独立分组。
    return KeepFocusScope(
      groupId: context,
      child: TapRegion(groupId: context, behavior: .translucent, child: child),
    );
  }
}

/// 区域与编辑根共享分组，编辑根额外标记自己的焦点节点。
@internal
class KeepFocusScope extends InheritedWidget {
  const KeepFocusScope({super.key, required this.groupId, this.editor, required super.child});

  final Object groupId;
  final FocusNode? editor;

  /// 仅拦截同一区域内非编辑控件的指针聚焦，保留按钮的点击和键盘交互。
  static bool preservesFocus(BuildContext context, FocusNode target) {
    final scope = context.getInheritedWidgetOfExactType<KeepFocusScope>();
    if (scope == null || scope.editor == target) return false;
    final primary = FocusManager.instance.primaryFocus;
    final focusedContext = primary?.context;
    if (focusedContext == null || !focusedContext.mounted) return false;
    final source = focusedContext.getInheritedWidgetOfExactType<KeepFocusScope>();
    return source != null && source.editor == primary && source.groupId == scope.groupId;
  }

  @override
  bool updateShouldNotify(KeepFocusScope oldWidget) => oldWidget.groupId != groupId || oldWidget.editor != editor;
}
