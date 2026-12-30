import 'dart:math' as math;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'components.dart';
import 'glass.dart';
import 'menu.dart';
import 'selection.dart';
import 'theme.dart';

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
    this.padding = const .symmetric(horizontal: 14, vertical: 8),
    this.style,
  }) : assert(itemExtent >= 44 && itemExtent < double.infinity);

  /// 命令及可选的组间隔。
  final List<CupertinoToolbarItem> items;

  /// 常规操作宽度，用于计算可见个数。
  final double itemExtent;

  /// 收纳菜单的读屏名称。
  final String moreLabel;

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
    final commands = widget.items.where((item) => !item._spacer).toList();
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
            // 先预留玻璃边缘，再依次放入操作。空间只够一项时仍能从更多菜单访问全部命令。
            final width = constraints.maxWidth;
            final slots = width.isFinite ? math.max(1, ((width - 8) / widget.itemExtent).floor()) : commands.length;
            final overflow = slots < commands.length;
            final hidden = overflow ? commands.skip(slots - 1).toList() : const <CupertinoToolbarItem>[];
            final groups = <List<Widget>>[];
            var group = <Widget>[];
            void separate() {
              if (group.isEmpty) return;
              groups.add(group);
              group = [];
            }

            for (final item in overflow ? commands.take(slots - 1) : widget.items) {
              if (item._spacer) {
                separate();
              } else {
                group.add(_action(context, item, modern));
              }
            }
            if (overflow) {
              group.add(
                CupertinoMenuAnchor(
                  popupKey: _more,
                  placement: .top,
                  triggers: const {},
                  items: [
                    for (final item in hidden)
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
                  ),
                ),
              );
            }
            separate();
            // 边界尺寸下宁可合并相邻的组，也不把按钮压到 44 点以下。
            final count = overflow ? slots : commands.length;
            if (groups.length > 1 && count * 44 + groups.length * 8 + (groups.length - 1) * 10 > width) {
              final combined = groups.expand((g) => g).toList();
              groups
                ..clear()
                ..add(combined);
            }
            Widget buildGroup(List<Widget> actions) => _ToolsGroup(modern: modern, children: actions);
            if (!width.isFinite) {
              return Row(
                mainAxisSize: .min,
                spacing: 10,
                children: [
                  for (final actions in groups)
                    SizedBox(width: actions.length * widget.itemExtent + 8, child: buildGroup(actions)),
                ],
              );
            }
            return Row(
              spacing: 10,
              children: [for (final actions in groups) Expanded(flex: actions.length, child: buildGroup(actions))],
            );
          },
        ),
      ),
    );
  }

  /// 只让强调色表示持续状态。底板交给 GlassSelection 跟随指针，多个切换项不会争抢同一块底板。
  Widget _action(BuildContext context, CupertinoToolbarItem item, bool modern) {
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
    );
  }
}

/// 每个独立工具组使用自己的材质和滑选区域，留白处松手不会误执行。
class _ToolsGroup extends StatefulWidget {
  const _ToolsGroup({required this.modern, required this.children});
  final bool modern;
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
        child: Row(children: [for (final item in widget.children) Expanded(child: item)]),
      ),
    );
  }
}
