part of 'index.dart';

extension on AndroidDialog {
  /// 标题和辅助文字分别使用 onSurface、onSurfaceVariant。自定义底色先合成再检查可读性。
  Widget _buildM3(BuildContext context) {
    final vars = Div.of(context);
    final local = vars.getStyle(Tokens.dialog, style)!.resolveEnvironment(context);
    final background = Color.alphaBlend(local.bgColor!, vars.currentBgColor);
    final ink = local.color ?? (background == vars.surfaceContainerHigh ? vars.textColor : vars.onFill(background));
    final body = local.color ?? AndroidContrast.readableInk(vars.iconColor, background, contrast: ink);
    return Dialog(
      title: title,
      footer: footer,
      dismissible: dismissible,
      footerInset: footer is DialogActionBar ? (footer as DialogActionBar).inset : null,
      style: Style(
        color: ink,
        iconColor: body,
        vars: {Tokens.currentColor: ink, Tokens.currentBgColor: background},
      ).merge(local),
      titleStyle: .new(
        padding: .fromLTRB(24, 24, 24, 0),
        fontSize: 24,
        lineHeight: 32 / 24,
        fontWeight: .w400,
        color: ink,
      ),
      bodyStyle: .new(fontSize: 14, lineHeight: 20 / 14, letterSpacing: .25, color: body),
      padding: .fromLTRB(24, title == null ? 24 : 16, 24, footer == null ? 24 : 0),
      child: child,
    );
  }
}
