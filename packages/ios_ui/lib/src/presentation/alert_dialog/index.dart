import 'package:core_widgets/base_widgets.dart' show Button, Dialog, DialogActionCallback, DialogActions;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../app/index.dart';
import '../../components/basic/accessories/index.dart';
import '../../components/basic/button/index.dart';
import '../../components/feedback/activity_indicator/index.dart';
import '../../menus/popover/index.dart';

/// 使用 [show] 打开双操作确认框，或提供 [actions] 放到自定义对话框路由中。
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
    this.actions,
  }) : assert(actions == null || onConfirm == null && onCancel == null);

  /// 非空的自定义操作列表，替代内置的确认和取消按钮。关闭方式与返回值由各操作决定。
  final List<CupertinoDialogAction>? actions;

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
    final custom = actions;
    if (custom != null) {
      if (custom.isEmpty) throw ArgumentError.value(custom, 'actions', '至少需要一个操作');
      return _AlertBody(title: title, content: content, actions: custom);
    }
    return DialogActions(
      onConfirm: onConfirm,
      onCancel: onCancel,
      builder: (context, state) {
        CupertinoDialogAction button(bool confirm) {
          final text = confirm ? confirmText : cancelText;
          final waiting = confirm ? state.confirming : state.cancelling;
          return CupertinoDialogAction(
            semanticLabel: text,
            isDefaultAction: isDestructiveAction
                ? !confirm && CupertinoComponents.of(context).version == .ios18
                : confirm,
            isDestructiveAction: confirm && isDestructiveAction,
            onPressed: state.busy
                ? null
                : confirm
                ? state.confirm
                : state.cancel,
            child: waiting ? const CupertinoActivityIndicator(radius: 9) : text,
          );
        }

        return _AlertBody(title: title, content: content, actions: [button(false), button(true)], confirmation: true);
      },
    );
  }
}

/// 对话框操作。由回调负责是否关闭路由，因此既可返回业务值，也能就地更新内容。
class CupertinoDialogAction extends StatelessWidget {
  /// 回调为空时禁止滑选、按键和读屏激活。
  const CupertinoDialogAction({
    super.key,
    required this.child,
    required this.onPressed,
    this.isDefaultAction = false,
    this.isDestructiveAction = false,
    this.autofocus = false,
    this.semanticLabel,
  });

  /// 标题、图标或自定义内容。
  final Object child;

  /// 若要带值退出，在当前路由的上下文中调用 Navigator.pop。
  final VoidCallback? onPressed;

  /// 推荐操作强调显示，破坏性操作使用警示色。
  final bool isDefaultAction, isDestructiveAction;

  /// 是否在打开时聚焦，以及读屏使用的本地化名称。
  final bool autofocus;
  final String? semanticLabel;

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final danger = CupertinoColors.systemRed.resolveFrom(context);
    final enabled = onPressed != null;
    void press(TapEventDetails event) {
      // 避免快速连点退出正在反向过渡的弹窗下面的页面。
      if (ModalRoute.isCurrentOf(context) != false) onPressed?.call();
    }

    final Widget button;
    if (modern) {
      button = isDefaultAction || isDestructiveAction
          ? CupertinoButton.filled(
              disabled: !enabled,
              autofocus: autofocus,
              semanticLabel: semanticLabel,
              style: .new(padding: const .all(8), bgColor: isDestructiveAction ? danger : null),
              onTap: press,
              child: child,
            )
          : CupertinoButton(
              disabled: !enabled,
              autofocus: autofocus,
              semanticLabel: semanticLabel,
              style: const .new(padding: .all(8)),
              onTap: press,
              child: child,
            );
    } else {
      button = Button(
        inheritTheme: false,
        disabled: !enabled,
        autofocus: autofocus,
        semanticLabel: semanticLabel,
        style: .new(
          minHeight: 44,
          padding: const .all(8),
          textAlign: .center,
          fontSize: 17,
          fontWeight: isDefaultAction ? .w600 : .w400,
          color: isDestructiveAction ? danger : vars.primary,
          cursor: SystemMouseCursors.click,
          onTap: .new(bgColor: vars.textColor.withValues(alpha: .16)),
          onDisabled: const .new(opacity: .45),
          onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2)),
        ),
        onTap: press,
        child: child,
      );
    }
    return TouchAction(enabled: enabled, child: button);
  }
}

/// 两项可横排，三项以上或大字号纵排。仅当内容可滚动时才需要长按进入滑选。
class _AlertBody extends StatefulWidget {
  const _AlertBody({required this.title, required this.content, required this.actions, this.confirmation = false});

  final Object title;
  final Object? content;
  final List<CupertinoDialogAction> actions;
  final bool confirmation;

  @override
  State<_AlertBody> createState() => _AlertBodyState();
}

class _AlertBodyState extends State<_AlertBody> {
  final _scroll = GlobalKey<ScrollState>();

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    return CupertinoPopupSurface(
      style: const .new(width: '100%'),
      child: Scroll(
        key: _scroll,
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
                  child: widget.title,
                ),
                if (widget.content != null)
                  Div(
                    style: const .new(fontSize: 13, lineHeight: 1.35, textAlign: .center),
                    child: widget.content,
                  ),
              ],
            ),
          ),
          // 不覆盖正文，避免接管滚轮和表单控件的手势。
          TouchActionScope(
            scrollKey: _scroll,
            allowMouseDrag: true,
            child: Padding(
              padding: modern ? const .fromLTRB(12, 0, 12, 12) : .zero,
              child: LayoutBuilder(
                builder: (_, box) {
                  final actions = widget.actions;
                  final stacked = actions.length != 2 || box.maxWidth < MediaQuery.textScalerOf(context).scale(17) * 12;
                  final order = stacked && widget.confirmation ? actions.reversed.toList() : actions;
                  return Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .stretch,
                    children: [
                      if (!modern) const CupertinoDivider(),
                      if (stacked)
                        for (final (i, action) in order.indexed) ...[
                          if (i > 0) modern ? const SizedBox(height: 8) : const CupertinoDivider(),
                          action,
                        ]
                      else
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: .stretch,
                            children: [
                              Expanded(child: actions.first),
                              if (modern) const SizedBox(width: 8) else const CupertinoDivider(vertical: true),
                              Expanded(child: actions.last),
                            ],
                          ),
                        ),
                    ],
                  );
                },
              ),
            ),
          ),
        ],
      ),
    );
  }
}
