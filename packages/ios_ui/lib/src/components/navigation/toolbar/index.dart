import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show TokenExt;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../../menus/menu/index.dart';
import '../../skin/glass.dart';
import '../../skin/index.dart';
import '../../skin/selection/index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 工具栏命令。窄屏收纳到更多菜单时，图标与名称都会保留。
@immutable
class CupertinoToolbarItem {
  /// 没有 [icon] 时直接显示 [label]，回调为空即禁用。
  const CupertinoToolbarItem({
    required this.label,
    required this.onPressed,
    this.icon,
    this.selected = false,
    this.isDestructiveAction = false,
  }) : assert(label != ''),
       _spacer = false;

  /// 把两侧的操作拆成两个独立的组，不占用操作名额。
  const CupertinoToolbarItem.spacer()
    : _spacer = true,
      label = '',
      onPressed = null,
      icon = null,
      selected = false,
      isDestructiveAction = false;

  final bool _spacer;

  /// 短标题，同时用作读屏和收纳菜单的文案。
  final String label;

  /// 图标继承工具栏的前景色和图标大小。
  final Widget? icon;

  /// 点击、键盘和滑选激活时的操作。
  final VoidCallback? onPressed;

  /// 持续选中的工具及破坏性操作。
  final bool selected, isDestructiveAction;
}

/// 底部或行内工具栏。滑选只改变预览，松手触发命令；操作过多时自动收纳到末尾菜单。
class CupertinoToolbar extends StatefulWidget {
  /// 通常放在 CupertinoPageScaffold.bottomBar。建议单个图标占 48 至 56 点。
  const CupertinoToolbar({
    super.key,
    required this.items,
    this.itemExtent = 52,
    this.moreLabel = '更多',
    this.followFinger = true,
    this.padding = const .symmetric(horizontal: 14, vertical: 8),
    this.style,
  }) : assert(itemExtent >= 44 && itemExtent < double.infinity);

  /// 命令及可选的组间隔。
  final List<CupertinoToolbarItem> items;

  /// 常规操作宽度，用于计算可见个数。
  final double itemExtent;

  /// 收纳菜单的读屏名称。
  final String moreLabel;

  /// 默认从工具按下后，移出仍沿横轴跟随，松手只执行起手组内的最后一项。
  /// [CupertinoToolbarItem.spacer] 分隔的组互不接管，破坏性操作和更多菜单必须实际命中。
  /// 设为 false 可让所有操作在移出组时取消。
  final bool followFinger;

  /// 工具栏整体留白和外观。
  final EdgeInsetsGeometry padding;
  final Style? style;

  @override
  State<CupertinoToolbar> createState() => _ToolbarState();
}

typedef _ToolbarSkin = ({Style background, Color Function(StyleContext vars) normal});

