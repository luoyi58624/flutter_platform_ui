import 'package:core_widgets/base_widgets.dart'
    show Button, Dialog, DialogActionCallback, DialogActions, TokenExt, Divider;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../app/index.dart';
import '../../components/feedback/activity_indicator/index.dart';
import '../../components/skin/index.dart';
import '../../menus/popover/index.dart';

part 'ios18.dart';
part 'ios26.dart';

typedef _DialogSkin = ({
  Curve curve,
  bool emphasizeCancel,
  EdgeInsets padding,
  Widget? top,
  Widget betweenRows,
  Widget betweenColumns,
});

extension on ControlSkin {
  _DialogSkin get _dialog => liquid ? _ios26 : _ios18;
}

/// 确认或取消用 [show]；自定义路由直接传入一组 [actions] 决定关闭和返回值。
class const IosAlertDialog._(
  /// 标题与可选说明，可以是文字或自定义组件。
  final Object title,
  final Object? content,

  /// 非空操作列表，按声明顺序排列。
  final List<IosDialogAction> actions,
  final bool _confirmation, {
  super.key,
}) extends StatefulWidget {
  /// 自定义操作。两项优先横排，其余或放不下时改为纵排。
  const IosAlertDialog({Key? key, required Object title, Object? content, required List<IosDialogAction> actions})
    : this._(title, content, actions, false, key: key);

  /// 确认成功才返回 true。取消、遮罩关闭、系统返回均返回 false。
  ///
  /// onConfirm、onCancel 可异步否决关闭；等待时两个操作和返回手势都会锁定。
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
    final skin = ControlSkin.of(context);
    final reduce = MediaQuery.maybeDisableAnimationsOf(context) == true;
    final dialog = DialogActions(
      onConfirm: onConfirm,
      onCancel: onCancel,
      builder: (context, state) {
        IosDialogAction button(bool confirm) {
          final text = confirm ? confirmText : cancelText;
          final waiting = confirm ? state.confirming : state.cancelling;
          return IosDialogAction(
            semanticLabel: text,
            isDefaultAction: isDestructiveAction
                ? !confirm && ControlSkin.of(context)._dialog.emphasizeCancel
                : confirm,
            isDestructiveAction: confirm && isDestructiveAction,
            onPressed: state.busy
                ? null
                : confirm
                ? state.confirm
                : state.cancel,
            child: waiting ? const IosActivityIndicator(radius: 9) : text,
          );
        }

        return IosAlertDialog._(title, content, [button(false), button(true)], true);
      },
    );
    final result = await Dialog.show<bool>(
      context,
      dismissible: dismissible,
      barrierLabel: cancelText,
      useRootNavigator: useRootNavigator,
      constraints: .new(maxWidth: skin.dialogWidth),
      insetPadding: const .all(16),
      modalColor: const .new(0x66000000),
      duration: reduce ? .zero : const .new(milliseconds: 220),
      builder: (context) {
        if (reduce) return dialog;
        final animation = ModalRoute.of(context)!.animation!;
        return ScaleTransition(
          scale: animation
              .drive(CurveTween(curve: skin._dialog.curve))
              .drive(Tween<double>(begin: skin.dialogScale, end: 1)),
          child: dialog,
        );
      },
    );
    return result == true;
  }

  @override
  State<IosAlertDialog> createState() => _AlertBodyState();
}

/// 对话框操作。由回调负责是否关闭路由，因此既可返回业务值，也能就地更新内容。
///
/// 回调为空时禁止滑选、按键和读屏激活。
class const IosDialogAction({
  super.key,

  /// 标题、图标或自定义内容。
  required final Object child,

  /// 若要带值退出，在当前路由的上下文中调用 Navigator.pop。
  required final VoidCallback? onPressed,

  /// 推荐操作强调显示，破坏性操作使用警示色。
  final bool isDefaultAction = false,
  final bool isDestructiveAction = false,

  /// 是否在打开时聚焦，以及读屏使用的本地化名称。
  final bool autofocus = false,
  final String? semanticLabel,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final danger = IosColors.systemRed.resolveFrom(context);
    final enabled = onPressed != null;
    void press(TapEventDetails event) {
      // 避免快速连点退出正在反向过渡的弹窗下面的页面。
      if (!context.mounted || ModalRoute.isCurrentOf(context) == false) return;
      (context.widget as IosDialogAction).onPressed?.call();
    }

    final button = skin.liquid
        ? _glassButton(danger, enabled, press)
        : _classicButton(Div.of(context), danger, enabled, press);
    return TouchAction(enabled: enabled, child: button);
  }
}

class _AlertBodyState extends State<IosAlertDialog> {
  final _scroll = GlobalKey<ScrollState>();

  @override
  Widget build(BuildContext context) {
    if (widget.actions.isEmpty) throw ArgumentError.value(widget.actions, 'actions', '至少需要一个操作');
    final appearance = ControlSkin.of(context)._dialog;
    return IosPopupSurface(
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
            child: Padding(
              padding: appearance.padding,
              child: LayoutBuilder(
                builder: (_, box) {
                  final actions = widget.actions;
                  final stacked = actions.length != 2 || box.maxWidth < MediaQuery.textScalerOf(context).scale(17) * 12;
                  final order = stacked && widget._confirmation ? actions.reversed.toList() : actions;
                  return Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .stretch,
                    children: [
                      ?appearance.top,
                      if (stacked)
                        for (final (i, action) in order.indexed) ...[if (i > 0) appearance.betweenRows, action]
                      else
                        IntrinsicHeight(
                          child: Row(
                            crossAxisAlignment: .stretch,
                            children: [
                              Expanded(child: actions.first),
                              appearance.betweenColumns,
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
