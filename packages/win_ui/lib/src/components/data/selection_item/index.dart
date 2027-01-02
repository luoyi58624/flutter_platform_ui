import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/style.dart' show Style;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

/// 由列表或网格统一管理焦点的选择面。首击确认即 [onSelect]，第二次按下即 [onOpen]，松手不重复选择。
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
    return .new(
      width: '100%',
      height: '100%',
      // 选择框占满网格，内部 Row 通常只占一行字的高度。由整块选择面居中，
      // 不能只让图标和文字在它们自己的小行里互相居中。
      alignment: AlignmentDirectional.centerStart,
      cursor: SystemMouseCursors.basic,
      userSelect: .none,
      // 网格按未取整的槽位分发事件，不能平移单项的命中边界。
      options: skin.edges.row,
      border: outlined ? .all(borderColor: skin.muted) : null,
      borderRadius: skin.edges.control,
      onHover: .new(
        bgColor: .new(skin.dark ? 0xff34414b : 0xffe5f3ff),
        border: .all(borderColor: .new(skin.dark ? 0xff406588 : 0xffcce8ff)),
      ),
      onSelected: .new(
        bgColor: fill,
        border: .all(borderColor: active ? border : skin.edge),
        onHover: .new(bgColor: .new(skin.dark ? 0xff2d567a : 0xffb9dcfa)),
      ),
    );
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final variants = _styles[skin] ??= {};
    final outlined = current && active && !selected;
    final defaults = variants[(active: active, outlined: outlined)] ??= _defaults(skin, outlined);
    // 视口会在同一位置换入新项目；旧回调既不能打开旧文件，也不能落到新项目上。
    bool valid() => context.mounted && identical(context.widget, this);

    return Div(
      selected: selected,
      style: defaults.merge(style),
      event: .new(
        config: onOpen != null ? const .new(ignoreDoubleTapDelay: true) : null,
        onTap: (e) {
          e.stopPropagation();
          if (valid() && !e.defaultPrevented) onSelect();
        },
        onDoubleTapDown: onOpen == null
            ? null
            : (e) {
                e.stopPropagation();
                // 打开后视口可能已切换目录，不能再从旧项目起拖或补发单击。
                if (valid() && !e.defaultPrevented && e.eagerGesture(cancelSelfTap: true)) onOpen!();
              },
        onSecondaryTap: onContextMenu == null
            ? null
            : (e) {
                e.stopPropagation();
                if (valid() && !e.defaultPrevented) onContextMenu!(e.globalPosition);
              },
      ),
      semantics: .new(
        container: true,
        selected: selected,
        label: semanticLabel,
        onTap: () {
          if (valid()) (onOpen ?? onSelect)();
        },
      ),
      child: semanticLabel == null ? child : ExcludeSemantics(child: child),
    );
  }
}
