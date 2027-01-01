import 'package:flutter/animation.dart' show Animation;
import 'package:core_widgets/cores.dart';
import 'package:flutter/foundation.dart' show internal;

import '../app/index.dart' show Components;

import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart' hide Animation;

/// 收到已读取的菜单数据，在不绕过空列表门禁的前提下组合品牌菜单。
typedef PopupMenuItemsBuilder = Widget Function(BuildContext context, List<MenuItem> items);

/// 锚定到 [child] 的弹出菜单。默认点击打开，选择命令、按 Escape 或点击面板外部时关闭。
///
/// 普通菜单传入 [menus]，命令执行后自动关闭。自定义内容使用 [builder]，自行决定关闭时机。
class const PopupMenu({
  super.key,

  /// 通过 [PopupState.open]、[PopupState.close] 或 [PopupState.toggle] 控制菜单。
  final GlobalKey<PopupState>? popupKey,

  /// 首选展开方向。空间不足时自动翻转，居中时覆盖目标。
  final PopupPlacement? placement,

  /// 从目标内部开始展开，保留翻转和边界避让。
  final bool overlapTarget = false,

  /// 面板和子菜单与可用视口边缘的最小距离。
  final EdgeInsets? viewportPadding,

  /// 沿展开方向与目标的间距，居中时忽略。
  final double? spacing,

  /// 传空集合时仅手动打开，仍可通过外部点击和返回操作关闭。
  final Set<PopupTrigger> triggers = const {.click},

  /// 面板实际打开或关闭时通知。
  final ValueChanged<bool>? onOpenChanged,

  /// 省略时跟随当前设计，显式传 null 关闭过渡。
  final PopupTransition? transition = const MenuTransition(),

  /// 在菜单外包裹卡片等外壳。外壳只参与整体过渡，不参与内容的延迟淡入。
  final Widget Function(BuildContext context, Widget child)? popupBuilder,

  /// 自定义面板内容，优先于 [menus] 和 [getMenus]。在面板内调用 `Popup.of(context).close()` 关闭。
  final WidgetBuilder? builder,

  /// 自定义数据菜单的呈现，优先级低于 builder；仍保留空列表不打开的约束。
  final PopupMenuItemsBuilder? menuBuilder,

  /// 按显示顺序排列的菜单项。没有自定义 [builder] 时，空列表不打开菜单。
  final List<MenuItem>? menus,

  /// 动态读取菜单项，优先于 [menus]。打开前和构建面板时都会调用，应无副作用。
  final ValueGetter<List<MenuItem>>? getMenus,

  /// 当前菜单样式。
  final MenuStyle? style,

  /// 子菜单的悬停展开和失焦收起延迟，不改变根菜单的触发方式。
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,

  /// 触发区域，同时也是面板的定位目标。
  required final Widget child,
}) extends StatefulWidget {
  @override
  // ignore: no_logic_in_create_state
  PopupMenuState createState() => Components.instance.createPopupMenuState();
}

/// 弹层只在打开时创建焦点域。入口共享定位和空菜单判断，平台只提供默认布局和外壳。
class PopupMenuState extends State<PopupMenu> {
  @protected
  PopupPlacement get placement => widget.placement ?? .bottom;

  @protected
  EdgeInsets get viewportPadding => widget.viewportPadding ?? const .all(8);

  @protected
  double get spacing => widget.spacing ?? 4;

  @protected
  PopupTransition? get defaultTransition => null;

  @protected
  Widget Function(BuildContext, Widget)? get popupBuilder => widget.popupBuilder;

  @protected
  WidgetBuilder? get builder => widget.builder;

  @override
  Widget build(BuildContext context) {
    final source = widget;
    final position = placement;
    final padding = viewportPadding;
    final content = builder;
    List<MenuItem> items() => source.getMenus?.call() ?? source.menus ?? const [];
    return Popup(
      key: source.popupKey,
      preventBack: true,
      placement: position,
      overlapTarget: source.overlapTarget,
      viewportPadding: padding,
      offset: position.spacingOffset(spacing),
      triggers: source.triggers,
      // 命令菜单按层处理 Escape；自定义内容允许从触发器或面板直接退出。
      dismissOn: content == null ? const {.outsidePress} : const {.outsidePress, .escape},
      onOpening: (_) => content != null || items().isNotEmpty,
      onOpenChanged: source.onOpenChanged,
      transition: source.transition is MenuTransition ? defaultTransition : source.transition,
      popupBuilder: popupBuilder,
      builder: (context) => _PopupMenuFocus(
        child: Builder(
          builder:
              content ??
              (context) =>
                  source.menuBuilder?.call(context, items()) ??
                  Menu.popup(
                    context,
                    items: items(),
                    style: source.style,
                    hoverIntent: source.hoverIntent,
                    viewportPadding: padding,
                  ),
        ),
      ),
      child: source.child,
    );
  }
}

/// 命令菜单需要接管键盘；不同于保留编辑焦点的 Dropdown，显式进入新作用域。
class const _PopupMenuFocus({required final Widget child}) extends StatefulWidget {
  @override
  State<_PopupMenuFocus> createState() => _PopupMenuFocusState();
}

class _PopupMenuFocusState extends State<_PopupMenuFocus> {
  final _scope = FocusScopeNode(debugLabel: 'PopupMenu');

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && Popup.of(context).isOpen) _scope.requestFocus();
    });
  }

  @override
  Widget build(BuildContext context) => FocusScope(
    node: _scope,
    autofocus: true,
    onKeyEvent: (_, event) {
      if (Shortcut.escape.matches(event)) {
        Popup.of(context).close();
        return .handled;
      }
      return .ignored;
    },
    child: widget.child,
  );

  @override
  void dispose() {
    _scope.dispose();
    super.dispose();
  }
}

/// 仅用于区分「未指定」与显式 null。构建 Popup 前替换为当前设计的默认过渡。
@internal
class const MenuTransition() extends PopupTransition {
  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) => child;
}
