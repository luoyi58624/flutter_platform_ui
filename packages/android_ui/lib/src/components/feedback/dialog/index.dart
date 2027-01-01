import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show DialogState;

import '../../../commons/contrast.dart';

/// 内置确认栏按当前版本设置布局留白，不影响自定义 footer。
class DialogActionBar extends PreferredSize {
  const DialogActionBar({super.key, required super.preferredSize, required super.child, required this.inset});

  /// 按钮上下各自保留的间距。
  final double inset;
}

/// M2 和 M3 只决定面板、标题和正文的外观，布局交给公共对话框。
class AndroidDialogState extends DialogState {
  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final m3 = context.useM3;
    final local = vars.getStyle(Tokens.dialog, widget.style)?.resolveEnvironment(context);
    final bg = local?.bgColor ?? (m3 ? vars.surfaceContainerHigh : vars.cardColor);
    final surface = Color.alphaBlend(bg, vars.currentBgColor);
    final ink =
        local?.color ??
        (m3
            ? surface == vars.surfaceContainerHigh
                  ? vars.textColor
                  : vars.onFill(surface)
            : AndroidContrast.prefersBlack(surface.computeLuminance())
            ? black
            : white);
    final body =
        local?.color ??
        AndroidContrast.readableInk(m3 ? vars.iconColor : ink.withValues(alpha: .60), surface, contrast: ink);
    final edge = m3 ? 24.0 : 18.0;
    final footer = widget.footer;
    return buildDialog(
      footerInset: footer is DialogActionBar ? footer.inset : null,
      style: Style(
        bgColor: bg,
        color: ink,
        iconColor: m3 ? body : ink,
        vars: {Tokens.currentColor: ink, Tokens.currentBgColor: surface},
        borderRadius: m3 || local?.clipPath != null ? null : .circular(4),
      ).merge(local),
      titleStyle: .new(
        padding: .fromLTRB(24, edge, 24, 0),
        fontSize: m3 ? 24 : 20,
        fontWeight: m3 ? .w400 : .w500,
        lineHeight: m3 ? 32 / 24 : 1.4,
        color: ink,
      ),
      bodyStyle: .new(
        minHeight: m3 ? null : 48,
        fontSize: 14,
        lineHeight: 20 / 14,
        letterSpacing: m3 ? .25 : null,
        color: body,
      ),
      padding: .fromLTRB(
        24,
        widget.title == null
            ? edge
            : m3
            ? 16
            : 8,
        24,
        footer == null ? edge : 0,
      ),
    );
  }
}
