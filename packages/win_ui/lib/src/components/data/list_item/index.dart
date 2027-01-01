import 'package:core_widgets/base_widgets.dart' show ListTileState;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../skin/index.dart';

part 'win7.dart';
part 'win10.dart';

/// Windows 列表行按外观和交互能力复用渐变及焦点框。
class WinListTileState extends ListTileState {
  static final _styles = Expando<Map<bool, Style>>();

  Style _defaults(ControlSkin skin) {
    final dark = skin.dark;
    final colors = skin.aero ? skin._win7Row : skin._win10Row;
    return .new(
      minHeight: 36,
      options: skin.edges.row,
      padding: .symmetric(horizontal: 8, vertical: 5),
      borderRadius: skin.edges.control,
      // 空闲行不画透明描边；仅有可见装饰时才需要换算物理坐标。
      onHover: widget.onTap == null ? null : .new(bgColor: .new(dark ? 0xff343a40 : 0xffe5f3ff)),
      // 按下与持久选中分离，抬起前不改变业务选择。只读展示行不暗示可激活。
      onTap: widget.onTap == null
          ? null
          : .new(
              bgColor: .new(dark ? 0xff315774 : 0xffb9ddfa),
              border: .all(borderColor: colors.edge),
              gradient: colors.pressed,
            ),
      onSelected: .new(
        bgColor: colors.fill,
        border: .all(borderColor: colors.edge),
        gradient: colors.selected,
      ),
      // 焦点框放在选择边框内侧。展示行不声明焦点变体，Tab 直接到下一项或行内控件。
      onFocusVisible: widget.onTap == null ? null : .new(outline: skin.focus.outline?.copyWith(outlineOffset: -2)),
      onDisabled: const .new(opacity: .48),
    );
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final variants = _styles[skin] ??= {};
    final appearance = variants[widget.onTap != null] ??= _defaults(skin);
    return buildListTile(style: appearance.merge(style), trailing: widget.trailing);
  }
}

typedef _RowColors = ({Color fill, Color edge, LinearGradient? pressed, LinearGradient? selected});
