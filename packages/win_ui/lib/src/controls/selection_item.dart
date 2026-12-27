import 'package:core_widgets/cores.dart' show Div, Semantics;
import 'package:core_widgets/event.dart' show Event, EventConfig;
import 'package:core_widgets/style.dart' show Style, Border;
import 'package:flutter/widgets.dart' hide Border, Semantics;

import 'skin.dart';

/// 由列表或网格统一管理焦点的选择面。首击立即 [onSelect]，双击只追加一次 [onOpen]。
/// 不给每个项目创建 Tab 落点，键盘漫游由容器完成。读屏激活优先使用 [onOpen]。
class const WinSelectionItem({
  super.key,
  required final Widget child,
  required final VoidCallback onSelect,
  final VoidCallback? onOpen,
  final ValueChanged<Offset>? onContextMenu,
  final bool selected = false,
  final bool current = false,
  final bool active = true,
  final String? semanticLabel,
  final Style? style,
}) extends StatelessWidget {
  /// 缓存纯样式，不让单元格回调、局部覆盖或数据进入外观共享范围。
  static final _styles = Expando<Map<({bool active, bool outlined}), Style>>();

  Style _defaults(ControlSkin skin, bool outlined) {
    final fill = Color(skin.dark ? (active ? 0xff214865 : 0xff444444) : (active ? 0xffcce8ff : 0xffe5e5e5));
    final border = Color(skin.dark ? 0xff429ce3 : 0xff99d1ff);
    final outline = outlined ? skin.muted : const Color(0x00000000);
    return Style(
      width: '100%',
      height: '100%',
      // 选择框占满网格，内部 Row 通常只占一行字的高度。由整块选择面居中，
      // 不能只让图标和文字在它们自己的小行里互相居中。
      alignment: AlignmentDirectional.centerStart,
      cursor: SystemMouseCursors.basic,
      userSelect: .none,
      // 网格按未取整的槽位分发事件，不能平移单项的命中边界。
      options: .new(physicalPixels: true, isAntiAlias: skin.aero),
      border: Border.all(borderColor: outline),
      borderRadius: skin.aero ? BorderRadius.circular(3) : null,
      onHover: Style(
        bgColor: Color(skin.dark ? 0xff34414b : 0xffe5f3ff),
        border: Border.all(borderColor: Color(skin.dark ? 0xff406588 : 0xffcce8ff)),
      ),
      onSelected: Style(
        bgColor: fill,
        border: Border.all(borderColor: active ? border : skin.edge),
        onHover: Style(bgColor: Color(skin.dark ? 0xff2d567a : 0xffb9dcfa)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final variants = _styles[skin] ??= {};
    final outlined = current && active && !selected;
    final defaults = variants[(active: active, outlined: outlined)] ??= _defaults(skin, outlined);
    return Div(
      selected: selected,
      style: defaults.merge(style),
      event: Event(
        config: onOpen != null ? const EventConfig(ignoreDoubleTapDelay: true) : null,
        onTap: (e) {
          e.stopPropagation();
          if (onOpen == null || e.tapCount <= 1) onSelect();
        },
        onDoubleTap: onOpen == null
            ? null
            : (e) {
                e.stopPropagation();
                onOpen!();
              },
        onSecondaryTap: onContextMenu == null
            ? null
            : (e) {
                e.stopPropagation();
                onContextMenu!(e.globalPosition);
              },
      ),
      semantics: Semantics(container: true, selected: selected, label: semanticLabel, onTap: onOpen ?? onSelect),
      child: semanticLabel == null ? child : ExcludeSemantics(child: child),
    );
  }
}
