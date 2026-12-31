import 'package:core_widgets/base_widgets.dart' show PopupMenu;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import '../../components/basic/button/index.dart';
import '../../components/skin/glass.dart';
import '../../components/skin/index.dart';

part 'ios18.dart';
part 'ios26.dart';

/// 锚定菜单与上下文菜单共用的命令。含子项时进入子菜单，不调用父项回调。
class CupertinoMenuItem extends MenuItem {
  /// 为 [selected] 显式传入布尔值可在叶子项末尾显示勾选状态。
  const CupertinoMenuItem({
    required Object child,
    super.onPressed,
    super.disabled,
    super.leading,
    super.trailing,
    super.selected,
    super.autofocus,
    super.shortcut,
    super.style,
    List<CupertinoMenuItem> children = const [],
    this.isDestructiveAction = false,
  }) : super(title: child, children: children);

  /// 分隔线不进入键盘、滑选和快捷键序列。
  const CupertinoMenuItem.divider() : isDestructiveAction = false, super.divider();

  /// 菜单内的分组标题，不可操作。
  const CupertinoMenuItem.group(Object title) : isDestructiveAction = false, super.group(title: title);

  /// 破坏性操作显示系统红色。
  final bool isDestructiveAction;
}

/// 将自定义触发区域连接到弹出菜单。支持视口避让、分组、子菜单和键盘导航。
class CupertinoMenuAnchor extends StatelessWidget {
  /// 默认轻点触发。设 [triggers] 为空可以只通过 [popupKey] 控制开关。
  const CupertinoMenuAnchor({
    super.key,
    required this.child,
    required this.items,
    this.popupKey,
    this.placement,
    this.triggers = const {.click},
    this.viewportPadding = const .all(8),
    this.spacing = 6,
    this.onOpenChanged,
    this.style,
  });

  /// 菜单定位和触发的区域。
  final Widget child;

  /// 空列表不打开菜单。
  final List<CupertinoMenuItem> items;

  /// 控制弹出层，例如调用 currentState?.open()。
  final GlobalKey<PopupState>? popupKey;

  /// 展开方向，默认位于下方的阅读起始侧。
  final PopupPlacement? placement;

  /// 支持点击、长按、悬停和右键等。
  final Set<PopupTrigger> triggers;

  /// 距可用视口的最小留白和锚点间距。
  final EdgeInsets viewportPadding;
  final double spacing;

  /// 展开或完全收起时通知。
  final ValueChanged<bool>? onOpenChanged;

  /// 自定义列表项和面板样式。
  final MenuStyle? style;

  @override
  Widget build(BuildContext context) => PopupMenu(
    popupKey: popupKey,
    menus: items,
    placement: placement ?? PopupPlacement.bottomLeading(context),
    viewportPadding: viewportPadding,
    triggers: triggers,
    onOpenChanged: onOpenChanged,
    spacing: spacing,
    transition: MediaQuery.disableAnimationsOf(context) ? null : const .connected(),
    menuBuilder: (context, items) =>
        CupertinoMenuPanel.build(context, items, viewportPadding: viewportPadding, style: style),
    child: child,
  );
}

/// 自带可聚焦触发按钮的下拉菜单，空菜单或显式禁用时不可操作。
class CupertinoMenuButton extends StatefulWidget {
  /// 按钮支持文字、图标或自定义内容。
  const CupertinoMenuButton({
    super.key,
    required this.child,
    required this.items,
    this.semanticLabel,
    this.disabled = false,
    this.placement,
    this.onOpenChanged,
    this.style,
  });

  /// 按钮内容，纯图标按钮应提供 [semanticLabel]。
  final Object child;
  final String? semanticLabel;

  /// 菜单项。
  final List<CupertinoMenuItem> items;

  /// 禁用时关闭正在展示的面板。
  final bool disabled;

  /// 优先展开的位置和开关回调。
  final PopupPlacement? placement;
  final ValueChanged<bool>? onOpenChanged;

  /// 只应用到触发按钮。
  final Style? style;

  @override
  State<CupertinoMenuButton> createState() => _MenuButtonState();
}

class _MenuButtonState extends State<CupertinoMenuButton> {
  final _popup = GlobalKey<PopupState>();
  bool get _disabled => widget.disabled || widget.items.isEmpty;

