import 'package:flutter/animation.dart' show Animation;
import 'package:flutter/services.dart' show KeyDownEvent, LogicalKeyboardKey;

import '../../components/index.dart' show ComponentProvider;
import '../../official_widgets.dart';
import '../div/index.dart' show Div, Style, Transform;
import '../menu/index.dart' show Menu, MenuItem, MenuStyle;
import '../popup/index.dart' show HoverIntent, Popup, PopupPlacement, PopupState, PopupTransition, PopupTrigger;

/// 在触发区域解析弹出菜单的过渡，返回 null 时不应用动画。
typedef PopupMenuTransitionBuilder = PopupTransition? Function(BuildContext context);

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
  final PopupPlacement placement = .bottom,

  /// 从目标内部开始展开，保留翻转和边界避让。
  final bool overlapTarget = false,

  /// 面板和子菜单与可用视口边缘的最小距离。
  final EdgeInsets viewportPadding = const EdgeInsets.all(8),

  /// 沿展开方向与目标的间距，居中时忽略。
  final double spacing = 4,

  /// 传空集合时仅手动打开，仍可通过外部点击和返回操作关闭。
  final Set<PopupTrigger> triggers = const {.click},

  /// 面板实际打开或关闭时通知。
  final ValueChanged<bool>? onOpenChanged,

  /// 覆盖组件预设和 [defaultTransitionBuilder] 的过渡。为 null 时沿用预设。
  final PopupTransition? transition,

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

  /// 逐字段覆盖当前平台的菜单样式。
  final MenuStyle? style,

  /// 子菜单的悬停展开和失焦收起延迟，不改变根菜单的触发方式。
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,

  /// 触发区域，同时也是面板的定位目标。
  required final Widget child,
}) extends StatelessWidget {
  /// 默认从靠近目标的一侧缩放淡入，关闭时原地淡出。设为 null 可关闭默认动画。
  ///
  /// 建议在 runApp 前配置。单个菜单的 [transition] 和组件预设可覆盖此值。
  static PopupMenuTransitionBuilder? defaultTransitionBuilder = (_) => const _PopupMenuTransition();

  List<MenuItem> get _items => getMenus?.call() ?? menus ?? const [];

  @override
  Widget build(BuildContext context) => Popup(
    key: popupKey,
    preventBack: true,
    placement: placement,
    overlapTarget: overlapTarget,
    viewportPadding: viewportPadding,
    offset: placement.spacingOffset(spacing),
    triggers: triggers,
    dismissOn: const {.outsidePress, .escape},
    onOpening: (_) => builder != null || _items.isNotEmpty,
    onOpenChanged: onOpenChanged,
    transition: transition ?? ComponentProvider.of(context).popupMenuTransitionBuilder?.call(context),
    popupBuilder: popupBuilder,
    builder: (context) => _PopupMenuFocus(
      child: Builder(
        builder:
            builder ??
            (context) =>
                menuBuilder?.call(context, _items) ??
                Menu.popup(
                  context,
                  items: _items,
                  style: style,
                  hoverIntent: hoverIntent,
                  viewportPadding: viewportPadding,
                ),
      ),
    ),
    child: child,
  );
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
      if (event is KeyDownEvent && event.logicalKey == LogicalKeyboardKey.escape) {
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

/// 两端共用同一套动画，内容比外壳稍晚显现。
class _PopupMenuTransition extends PopupTransition {
  const _PopupMenuTransition() : super(duration: const Duration(milliseconds: 300));

  @override
  Widget build(BuildContext context, Animation<double> animation, Widget child) => _PopupMenuFrame(animation, child);

  @override
  Widget buildContent(BuildContext context, Animation<double> animation, Widget child) => FadeTransition(
    opacity: AlwaysStoppedAnimation(Curves.easeInSine.transform(animation.value)),
    alwaysIncludeSemantics: true,
    child: child,
  );
}

class _PopupMenuFrame extends StatefulWidget {
  const _PopupMenuFrame(this.animation, this.child);

  final Animation<double> animation;
  final Widget child;

  @override
  State<_PopupMenuFrame> createState() => _PopupMenuFrameState();
}

class _PopupMenuFrameState extends State<_PopupMenuFrame> {
  // 每个面板独立记录进场进度，提前关闭时从最后一帧淡出，不缩回。
  double _progress = 0;

  @override
  Widget build(BuildContext context) {
    final animation = widget.animation;
    if (animation.isForwardOrCompleted) _progress = animation.value;
    final progress = Curves.decelerate.transform(_progress);
    final fade = _progress == 0 ? 0.0 : Curves.easeIn.transform((animation.value / _progress).clamp(0.0, 1.0));
    // 主轴固定在靠近目标的边，交叉轴使用边界避让后的实际落点。
    final geometry = Popup.watch(context)?.geometry;
    final origin = geometry?.origin ?? Alignment.center;
    final alignment = switch (geometry?.direction) {
      .up => Alignment(origin.x, 1),
      .down => Alignment(origin.x, -1),
      .left => Alignment(1, origin.y),
      .right => Alignment(-1, origin.y),
      null => origin,
    };
    return Div(
      style: Style(
        opacity: progress * fade,
        transform: Transform.scale(.2 + .8 * progress),
        transformOrigin: alignment,
      ),
      child: widget.child,
    );
  }
}
