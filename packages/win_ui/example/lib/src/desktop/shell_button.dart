import 'package:flutter/widgets.dart';
import 'package:win_ui/win_ui.dart';

/// 继承开始菜单或托盘当前前景色。内容宽度受真实面板约束而非整块桌面约束。
class const ShellButton({
  super.key,
  required final Widget child,
  required final VoidCallback onPressed,
  final String? label,
  final String? tooltip,
  final bool selected = false,
  final bool strong = false,
  final double height = 36,
  final double? width,
  final Color? fill,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final ink = DefaultTextStyle.of(context).style.color ?? const Color(0xffffffff);
    final tint = ink.computeLuminance() > .4 ? const Color(0xffffffff) : const Color(0xff000000);
    return LayoutBuilder(
      builder: (context, box) {
        final extent = width ?? (box.hasBoundedWidth ? box.maxWidth : null);
        return WinCommandButton(
          width: extent,
          height: height,
          onPressed: onPressed,
          semanticLabel: label,
          tooltip: tooltip,
          selected: selected,
          style: Style(
            color: ink,
            iconColor: ink,
            bgColor: fill ?? (selected ? tint.withValues(alpha: .21) : const Color(0x00000000)),
            onHover: Style(
              bgColor: fill == null ? tint.withValues(alpha: selected ? .25 : .13) : Color.lerp(fill, tint, .11),
            ),
            onTap: Style(bgColor: tint.withValues(alpha: .26)),
          ),
          child: SizedBox(
            width: extent,
            height: height,
            child: DefaultTextStyle.merge(
              style: TextStyle(color: ink, fontSize: 14, fontWeight: strong ? FontWeight.w600 : FontWeight.normal),
              overflow: TextOverflow.ellipsis,
              maxLines: 1,
              child: child,
            ),
          ),
        );
      },
    );
  }
}
