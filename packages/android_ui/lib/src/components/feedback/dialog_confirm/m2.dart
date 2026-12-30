part of 'index.dart';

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
