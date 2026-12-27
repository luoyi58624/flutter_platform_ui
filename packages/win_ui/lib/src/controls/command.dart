import 'package:core_widgets/base_widgets.dart' as base show Button, Tooltip;
import 'package:core_widgets/cores.dart' show PopupPlacement;
import 'package:core_widgets/style.dart' as core show Border, Style;
import 'package:flutter/widgets.dart';

import 'skin.dart';
import 'symbol.dart';

/// 方角、细边框的 Windows 悬停提示，使用基础浮层的避让、延时及键盘关闭行为。
class const WinTooltip({
  super.key,
  required final String message,
  required final Widget child,
  final PopupPlacement placement = .top,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    return base.Tooltip(
      message: message,
      placement: placement,
      spacing: 5,
      arrow: false,
      style: core.Style(
        padding: const EdgeInsets.symmetric(horizontal: 6, vertical: 3),
        bgColor: Color(
          skin.dark
              ? 0xff303030
              : skin.aero
              ? 0xffffffec
              : 0xfff9f9f9,
        ),
        color: skin.ink,
        fontSize: 12,
        lineHeight: 1.3,
        borderRadius: BorderRadius.zero,
        border: core.Border.all(borderColor: skin.edge),
      ),
      child: child,
    );
  }
}

/// 工具栏、标题栏与导航栏使用的平面命令按钮。未提供 [onPressed] 时禁用。
///
/// [child] 接受文字、IconData 或自定义组件。事件和键盘按压由基础按钮统一处理。
class const WinCommandButton({
  super.key,
  required final Object child,
  final VoidCallback? onPressed,
  final String? tooltip,
  final String? semanticLabel,
  final bool selected = false,
  final FocusNode? focusNode,
  final double? width,
  final double? height,
  final core.Style? style,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final appearance = core.Style(
      width: width,
      height: height,
      padding: width == null ? const EdgeInsets.symmetric(horizontal: 8) : EdgeInsets.zero,
      bgColor: selected ? Color(skin.dark ? 0xff284965 : 0xffcce8ff) : null,
      color: skin.ink,
      iconColor: skin.ink,
      iconSize: 16,
      fontSize: 13,
      lineHeight: 1.25,
      userSelect: .none,
      cursor: SystemMouseCursors.basic,
      onHover: core.Style(bgColor: Color(skin.dark ? 0x22ffffff : 0x18000000)),
      onTap: core.Style(bgColor: Color(skin.dark ? 0x3dffffff : 0x30000000)),
      onDisabled: const core.Style(opacity: .42),
      onFocusVisible: core.Style(outline: skin.focus.outline?.copyWith(outlineOffset: -2)),
    ).merge(style);
    Widget button = base.Button(
      disabled: onPressed == null,
      onTap: onPressed == null ? null : (_) => onPressed!(),
      semanticLabel: semanticLabel ?? (child is! String ? tooltip : null),
      focusNode: focusNode,
      style: appearance,
      child: child,
    );
    if (selected) button = Semantics(selected: true, child: button);
    if (tooltip != null) button = WinTooltip(message: tooltip!, child: button);
    return button;
  }
}

/// Windows 任务对话框中带说明的命令链接。标题、图标、说明共用一个焦点与点击区域。
///
/// 与工具栏的 [WinCommandButton] 不同，它铺满可用宽度、随文本换行增高，
/// 未提供 [leading] 时使用经典绿色箭头。未提供 [onPressed] 则禁用。
class const WinCommandLink({
  super.key,
  required final String title,
  final String? note,
  final Widget? leading,
  final VoidCallback? onPressed,
  final bool autofocus = false,
  final FocusNode? focusNode,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final titleColor = skin.contrast ? skin.ink : Color(skin.dark ? 0xff8fd2ff : 0xff003399);
    final frame = core.Border.all(borderColor: skin.contrast ? skin.ink : Color(skin.dark ? 0xff607a8c : 0xffa4c9e6));
    return base.Button(
      block: true,
      autofocus: autofocus,
      focusNode: focusNode,
      disabled: onPressed == null,
      onTap: onPressed == null ? null : (_) => onPressed!(),
      semanticLabel: note == null ? title : '$title，$note',
      style: core.Style(
        alignment: .centerLeft,
        minHeight: 44,
        padding: const EdgeInsets.symmetric(horizontal: 10, vertical: 8),
        border: core.Border.all(borderColor: const Color(0x00000000)),
        borderRadius: BorderRadius.circular(skin.aero ? 4 : 1),
        cursor: SystemMouseCursors.basic,
        userSelect: .none,
        onHover: core.Style(border: frame, bgColor: Color(skin.dark ? 0xff354857 : 0xffedf7ff)),
        onTap: core.Style(border: frame, bgColor: Color(skin.dark ? 0xff25435b : 0xffcce8ff)),
        onFocusVisible: skin.focus,
        onDisabled: const core.Style(opacity: .5),
      ),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: const EdgeInsetsDirectional.only(top: 2, end: 10),
              child:
                  leading ??
                  WinIcon(
                    .forward,
                    size: 18,
                    color: skin.contrast ? skin.ink : Color(skin.dark ? 0xff8fdf91 : 0xff378432),
                  ),
            ),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: TextStyle(color: titleColor, fontSize: 16, height: 1.35)),
                  if (note != null) ...[
                    const SizedBox(height: 3),
                    Text(note!, style: TextStyle(color: skin.ink, fontSize: 12, height: 1.4)),
                  ],
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }
}
