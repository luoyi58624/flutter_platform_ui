import 'dart:async' show FutureOr;

import 'package:core_widgets/flutter_widgets.dart';

/// 返回 false 阻止关闭；抛出的异常交给调用者，操作状态仍会复原。
typedef DialogActionCallback = FutureOr<bool> Function();

/// 用统一操作状态组合任意风格的标题、正文和操作按钮。
typedef DialogActionsBuilder = Widget Function(BuildContext context, DialogActionsState actions);

/// 确认/取消共用的异步生命周期，不包含按钮样式或文案。
///
/// 等待期间防止重复激活并拦截用户返回；成功分别以 true/false 关闭当前路由。
/// 如需任意业务类型的返回值，请直接使用 Dialog.show 和 Navigator.pop。
class const DialogActions({
  super.key,
  required final DialogActionsBuilder builder,
  final DialogActionCallback? onConfirm,
  final DialogActionCallback? onCancel,
}) extends StatefulWidget {
  /// 从正文子树触发同一套操作（例如输入法完成键）。
  ///
  /// 这是事件调用入口，不订阅状态；构建加载外观请使用 builder 的 actions 参数。
  static DialogActionsState of(BuildContext context) {
    final state = context.findAncestorStateOfType<DialogActionsState>();
    assert(state != null, 'DialogActions.of 需要 DialogActions 祖先');
    return state!;
  }

  @override
  DialogActionsState createState() => DialogActionsState();
}

/// 同时供操作区读取加载状态和触发确认/取消。
class DialogActionsState extends State<DialogActions> {
  bool _confirming = false;
  bool _cancelling = false;

  /// 确认回调正在执行，取消按钮此时也应禁用。
  bool get confirming => _confirming;

  /// 取消回调正在执行，确认按钮此时也应禁用。
  bool get cancelling => _cancelling;

  /// 任意操作待完成时，不能再次提交或通过用户返回关闭。
  bool get busy => _confirming || _cancelling;

  /// 执行确认，获准后以 true 关闭本对话框。
  Future<void> confirm() => _run(true);

  /// 执行取消，获准后以 false 关闭本对话框。
  Future<void> cancel() => _run(false);

  /// 记录原路由；异步返回后绝不误关后来覆盖的路由或已销毁页面的下一页。
  Future<void> _run(bool confirm) async {
    if (!mounted || busy) return;
    final route = ModalRoute.of(context);
    if (route == null || !route.isCurrent) return;
    setState(() {
      _confirming = confirm;
      _cancelling = !confirm;
    });
    try {
      final callback = confirm ? widget.onConfirm : widget.onCancel;
      final allowed = callback == null || await callback();
      if (allowed && mounted && route.isActive && route.isCurrent) route.navigator!.pop(confirm);
    } finally {
      if (mounted) {
        setState(() {
          _confirming = false;
          _cancelling = false;
        });
      }
    }
  }

  @override
  Widget build(BuildContext context) => PopScope<Object?>(canPop: !busy, child: widget.builder(context, this));
}
