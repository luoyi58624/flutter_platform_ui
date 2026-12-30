import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../../app/index.dart';
import '../../../menus/menu/index.dart';
import '../../skin/glass.dart';
import '../../skin/selection/index.dart';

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

class _ToolbarState extends State<CupertinoToolbar> {
  final _more = GlobalKey<PopupState>();
  static const _ellipsis = Icon.svg(
    '<svg viewBox="0 0 24 24" fill="currentColor"><circle cx="5" cy="12" r="2"/>'
    '<circle cx="12" cy="12" r="2"/><circle cx="19" cy="12" r="2"/></svg>',
  );

  @override
  Widget build(BuildContext context) {
    final modern = CupertinoComponents.of(context).version == .ios26;
    final vars = Div.of(context);
    final high = MediaQuery.highContrastOf(context);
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
    return Div(
      style: Style(
        bgColor: modern
            ? null
            : high
            ? vars.bgColor
            : vars.bgColor.withValues(alpha: .9),
        backdropFilter: modern || high ? null : GlassSurface.fallback,
        border: modern
            ? null
            : .only(borderTop: .new(borderWidth: .5, borderColor: CupertinoColors.separator.resolveFrom(context))),
      ).merge(widget.style),
      child: Padding(
        padding: widget.padding,
        child: LayoutBuilder(
          builder: (context, constraints) {
            // 先保证每项至少 44 点、每组边缘 8 点及组间留白。宽度不够就收纳，不合并滑选区域。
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
              groups.last.add(_action(context, commands[i], modern));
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
                    modern,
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
                    child: _ToolsGroup(modern: modern, followFinger: widget.followFinger, children: actions),
                  ),
              ],
            );
          },
        ),
      ),
    );
  }

  /// 只让强调色表示持续状态。底板交给 GlassSelection 跟随指针，多个切换项不会争抢同一块底板。
  Widget _action(BuildContext context, CupertinoToolbarItem item, bool modern, {bool more = false}) {
    final vars = Div.of(context);
    final enabled = item.onPressed != null;
    final tint = item.isDestructiveAction
        ? CupertinoColors.systemRed.resolveFrom(context)
        : item.selected || !modern
        ? vars.primary
        : vars.textColor;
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
    );
  }
}

/// 每个独立工具组使用自己的材质和滑选区域，越界也不能把指针交给另一组。
class _ToolsGroup extends StatefulWidget {
  const _ToolsGroup({required this.modern, required this.followFinger, required this.children});
  final bool modern, followFinger;
  final List<Widget> children;

  @override
  State<_ToolsGroup> createState() => _ToolsGroupState();
}

class _ToolsGroupState extends State<_ToolsGroup> with GlassSurface {
  @override
  bool get needsLens => widget.modern;

  @override
  Widget build(BuildContext context) {
    final vars = Div.of(context);
    final glass = widget.modern && !MediaQuery.highContrastOf(context);
    final surface = CupertinoTheme.of(context).barBackgroundColor ?? vars.cardColor;
    return Div(
      style: widget.modern
          ? .new(
              padding: const .all(4),
              borderRadius: .circular(999),
              bgColor: glass ? surface.withValues(alpha: .68) : surface,
              backdropFilter: glass ? glassFilter : null,
              boxShadow: glass ? GlassSurface.reflections : null,
            )
          : null,
      child: GlassSelection(
        modern: widget.modern,
        tabs: true,
        followFinger: widget.followFinger,
        child: Row(children: [for (final item in widget.children) Expanded(child: item)]),
      ),
    );
  }
}
