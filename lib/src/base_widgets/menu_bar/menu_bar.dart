import 'dart:ui' show SemanticsRole;

import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, KeyUpEvent, LogicalKeyboardKey;

import '../../cores/div/index.dart';
import '../../cores/menu/index.dart';
import '../../cores/popup/index.dart';
import '../../cores/scroll/index.dart';
import '../../official_widgets.dart';
import '../button.dart';

/// 顶层菜单项的只读外观状态，展开状态与业务 selected 状态互不混淆。
@immutable
class const MenuBarItemState({
  /// 当前顶层命令或分支。
  required final MenuItem item,

  /// 忽略分组和分隔线后的顺序。
  required final int index,

  /// 此项的子面板是否正在显示。
  required final bool expanded,

  /// 合并菜单栏和命令本身的禁用状态。
  required final bool disabled,
});

/// 横向命令菜单栏。每组使用既有 Menu 的层级、快捷键和平台行为，根项只处理横向导航。
/// 单个 Tab 入口，左右/Home/End 移焦，Enter/空格/上下键展开；打开后悬停切换菜单。
class MenuBar extends StatefulWidget {
  const MenuBar({
    super.key,
    required this.items,
    this.disabled = false,
    this.autofocus = false,
    this.style,
    this.itemStyle,
    this.menuStyle,
    this.itemKey,
    this.viewportPadding = const EdgeInsets.all(8),
    this.hoverIntent = Menu.defaultHoverIntent,
    this.transition,
  });

  /// 顶层普通命令或分支，分组和分隔线会被忽略。
  final List<MenuItem> items;

  /// 整体禁用时关闭所有子面板，并停止处理命令快捷键。
  final bool disabled;

  /// 初次挂载时将焦点放到首个可用项。
  final bool autofocus;

  /// 菜单栏自身的布局和各顶层项共享的外观。
  final Style? style, itemStyle;

  /// 子面板共享样式，分支的 [MenuItem.submenuStyle] 可再按字段覆盖。
  final MenuStyle? menuStyle;

  /// 默认用 title（无标题时用数据对象）保持重排身份；标题重复或动态本地化时应提供稳定业务键。
  final Object Function(MenuItem item)? itemKey;

  /// 弹出面板到视口边缘的最小距离。
  final EdgeInsets viewportPadding;

  /// 级联菜单的悬停设备和展开、收起延时。
  final HoverIntent hoverIntent;

  /// 顶级分支面板的进退场动画，默认无过渡。
  final PopupTransition? transition;

  /// 品牌行样式，实例 itemStyle 和 MenuItem.style 最后合并。
  Style buildItemStyle(BuildContext context, MenuBarItemState item) =>
      Style(minHeight: 40, padding: .symmetric(horizontal: 12), alignment: .center, userSelect: .none);

  /// 装饰已建立焦点/交互/语义的顶层行，不添加重复激活入口。
  Widget decorateItem(BuildContext context, MenuBarItemState item, Div row) => row;

  /// 只替换面板外观。close 和 onUnhandledKey 须交给基础 Menu，以保持跨浮层的完整键盘链路。
  Widget buildMenu(
    BuildContext context,
    MenuItem item,
    VoidCallback close,
    KeyEventResult Function(KeyEvent) onUnhandledKey,
  ) => Menu(
    items: item.children,
    style: Menu.resolveStyle(context, menuStyle).merge(item.submenuStyle),
    onClose: close,
    onUnhandledKey: onUnhandledKey,
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
  );

  @override
  MenuBarState createState() => MenuBarState();
}

/// 横向根项的焦点和互斥弹层入口，不接管子菜单的状态机。
class MenuBarState extends State<MenuBar> {
  final _nodes = <Object, FocusNode>{};
  final _scopes = <Object, FocusScopeNode>{};
  final _popups = <Object, GlobalKey<PopupState>>{};
  Object? _active, _entry;
  bool _refreshQueued = false;

  List<MenuItem> get _items => widget.items.where((i) => !i.isGroup && !i.isDivider).toList();
  Object _key(MenuItem item) => widget.itemKey?.call(item) ?? item.title ?? item;
  MenuItem? _item(Object? key) => _items.where((i) => _key(i) == key).firstOrNull;
  List<Object> get _enabled => [
    if (!widget.disabled)
      for (final item in _items)
        if (!item.disabled) _key(item),
  ];

  /// 当前打开的业务键；没有面板时为 null。
  Object? get openedKey => _active;

  /// 聚焦某顶层项，不展开菜单。
  void focusItem(Object key) {
    if (!mounted || !_enabled.contains(key)) return;
    _entry = key;
    _nodes[key]?.requestFocus();
    _refresh();
  }

