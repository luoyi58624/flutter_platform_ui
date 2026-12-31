import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show DialogActionCallback, DialogActions, DialogActionsState;

import '../../basic/button/index.dart';
import '../dialog/index.dart';

part 'm2.dart';
part 'm3.dart';

/// 带确认/取消操作的 Material 对话框。
///
/// 只负责组合按钮外观，异步状态、防重入和关闭门禁由基础 DialogActions 统一管理。
class const AndroidDialogConfirm({
  super.key,
  required final Object child,
  final Object? title,

  /// 确认按钮内容，null 隐藏按钮。
  final Object? confirmText = '确定',

  /// 取消按钮内容，null 隐藏按钮。
  final Object? cancelText = '取消',

  /// 确认按钮的语义色，默认 primary；取消按钮始终为 primary 文本按钮。
  final ThemeType type = .primary,

  /// 返回 false 否决关闭；Future 未完成时确认按钮加载，取消按钮禁用。
  final DialogActionCallback? onConfirm,

  /// 返回 false 否决关闭；Future 未完成时取消按钮加载，确认按钮禁用。
  final DialogActionCallback? onCancel,

  /// 面板实例样式，与 AndroidDialog 保持一致。
  final Style? style,

  /// 静止时是否允许遮罩/返回键关闭；等待操作期间始终阻止用户关闭。
  final bool dismissible = true,
}) extends StatelessWidget {
  /// 从对话框正文触发同一套确认或取消逻辑，例如在输入法完成键上调用 `of(context).confirm()`。
  static DialogActionsState of(BuildContext context) => DialogActions.of(context);

  /// 展示确认框，仅确认获准关闭时返回 true；取消、遮罩或返回键均返回 false。
  ///
  /// 回调抛错时恢复按钮状态并把异常交给调用方的异步错误处理器，不自动关闭。
  static Future<bool> show(
    BuildContext context, {
    required Object child,
    Object? title,
    Object? confirmText = '确定',
    Object? cancelText = '取消',
    ThemeType type = .primary,
    DialogActionCallback? onConfirm,
    DialogActionCallback? onCancel,
    Style? style,
    bool dismissible = true,
    AxisDirection? placement,
    Color? modalColor,
    bool ignoreModalPointer = false,
    bool useRootNavigator = false,
    String? barrierLabel,
    RouteSettings? settings,
  }) async =>
      await AndroidDialog.show<bool>(
        context,
        placement: placement,
        dismissible: dismissible,
        modalColor: modalColor,
        ignoreModalPointer: ignoreModalPointer,
        useRootNavigator: useRootNavigator,
        barrierLabel: barrierLabel,
        settings: settings,
        builder: (_) => AndroidDialogConfirm(
          title: title,
          confirmText: confirmText,
          cancelText: cancelText,
          type: type,
          onConfirm: onConfirm,
          onCancel: onCancel,
          style: style,
          dismissible: dismissible,
          child: child,
        ),
      ) ==
      true;

  @override
  Widget build(BuildContext context) => DialogActions(
    onConfirm: onConfirm,
    onCancel: onCancel,
    builder: (context, actions) => LayoutBuilder(
      builder: (context, box) {
        // 横屏键盘上方高度紧张时，让文字优先使用横向空间；按钮热区仍至少 64×48。
        // 月历、时钟等自管滚动的选择面板有自己的网格遍历顺序，不把其操作提前排到正文之前。
        final panel = title == null && child is Scroll;
        final compact = !panel && box.maxHeight < 176;
        final theme = Div.of(context)
            .getVar<ButtonThemeData>(Tokens.button)!
            .merge(style?.vars?[Tokens.button] as ButtonThemeData?);
        final m3 = context.useM3;
        final inset = compact
            ? 4.0
            : m3
            ? _m3ActionInset(box, panel)
            : _m2ActionInset(theme.height!);
        var rowHeight = theme.height!.clamp(48.0, double.infinity);
        if (compact) {
          final size = MediaQuery.textScalerOf(context).scale(theme.fontSize!);
          final room = box.maxWidth - 24;
          bool wraps(Object? text) => text is String && text.length * size > room;
          // 只提供视口下限提示；实际按钮仍按字号、文字和主题自然布局。
          if (wraps(cancelText) || wraps(confirmText)) rowHeight = (size * 2.5).clamp(rowHeight, double.infinity);
        }
        final controls = Wrap(
          alignment: .end,
          spacing: 8,
          runSpacing: 8,
          crossAxisAlignment: .center,
          children: [
            if (cancelText != null)
              _action(
                compact: compact,
                child: cancelText!,
                type: .primary,
                loading: actions.cancelling,
                onPressed: actions.confirming ? null : actions.cancel,
              ),
            if (confirmText != null)
              _action(
                compact: compact,
                child: confirmText!,
                type: type,
                loading: actions.confirming,
                onPressed: actions.cancelling ? null : actions.confirm,
              ),
          ],
        );
        return AndroidDialog(
          title: title,
          style: style,
          dismissible: dismissible,
          footer: confirmText == null && cancelText == null
              ? null
              : DialogActionBar(
                  preferredSize: .fromHeight(rowHeight),
                  inset: inset,
                  child: panel
                      ? controls
                      : FocusTraversalGroup(
                          policy: WidgetOrderTraversalPolicy(),
                          child: m3 && !compact
                              ? Padding(padding: const .symmetric(horizontal: 16), child: controls)
                              : controls,
                        ),
                ),
          child: child,
        );
      },
    ),
  );
}

extension on AndroidDialogConfirm {
  /// 让操作区的 48 像素都可点击，但不拉伸文字按钮的悬停背景和波纹。
  Widget _action({
    required bool compact,
    required Object child,
    required ThemeType type,
    required bool loading,
    required VoidCallback? onPressed,
  }) => Focus(
    canRequestFocus: false,
    includeSemantics: false,
    onFocusChange: (focused) {
      if (!focused) return;
      final node = FocusManager.instance.primaryFocus;
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = node?.context;
        if (target == null || !target.mounted || !node!.hasPrimaryFocus) return;
        final render = target.findRenderObject();
        if (render != null && render.attached) render.showOnScreen(rect: render.paintBounds.inflate(3));
      });
    },
    child: AndroidButton(
      variant: .text,
      minTapHeight: 48,
      style: compact ? const .new(padding: .symmetric(horizontal: 4)) : null,
      type: type,
      loading: loading,
      disabled: onPressed == null,
      onTap: (_) => onPressed?.call(),
      child: child,
    ),
  );
}
