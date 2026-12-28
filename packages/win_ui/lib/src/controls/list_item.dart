import 'package:core_widgets/base_widgets.dart' show ListTile;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'skin.dart';

/// Windows 列表行。基础行管理键盘和读屏动作，选中状态由外层列表持有。
class const WinListItem({
  super.key,
  required final Object title,
  final Object? leading,
  final Object? trailing,
  final Object? subtitle,
  final bool selected = false,
  final bool disabled = false,
  final bool compact = false,
  final Style? style,
  final EventHandler<TapEventDetails>? onTap,
}) extends StatelessWidget {
  // 每套外观只有两种密度和两种交互方式。选中、悬停直接使用当前节点变体，
  // 不为一次列表刷新中的每一行重复构造相同的渐变、轮廓与焦点样式。
  static final _styles = Expando<Map<({bool compact, bool interactive}), Style>>();

  Style _defaults(ControlSkin skin) {
    final aero = skin.aero;
    final dark = skin.dark;
    final fill = Color(
      dark
          ? 0xff20496a
          : aero
          ? 0xffe1f0ff
          : 0xffcce8ff,
    );
    final outline = Color(
      dark
          ? 0xff60cdff
          : aero
          ? 0xff84acdd
          : 0xff99d1ff,
    );
    return .new(
      minHeight: compact ? 26 : 36,
      options: .new(physicalPixels: true, snapDecoration: !aero, isAntiAlias: aero),
      padding: .symmetric(horizontal: 8, vertical: compact ? 2 : 5),
      borderRadius: aero ? .circular(3) : null,
      // 空闲行不画透明描边；仅有可见装饰时才需要换算物理坐标。
      onHover: onTap == null ? null : .new(bgColor: .new(dark ? 0xff343a40 : 0xffe5f3ff)),
      // 按下与持久选中分离，抬起前不改变业务选择。只读展示行不暗示可激活。
      onTap: onTap == null
          ? null
          : .new(
              bgColor: .new(dark ? 0xff315774 : 0xffb9ddfa),
              border: .all(borderColor: outline),
              gradient: aero && !dark
                  ? const LinearGradient(angle: 180, colors: [.new(0xffc5def4), .new(0xffdbedff)])
                  : null,
            ),
      onSelected: .new(
        bgColor: fill,
        border: .all(borderColor: outline),
        gradient: !aero || dark ? null : const LinearGradient(angle: 180, colors: [.new(0xfff2f9ff), .new(0xffcce5fb)]),
      ),
      // 焦点框放在选择边框内侧。展示行不声明焦点变体，Tab 直接到下一项或行内控件。
      onFocusVisible: onTap == null ? null : .new(outline: skin.focus.outline?.copyWith(outlineOffset: -2)),
      onDisabled: const .new(opacity: .48),
    );
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final variants = _styles[skin] ??= {};
    final appearance = variants[(compact: compact, interactive: onTap != null)] ??= _defaults(skin);
    return ListTile(
      title: title,
      subtitle: subtitle,
      leading: leading,
      trailing: trailing,
      spacing: 8,
      selected: selected,
      disabled: disabled,
      onTap: onTap,
      style: appearance.merge(style),
    );
  }
}