  /// 打开唯一的分支，并在面板挂载后移焦首项或末项。空分支/禁用项不打开。
  void open(Object key, {bool last = false}) {
    if (!mounted || !_enabled.contains(key) || _item(key)!.children.isEmpty) return;
    if (_active != key) {
      close(restoreFocus: false);
      _entry = key;
      setState(() => _active = key);
      _popups[key]?.currentState?.open();
    }
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _active != key) return;
      final scope = _scopes[key];
      scope?.requestFocus();
      // descendants 为后序，末尾可能是 Menu 自身的作用域，而不是最后一条命令。
      final candidates = scope?.traversalDescendants.where((node) => node is! FocusScopeNode).toList() ?? <FocusNode>[];
      if (candidates.isNotEmpty) (last ? candidates.last : candidates.first).requestFocus();
    });
  }

  /// 关闭当前分支。命令自行移焦时传 false，避免抢回编辑器或新路由的焦点。
  void close({bool restoreFocus = true}) {
    final key = _active;
    if (key == null) return;
    _active = null;
    _popups[key]?.currentState?.close();
    if (restoreFocus && mounted) _nodes[key]?.requestFocus();
    _refresh();
  }

  void _refresh() {
    if (_refreshQueued || !mounted) return;
    _refreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshQueued = false;
      if (!mounted) return;
      final target = _nodes[_entry]?.context;
      final render = target?.findRenderObject();
      final scroll = target == null ? null : Scrollable.maybeOf(target, axis: .horizontal);
      if (render != null && scroll != null) scroll.position.ensureVisible(render, alignment: .5);
      setState(() {});
    });
  }

  /// 菜单栏快捷键只在栏或其面板持焦时匹配；禁用祖先仍占用组合键但不执行命令。
  bool _shortcut(KeyEvent event) {
    if (widget.disabled || event is! KeyDownEvent || event.synthesized) return false;
    bool visit(List<MenuItem> items, bool disabled) {
      for (final item in items) {
        if (item.isGroup || item.isDivider) continue;
        if (item.children.isNotEmpty) {
          if (visit(item.children, disabled || item.disabled)) return true;
        } else if (item.shortcut?.accepts(event, HardwareKeyboard.instance) == true) {
          if (!disabled && !item.disabled) {
            final previous = FocusManager.instance.primaryFocus;
            try {
              item.onPressed?.call();
            } finally {
              FocusManager.instance.applyFocusChangesIfNeeded();
              if (mounted) close(restoreFocus: previous == FocusManager.instance.primaryFocus);
            }
          }
          return true;
        }
      }
      return false;
    }

    return visit(widget.items, false);
  }

  KeyEventResult _menuKey(KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    if (_shortcut(event)) return .handled;
    final key = event.logicalKey;
    if (key == LogicalKeyboardKey.tab) {
      final entry = _active ?? _entry;
      close(restoreFocus: false);
      final node = _nodes[entry];
      node?.requestFocus();
      FocusManager.instance.applyFocusChangesIfNeeded();
      if (HardwareKeyboard.instance.isShiftPressed) {
        node?.previousFocus();
      } else {
        node?.nextFocus();
      }
      return .handled;
    }
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isShiftPressed) {
      return .ignored;
    }
    final enabled = _enabled;
    if (enabled.isEmpty) return .ignored;
    if (key == LogicalKeyboardKey.arrowLeft || key == LogicalKeyboardKey.arrowRight) {
      final direction = (key == LogicalKeyboardKey.arrowRight ? 1 : -1) * (Directionality.of(context) == .rtl ? -1 : 1);
      final next = enabled[(enabled.indexOf(_active ?? _entry ?? enabled.first) + direction) % enabled.length];
      if (_active != null && _item(next)!.children.isNotEmpty) {
        open(next);
      } else {
        close(restoreFocus: false);
        focusItem(next);
      }
      return .handled;
    }
    return .ignored;
  }

  void _rootKey(KeyEventDetails event, Object key) {
    if (event.defaultPrevented) return;
    if (_shortcut(event.originalEvent)) {
      event.preventDefault();
      event.stopPropagation();
      return;
    }
    final logical = event.logicalKey;
    if (HardwareKeyboard.instance.isControlPressed ||
        HardwareKeyboard.instance.isMetaPressed ||
        HardwareKeyboard.instance.isAltPressed ||
        HardwareKeyboard.instance.isShiftPressed) {
      return;
    }
    if (logical == LogicalKeyboardKey.arrowDown || logical == LogicalKeyboardKey.arrowUp) {
      open(key, last: logical == LogicalKeyboardKey.arrowUp);
    } else if (logical == LogicalKeyboardKey.home || logical == LogicalKeyboardKey.end) {
      if (_enabled.isNotEmpty) focusItem(logical == LogicalKeyboardKey.home ? _enabled.first : _enabled.last);
    } else if (logical == LogicalKeyboardKey.escape) {
      close();
    } else if (_menuKey(event.originalEvent) != .handled) {
      return;
    }
    event.preventDefault();
    event.stopPropagation();
  }

  void _activate(Object key) {
    if (!mounted || !_enabled.contains(key)) return;
    final item = _item(key)!;
    if (item.children.isNotEmpty) {
      if (_active == key) {
        close();
      } else {
        open(key);
      }
    } else {
      close(restoreFocus: false);
      item.onPressed?.call();
    }
  }

  @override
  void didUpdateWidget(MenuBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final focused = _nodes.keys.where((key) => _nodes[key]!.hasFocus || (_scopes[key]?.hasFocus ?? false)).firstOrNull;
    final repairFocus = focused != null && !_enabled.contains(focused);
    final old = oldWidget.items.where((i) => (oldWidget.itemKey?.call(i) ?? i.title ?? i) == _active).firstOrNull;
    final next = _item(_active);
    if (_active != null &&
        (widget.disabled || next == null || next.disabled || !identical(old?.children, next.children))) {
      close(restoreFocus: next != null && !next.disabled && !widget.disabled);
    }
    final keys = _items.map(_key).toSet();
    for (final key in _nodes.keys.where((k) => !keys.contains(k)).toList()) {
      final restore = _nodes[key]!.hasFocus;
      _nodes.remove(key)!.dispose();
      _scopes.remove(key)?.dispose();
      _popups.remove(key);
      if (restore && _enabled.isNotEmpty) {
        WidgetsBinding.instance.addPostFrameCallback((_) {
          if (mounted && _enabled.isNotEmpty) focusItem(_enabled.first);
        });
      }
    }
    if (repairFocus && _enabled.isNotEmpty) {
      WidgetsBinding.instance.addPostFrameCallback((_) {
        if (mounted && _enabled.isNotEmpty) focusItem(_enabled.first);
      });
    }
  }

  @override
  void dispose() {
    for (final node in _nodes.values) {
      node.dispose();
    }
    for (final scope in _scopes.values) {
      scope.dispose();
    }
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final items = _items;
    assert(items.map(_key).toSet().length == items.length, 'MenuBar 根项 key 必须唯一');
    if (!_enabled.contains(_entry)) _entry = _enabled.firstOrNull;
    Widget root(int index) {
      final item = items[index];
      final key = _key(item);
      final data = MenuBarItemState(
        item: item,
        index: index,
        expanded: _active == key,
        disabled: widget.disabled || item.disabled,
      );
      final node = _nodes.putIfAbsent(key, () => FocusNode(debugLabel: 'MenuBar $key'));
      node.skipTraversal = key != _entry;
      final popup = _popups.putIfAbsent(key, () => GlobalKey<PopupState>());
      final scope = _scopes.putIfAbsent(key, () => FocusScopeNode(debugLabel: 'MenuBar panel $key'));
      final row = Div(
        key: ValueKey(key),
        focusNode: node,
        disabled: data.disabled,
        autofocus: widget.autofocus && key == _entry,
        style: Style(
          widthFactor: 1,
          heightFactor: 1,
        ).merge(widget.buildItemStyle(context, data)).merge(widget.itemStyle).merge(item.style),
        event: Button.wrapEvent(
          onTap: (_) => _activate(key),
          event: Event(
            onKeyDown: (e) => _rootKey(e, key),
            onKeyRepeat: (e) => _rootKey(e, key),
            onFocus: (_) {
              _entry = key;
              _refresh();
            },
            onPointerHover: (_) {
              if (_active != null && _active != key && !data.disabled && item.children.isNotEmpty) open(key);
            },
          ),
        ),
        semantics: Semantics(
          container: true,
          mergeDescendants: true,
          role: SemanticsRole.menuItem,
          enabled: !data.disabled,
          expanded: item.children.isNotEmpty ? data.expanded : null,
          onTap: data.disabled ? null : () => _activate(key),
        ),
        child: item.title,
      );
      return Popup(
        key: popup,
        preventBack: true,
        placement: PopupPlacement.bottomLeading(context),
        viewportPadding: widget.viewportPadding,
        dismissOn: {.outsidePress},
        transition: widget.transition,
        onOpening: (_) => mounted && _enabled.contains(key) && _item(key)!.children.isNotEmpty,
        onOpenChanged: (visible) {
          if (!visible && _active == key) {
            _active = null;
            _refresh();
          }
        },
        builder: (context) => FocusScope(
          node: scope,
          autofocus: true,
          child: widget.buildMenu(
            context,
            _item(key) ?? const MenuItem(),
            () => close(restoreFocus: scope.hasFocus),
            _menuKey,
          ),
        ),
        child: widget.decorateItem(context, data, row),
      );
    }

    return Div(
      style: widget.style,
      semantics: Semantics(container: true, explicitChildNodes: true, role: SemanticsRole.menuBar),
      child: TapRegion(
        groupId: _popups[_active]?.currentState ?? this,
        child: Scroll.single(
          primary: false,
          scrollDirection: .horizontal,
          child: Row(
            mainAxisSize: .min,
            children: [
              for (var i = 0; i < items.length; i++) KeyedSubtree(key: ValueKey(_key(items[i])), child: root(i)),
            ],
          ),
        ),
      ),
    );
  }
}