class _ToolbarState extends State<CupertinoToolbar> {
  final _more = GlobalKey<PopupState>();
  static const _ellipsis = Icon.svg(
    '<svg viewBox="0 0 24 24" fill="currentColor"><circle cx="5" cy="12" r="2"/>'
    '<circle cx="12" cy="12" r="2"/><circle cx="19" cy="12" r="2"/></svg>',
  );

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final commands = <CupertinoToolbarItem>[];
    final groupIds = <int>[];
    var separate = false;
    for (final item in widget.items) {
      if (item._spacer) {
        separate = true;
        continue;
      }
      groupIds.add(groupIds.isEmpty ? 0 : groupIds.last + (separate ? 1 : 0));
      commands.add(item);
      separate = false;
    }
    if (commands.isEmpty) return const SizedBox.shrink();
    final appearance = skin.liquid ? _ios26 : _ios18(Div.of(context));
    return Div(
      style: appearance.background.merge(widget.style),
      child: Padding(
        padding: widget.padding,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 先保证每项至少 44 点、每组边缘 8 点及组间留白。宽度不够就收纳，不合并滑选区域。
            // 先合并调用方的局部样式，再从栏内读取操作颜色。
            final normal = appearance.normal(Div.of(context));
            final width = constraints.maxWidth;
            final slots = width.isFinite ? math.max(1, ((width - 8) / widget.itemExtent).floor()) : commands.length;
            var visible = slots >= commands.length ? commands.length : slots - 1;
            while (visible > 0) {
              final count = visible + (visible < commands.length ? 1 : 0);
              final groups = groupIds[visible - 1] + 1;
              if (count * 44 + groups * 8 + (groups - 1) * 10 <= width) break;
              visible--;
            }
            final groups = <List<Widget>>[];
            for (var i = 0; i < visible; i++) {
              if (groupIds[i] == groups.length) groups.add([]);
              groups.last.add(_action(context, commands[i], normal));
            }
            final overflow = visible < commands.length;
            if (overflow) {
              if (groups.isEmpty) groups.add([]);
              groups.last.add(
                CupertinoMenuAnchor(
                  popupKey: _more,
                  placement: .top,
                  triggers: const {},
                  items: [
                    for (final item in commands.skip(visible))
                      .new(
                        child: item.label,
                        leading: item.icon,
                        selected: item.selected ? true : null,
                        isDestructiveAction: item.isDestructiveAction,
                        disabled: item.onPressed == null,
                        onPressed: item.onPressed,
                      ),
                  ],
                  child: _action(
                    context,
                    .new(label: widget.moreLabel, icon: _ellipsis, onPressed: () => _more.currentState?.toggle()),
                    normal,
                    more: true,
                  ),
                ),
              );
            }
            final count = visible + (overflow ? 1 : 0);
            final extent = width.isFinite
                ? math.max(0.0, (width - groups.length * 8 - (groups.length - 1) * 10) / count)
                : widget.itemExtent;
            return Row(
              mainAxisSize: .min,
              spacing: 10,
              children: [
                for (final actions in groups)
                  SizedBox(
                    width: math.min(width, actions.length * extent + 8),
                    child: _ToolsGroup(skin: skin, followFinger: widget.followFinger, children: actions),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 只让强调色表示持续状态。底板交给 GlassSelection 跟随指针，多个切换项不会争抢同一块底板。
  Widget _action(BuildContext context, CupertinoToolbarItem item, Color normal, {bool more = false}) {
    final vars = Div.of(context);
    final enabled = item.onPressed != null;
    final tint = item.isDestructiveAction
        ? CupertinoColors.systemRed.resolveFrom(context)
        : item.selected
        ? vars.primary
        : normal;
    return GlassSelection.item(
      Div(
        disabled: !enabled,
        semantics: .new(
          container: true,
          button: true,
          label: item.label,
          enabled: enabled,
          selected: item.selected ? true : null,
          onTap: item.onPressed,
        ),
        event: enabled
            ? .new(
                behavior: .opaque,
                config: const .new(keyboardActivation: .button),
                onTap: (_) => item.onPressed!(),
              )
            : null,
        style: .new(
          height: 44,
          padding: const .symmetric(horizontal: 5),
          alignment: .center,
          borderRadius: .circular(22),
          fontWeight: item.selected ? .w700 : .w500,
          fontSize: 16,
          iconSize: 22,
          color: tint,
          iconColor: tint,
          cursor: enabled ? SystemMouseCursors.click : null,
          onDisabled: const .new(opacity: .35),
          onFocusVisible: .new(outline: .new(outlineColor: vars.primary, outlineWidth: 2, outlineOffset: -2)),
          onTap: const .new(opacity: .72),
        ),
        child: ExcludeSemantics(
          child: FittedBox(
            fit: .scaleDown,
            child: item.icon ?? Div(child: item.label),
          ),
        ),
      ),
      requireDirectHit: more || item.isDestructiveAction,
      pressOrigin: item.selected,
    );
  }
}

/// 每个独立工具组使用自己的材质和滑选区域，越界也不能把指针交给另一组。
class _ToolsGroup extends StatefulWidget {
  const _ToolsGroup({required this.skin, required this.followFinger, required this.children});
  final ControlSkin skin;
  final bool followFinger;
  final List<Widget> children;

  @override
  State<_ToolsGroup> createState() => _ToolsGroupState();
}

class _ToolsGroupState extends State<_ToolsGroup> with GlassSurface {
  @override
  bool get needsLens => widget.skin.liquid;

  @override
  Widget build(BuildContext context) {
    return Div(
      style: widget.skin.liquid ? _capsule(context) : null,
      child: GlassSelection(
        skin: widget.skin,
        tabs: true,
        followFinger: widget.followFinger,
        child: Row(children: [for (final item in widget.children) Expanded(child: item)]),
      ),
    );
  }
}
