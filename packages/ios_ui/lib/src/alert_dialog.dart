import 'package:core_widgets/base_widgets.dart'
    show Button, Dialog, DialogActionCallback, DialogActions, DialogActionsState;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import 'activity_indicator.dart';
import 'button.dart';
import 'components.dart';
import 'glass.dart';

/// 两个操作的确认对话框。使用 [show] 打开，或作为现有 `Dialog.show<bool>` 的内容。
class CupertinoAlertDialog extends StatelessWidget {
  /// onConfirm 和 onCancel 可以异步检查是否允许退出。返回 false 时保留对话框。
  const CupertinoAlertDialog({
    super.key,
    required this.title,
    this.content,
    this.confirmText = '确定',
    this.cancelText = '取消',
    this.isDestructiveAction = false,
    this.onConfirm,
    this.onCancel,
  });

  /// 标题与可选说明，可以是文字或自定义组件。
  final Object title;
  final Object? content;

  /// 确认与取消按钮的本地化文字。
  final String confirmText, cancelText;

  /// 使用红色标记有破坏性的确认操作。
  final bool isDestructiveAction;

  /// 按钮的退出检查。等待期间两个操作和返回手势都会锁定，避免重复提交。
  final DialogActionCallback? onConfirm, onCancel;

  /// 确认成功才返回 true。取消、遮罩关闭、系统返回均返回 false。
  ///
  /// 默认只允许显式选择。dismissible 允许直接退出时，遮罩和系统返回不调用 onCancel。
  static Future<bool> show(
    BuildContext context, {
    required Object title,
    Object? content,
    String confirmText = '确定',
    String cancelText = '取消',
    bool isDestructiveAction = false,
    DialogActionCallback? onConfirm,
    DialogActionCallback? onCancel,
    bool dismissible = false,
    bool useRootNavigator = false,
  }) async {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final result = await Dialog.show<bool>(
      context,
      dismissible: dismissible,
      barrierLabel: cancelText,
      useRootNavigator: useRootNavigator,
      constraints: .new(maxWidth: modern ? 300 : 270),
      insetPadding: const .all(16),
      modalColor: const .new(0x66000000),
      duration: reduce ? .zero : const .new(milliseconds: 220),
      builder: (context) {
        final dialog = CupertinoAlertDialog(
          title: title,
          content: content,
          confirmText: confirmText,
          cancelText: cancelText,
          isDestructiveAction: isDestructiveAction,
          onConfirm: onConfirm,
          onCancel: onCancel,
        );
        if (reduce) return dialog;
        final animation = ModalRoute.of(context)!.animation!;
        return ScaleTransition(
          scale: animation
              .drive(CurveTween(curve: modern ? Curves.easeOutBack : Curves.easeOutCubic))
              .drive(Tween<double>(begin: modern ? .88 : 1.08, end: 1)),
          child: dialog,
        );
      },
    );
    return result == true;
  }

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final contrast = MediaQuery.highContrastOf(context);
    final surface = Color(vars.isDark ? 0xff29292b : 0xfffafafa);
    final ink = vars.textColor;
    return DialogActions(
      onConfirm: onConfirm,
      onCancel: onCancel,
      builder: (context, actions) => Div(
        style: .new(
          width: '100%',
          borderRadius: .circular(modern ? 30 : 14),
          clipBehavior: .antiAlias,
          color: ink,
          bgColor: contrast ? surface : surface.withValues(alpha: modern ? .8 : .94),
          backdropFilter: contrast ? null : GlassSurface.fallback,
          boxShadow: modern && !contrast ? GlassSurface.reflections : null,
        ),
        child: Scroll(
          primary: false,
          children: [
            Padding(
              padding: const .all(20),
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                spacing: 5,
                children: [
                  Div(
                    semantics: const .new(header: true),
                    style: const .new(fontSize: 17, fontWeight: .w600, textAlign: .center),
                    child: title,
                  ),
                  if (content != null)
                    Div(
                      style: const .new(fontSize: 13, lineHeight: 1.35, textAlign: .center),
                      child: content,
                    ),
                ],
              ),
            ),
            // 滑选只覆盖操作区，不接管正文中滚轮和表单控件的手势。
            TouchActionScope(child: _buttons(context, actions, modern)),
          ],
        ),
      ),
    );
  }

  /// 窄屏和大字号下改为纵排。只替换正在等待的按钮内容，保留按钮的语义名称。
  Widget _buttons(BuildContext context, DialogActionsState actions, bool modern) {
    final vars = Div.of(context);
    final danger = Color(vars.isDark ? 0xffff453a : 0xffff3b30);
    final line = vars.textColor.withValues(alpha: .2);
    Widget button(bool confirm) {
      final label = confirm ? confirmText : cancelText;
      final waiting = confirm ? actions.confirming : actions.cancelling;
      final submit = confirm ? actions.confirm : actions.cancel;
      final destructive = confirm && isDestructiveAction;
      final Object child = waiting ? const CupertinoActivityIndicator(radius: 9) : label;
      if (modern) {
        return confirm
            ? CupertinoButton.filled(
                disabled: actions.busy,
                semanticLabel: label,
                style: .new(padding: .symmetric(horizontal: 8, vertical: 8), bgColor: destructive ? danger : null),
                onTap: (_) => submit(),
                child: child,
              )
            : CupertinoButton(
                disabled: actions.busy,
                semanticLabel: label,
                style: const .new(padding: .all(8)),
                onTap: (_) => submit(),
                child: child,
              );
      }
      return Button(
        inheritTheme: false,
        disabled: actions.busy,
        semanticLabel: label,
        style: .new(
          minHeight: 44,
          padding: const .all(8),
          textAlign: .center,
          fontSize: 17,
          fontWeight: confirm != isDestructiveAction ? .w600 : .w400,
          color: destructive ? danger : vars.primary,
          cursor: SystemMouseCursors.click,
          onTap: .new(bgColor: line),
          onDisabled: const .new(opacity: .45),
          onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2)),
        ),
        onTap: (_) => submit(),
        child: child,
      );
    }

    Widget action(bool confirm) => TouchAction(enabled: !actions.busy, child: button(confirm));

    final divider = Div(
      style: .new(width: '100%', height: .5, bgColor: line),
    );
    return Padding(
      padding: modern ? const .fromLTRB(12, 0, 12, 12) : .zero,
      child: LayoutBuilder(
        builder: (_, box) {
          final size = MediaQuery.textScalerOf(context).scale(17);
          final stacked = box.maxWidth < size * 12;
          return Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [
              if (!modern) divider,
              if (stacked) ...[
                action(true),
                if (modern) const SizedBox(height: 8) else divider,
                action(false),
              ] else
                IntrinsicHeight(
                  child: Row(
                    crossAxisAlignment: .stretch,
                    children: [
                      Expanded(child: action(false)),
                      if (modern) const SizedBox(width: 8) else Div(style: .new(width: .5, bgColor: line)),
                      Expanded(child: action(true)),
                    ],
                  ),
                ),
            ],
          );
        },
      ),
    );
  }
}
