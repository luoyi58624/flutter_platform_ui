import 'package:core_widgets/base_widgets.dart' as base show Button, Tooltip;
import 'package:core_widgets/cores.dart' show Div, PopupPlacement, Text;
import 'package:core_widgets/style.dart' as core show Border, Style;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';
import '../symbol/index.dart';

part 'win7.dart';
part 'win10.dart';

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
      style: skin.aero ? skin._win7Tip : skin._win10Tip,
      child: child,
    );
  }
}

/// 工具栏、标题栏与导航栏使用的平面命令按钮。未提供 [onPressed] 时禁用。
///
/// [child] 接受文字、IconData 或自定义组件。事件和键盘按压沿用基础按钮的事件配置。
/// [selected] 是持久选中态，不替换按钮或其焦点。可通过 [style] 的 onSelected 覆盖。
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
    final activate = onPressed;
    // 日历、任务栏会接管整个背景（包括透明背景），不能用工具栏默认选中色再盖一层。
    final ownFill = style?.bgColor != null || style?.onSelected?.bgColor != null;
    final appearance = core.Style(
      options: style?.borderRadius == null && style?.boxShadow == null ? skin.lines : null,
      alignment: .center,
      widthFactor: 1,
      heightFactor: 1,
      width: width,
      height: height,
      padding: width == null ? const .symmetric(horizontal: 8) : .zero,
      color: skin.ink,
      iconColor: skin.ink,
      iconSize: 16,
      fontSize: 13,
      lineHeight: 1.25,
      userSelect: .none,
      cursor: SystemMouseCursors.basic,
      onHover: .new(bgColor: .new(skin.dark ? 0x22ffffff : 0x18000000)),
      onTap: .new(bgColor: .new(skin.dark ? 0x3dffffff : 0x30000000)),
      onSelected: ownFill
          ? null
          : .new(
              bgColor: .new(skin.dark ? 0xff214865 : 0xffcce8ff),
              onHover: .new(bgColor: style?.onHover?.bgColor ?? .new(skin.dark ? 0xff2d567a : 0xffb9dcfa)),
              onTap: .new(bgColor: style?.onTap?.bgColor ?? .new(skin.dark ? 0xff355f81 : 0xffa6d2f5)),
            ),
      onDisabled: const .new(opacity: .42),
      onFocusVisible: .new(outline: skin.focus.outline?.copyWith(outlineOffset: -2)),
    ).merge(style);
    // 与普通按钮共用 Enter / Space 约定，把选中位和语义放在同一个稳定的渲染节点上。
    Widget button = Div(
      selected: selected,
      disabled: activate == null,
      event: base.Button.wrapEvent(onTap: activate == null ? null : (_) => activate()),
      semantics: .new(
        container: true,
        mergeDescendants: true,
        button: true,
        enabled: activate != null,
        label: semanticLabel ?? (child is! String ? tooltip : null),
        selected: selected ? true : null,
        onTap: activate,
      ),
      focusNode: focusNode,
      style: appearance,
      child: child,
    );
    if (tooltip != null) button = WinTooltip(message: tooltip!, child: button);
    return button;
  }
}

/// Windows 任务对话框中带说明的命令链接。标题、图标、说明共用一个焦点与点击区域。
///
/// 与工具栏的 [WinCommandButton] 不同，它铺满可用宽度、随文本换行增高，
/// 未提供 [leading] 时使用系统箭头。未提供 [onPressed] 则禁用。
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
    final classic = skin.classic;
    final normal = classic && !skin.dark ? const Color(0xff0078d7) : skin.link;
    final titleColor = skin.contrast
        ? skin.ink
        : classic
        ? normal
        : Color(skin.dark ? 0xff8fd2ff : 0xff003399);
    final frame = core.Border.all(borderColor: skin.contrast ? skin.ink : Color(skin.dark ? 0xff607a8c : 0xffb9d7fc));
    // 原生命令链接的边框按物理像素绘制；高分屏使用小号箭头，正文跟随系统字号。
    final dense = classic && MediaQuery.devicePixelRatioOf(context) >= 1.5;
    final arrowSize = dense ? 15.0 : 20.0;
    final activation = base.Button.wrapEvent(onTap: onPressed == null ? null : (_) => onPressed!());
    return Div(
      autofocus: autofocus,
      focusNode: focusNode,
      disabled: onPressed == null,
      event: activation,
      semantics: base.Button.wrapSemantics(
        disabled: onPressed == null,
        label: note == null ? title : '$title，$note',
        onTap: activation?.onTap,
      ),
      style: core.Style(
        width: '100%',
        heightFactor: 1,
        alignment: .centerLeft,
        minHeight: 44,
        options: classic ? ControlSkin.nativeEdges : null,
        padding: classic
            ? .symmetric(horizontal: dense ? 5 : 6, vertical: dense ? 5 : 10)
            : const .symmetric(horizontal: 10, vertical: 8),
        border: core.Border.all(borderColor: const Color(0x00000000)),
        borderRadius: skin.aero ? skin._win7Link : skin._win10Link,
        cursor: SystemMouseCursors.basic,
        userSelect: .none,
        onHover: core.Style(border: frame, bgColor: Color(skin.dark ? 0xff354857 : 0xffedf7ff)),
        onTap: core.Style(border: frame, bgColor: Color(skin.dark ? 0xff25435b : 0xffcce8ff)),
        onFocus: classic ? .new(border: frame) : null,
        onFocusVisible: skin.focus,
        onDisabled: const core.Style(opacity: .5),
      ),
      child: ExcludeSemantics(
        child: Row(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(
                top: dense ? 3 : 1,
                end: classic
                    ? dense
                          ? 4
                          : 6
                    : 10,
              ),
              child:
                  leading ??
                  WinIcon(
                    Directionality.of(context) == .rtl ? .back : .forward,
                    size: classic ? arrowSize : 18,
                    color: classic || skin.contrast ? titleColor : .new(skin.dark ? 0xff8fdf91 : 0xff378432),
                  ),
            ),
            Flexible(
              child: Column(
                mainAxisSize: MainAxisSize.min,
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  Text(title, style: .new(color: titleColor, fontSize: 16, lineHeight: 1.35)),
                  if (note != null) ...[
                    if (!classic) const SizedBox(height: 3),
                    Text(note!, style: .new(color: classic ? titleColor : skin.ink, fontSize: 12, lineHeight: 1.4)),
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

extension on ControlSkin {
  core.Style _tip(Color background) => .new(
    options: classic ? ControlSkin.nativeEdges : null,
    padding: const .symmetric(horizontal: 6, vertical: 3),
    bgColor: background,
    color: ink,
    fontSize: 12,
    lineHeight: 1.3,
    borderRadius: .zero,
    border: .all(borderColor: edge),
  );
}
