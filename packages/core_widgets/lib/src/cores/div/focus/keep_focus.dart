import 'package:flutter/foundation.dart' show internal;

import '../../../../flutter_widgets.dart';

/// 在区域内点击空白或按压 Div 控件时，保持当前输入框的焦点和输入法连接。
///
/// 将输入框和关联控件一起放在 [child] 中。点击其他输入框、键盘遍历和显式请求焦点仍可切换焦点。
/// 输入框显式指定的 `tapRegionGroupId` 优先于区域的默认分组。
class KeepFocusScope extends StatelessWidget {
  /// 将输入框和关联控件放入同一焦点保持区域。
  const KeepFocusScope({super.key, required this.child});

  /// 共享焦点保持区域的子树。
  final Widget child;

  /// 返回最近区域的 [TapRegion] 分组，供关联浮层加入；区域外返回 null。
  static Object? groupOf(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_KeepFocusScope>()?.groupId;

  /// 在编辑器根节点标记焦点来源，沿用所在区域的分组。
  @internal
  static Widget wrapEditor({required Object groupId, required FocusNode editor, required Widget child}) =>
      _KeepFocusScope(groupId: groupId, editor: editor, child: child);

  /// 供 Div 在指针按下时判断是否应保留当前编辑器的焦点。
  @internal
  static bool preservesFocus(BuildContext context, FocusNode target) => _KeepFocusScope.preservesFocus(context, target);

  @override
  Widget build(BuildContext context) {
    // Element 在重建时保持身份，同一个 const 组件挂载多次也有独立分组。
    return _KeepFocusScope(
      groupId: context,
      child: TapRegion(groupId: context, behavior: .translucent, child: child),
    );
  }
}

/// 区域与编辑根共享分组，编辑根额外标记自己的焦点节点。
class _KeepFocusScope extends InheritedWidget {
  const _KeepFocusScope({required this.groupId, this.editor, required super.child});

  final Object groupId;
  final FocusNode? editor;

  /// 仅拦截同一区域内非编辑控件的指针聚焦，保留按钮的点击和键盘交互。
  static bool preservesFocus(BuildContext context, FocusNode target) {
    final scope = context.getInheritedWidgetOfExactType<_KeepFocusScope>();
    if (scope == null || scope.editor == target) return false;
    final primary = FocusManager.instance.primaryFocus;
    final focusedContext = primary?.context;
    if (focusedContext == null || !focusedContext.mounted) return false;
    final source = focusedContext.getInheritedWidgetOfExactType<_KeepFocusScope>();
    return source != null && source.editor == primary && source.groupId == scope.groupId;
  }

  @override
  bool updateShouldNotify(_KeepFocusScope oldWidget) => oldWidget.groupId != groupId || oldWidget.editor != editor;
}