  @override
  void didUpdateWidget(CupertinoMenuButton oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (_disabled && _popup.currentState?.isOpen == true) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _disabled) _popup.currentState?.close();
      });
    }
  }

  @override
  Widget build(BuildContext context) => CupertinoMenuAnchor(
    popupKey: _popup,
    items: widget.items,
    placement: widget.placement,
    triggers: const {},
    onOpenChanged: widget.onOpenChanged,
    child: CupertinoButton(
      semanticLabel: widget.semanticLabel,
      style: widget.style,
      disabled: _disabled,
      onTap: (_) => _popup.currentState?.toggle(),
      child: widget.child,
    ),
  );
}

typedef _MenuSkin = ({double inset, double opacity, double radius, BorderRadius? itemRadius, List<BoxShadow> shadow});

const _shadow = <BoxShadow>[.new(color: .new(0x28000000), blurRadius: 18, offset: .new(0, 5))];

/// 所有 iOS 菜单共用面板外观，命中、导航、弹层开关仍由 Menu 处理。
abstract final class CupertinoMenuPanel {
  static Widget build(
    BuildContext context,
    List<MenuItem> items, {
    required EdgeInsets viewportPadding,
    MenuStyle? style,
    VoidCallback? onClose,
  }) => Menu(
    items: items,
    viewportPadding: viewportPadding,
    backIcon: _back,
    onClose: onClose ?? Popup.of(context).close,
    itemStyleBuilder: _commandStyle,
    style: styleOf(context).merge(style),
  );

  static Style? _commandStyle(BuildContext context, MenuItem item) {
    if (item is! CupertinoMenuItem || !item.isDestructiveAction) return null;
    final danger = Color(Div.of(context).isDark ? 0xffff453a : 0xffff3b30);
    return .new(color: danger, iconColor: danger);
  }

  /// 弹出菜单、选区右键菜单和收纳面板使用相同的圆角、字号与按压反馈。
  static MenuStyle styleOf(BuildContext context) {
    final appearance = ControlSkin.of(context).liquid ? _ios26 : _ios18;
    final vars = Div.of(context);
    final ink = vars.textColor;
    final surface = Color(vars.isDark ? 0xff28282a : 0xfffafafa);
    final contrast = MediaQuery.highContrastOf(context);
    final pressed = Style(bgColor: ink.withValues(alpha: .12));
    return .new(
      style: .new(
        minWidth: 192,
        maxWidth: 288,
        padding: .all(appearance.inset),
        color: ink,
        iconColor: ink,
        fontSize: 17,
        bgColor: contrast ? surface : surface.withValues(alpha: appearance.opacity),
        clipBehavior: .antiAlias,
        borderRadius: .circular(appearance.radius),
        backdropFilter: contrast ? null : GlassSurface.fallback,
        boxShadow: contrast ? _shadow : appearance.shadow,
      ),
      itemStyle: .new(
        minHeight: 44,
        padding: const .symmetric(horizontal: 14, vertical: 9),
        borderRadius: appearance.itemRadius,
        cursor: SystemMouseCursors.click,
        onTap: pressed,
        onHover: pressed,
        onFocus: pressed,
        onDisabled: const .new(opacity: .38, cursor: SystemMouseCursors.basic),
      ),
      groupStyle: .new(
        padding: const .fromLTRB(14, 10, 14, 4),
        fontSize: 13,
        fontWeight: .w600,
        color: ink.withValues(alpha: contrast ? .8 : .6),
      ),
      checkIndicator: (
        width: 20,
        build: (_, checked, _) => checked
            ? const Icon.svg(
                '<svg viewBox="0 0 20 20"><path d="m3 10 5 5L17 5" fill="none" stroke="currentColor" '
                'stroke-width="2.1" stroke-linecap="round" stroke-linejoin="round"/></svg>',
                size: 18,
              )
            : const SizedBox.shrink(),
      ),
      dividerStyle: .new(height: 1, bgColor: ink.withValues(alpha: .16)),
      leadingGap: 10,
      trailingGap: 12,
      submenuIcon: _forward,
    );
  }

  static const _forward = Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="m5 2 6 6-6 6" stroke="currentColor" stroke-width="2" fill="none"/></svg>',
    matchTextDirection: true,
  );
  static const _back = Icon.svg(
    '<svg viewBox="0 0 16 16"><path d="m11 2-6 6 6 6" stroke="currentColor" stroke-width="2" fill="none"/></svg>',
    matchTextDirection: true,
  );
}
