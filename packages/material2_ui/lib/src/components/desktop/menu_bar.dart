import 'package:material2_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show MenuBar, MenuBarItemState, MenuBarState;

import '../../commons/row_ink.dart';
import '../../theme.dart';
import '../data/menu.dart';

/// 菜单栏根项的共享样式，命令面板继续使用 M2Menu 的主题。
@immutable
class M2MenuBarThemeData {
  const M2MenuBarThemeData({this.itemStyle});

  /// 在 M2 根项默认状态之后合并，局部 itemStyle 和数据项 style 仍优先。
  final Style? itemStyle;
}

/// Material 2 菜单栏：48 最小热区、14/500 文字、主色展开态与单份点击波纹。
class M2MenuBar extends MenuBar {
  const M2MenuBar({
    super.key,
    required super.items,
    super.disabled,
    super.autofocus,
    super.style,
    super.itemStyle,
    super.menuStyle,
    super.itemKey,
    super.viewportPadding,
    super.hoverIntent,
    super.transition,
    this.themeData,
  });

  /// 本实例根项外观，和共享主题按样式字段合并。
  final M2MenuBarThemeData? themeData;

  @override
  Style buildItemStyle(BuildContext context, MenuBarItemState item) {
    final vars = Div.of(context);
    // 根项与栏面在同一次 build 中构造，此时 context 仍在栏面外侧。
    final bar = style?.resolveEnvironment(context);
    final backdrop = vars.currentBgColor;
    final surface = bar?.bgColor == null ? backdrop : Color.alphaBlend(bar!.bgColor!, backdrop);
    final shared = vars.getVar<M2MenuBarThemeData>(M2MenuBarThemeData)?.itemStyle;
    final fill =
        item.item.style?.resolveEnvironment(context).bgColor ??
        itemStyle?.resolveEnvironment(context).bgColor ??
        themeData?.itemStyle?.resolveEnvironment(context).bgColor ??
        shared?.resolveEnvironment(context).bgColor;
    return M2RowInk(
          backdrop: surface,
          fill: fill,
          foreground: bar?.color ?? vars.currentColor,
          menu: true,
          adjustForeground: bar?.color == null,
          accent: item.expanded ? vars.primary : null,
        ).style
        .merge(
          const Style(
            minHeight: 48,
            padding: .symmetric(horizontal: 16),
            alignment: .center,
            userSelect: .none,
            fontSize: 14,
            lineHeight: 20 / 14,
            letterSpacing: .1,
            fontWeight: .w500,
          ),
        )
        .merge(shared)
        .merge(themeData?.itemStyle);
  }

  @override
  Widget decorateItem(BuildContext context, MenuBarItemState item, Div row) => M2RowInk.ripple(row);

  @override
  Widget buildMenu(
    BuildContext context,
    MenuItem item,
    VoidCallback close,
    KeyEventResult Function(KeyEvent) onUnhandledKey,
  ) => M2Menu(
    items: item.children,
    style: (menuStyle ?? const MenuStyle()).merge(item.submenuStyle),
    onClose: close,
    onUnhandledKey: onUnhandledKey,
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
  );

  @override
  MenuBarState createState() => _M2MenuBarState();
}

class _M2MenuBarState extends MenuBarState {
  @override
  Widget build(BuildContext context) => M2Theme.withDefaults(context, super.build);
}
