import 'dart:ui' show SemanticsRole;

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, KeyUpEvent, LogicalKeyboardKey;

import '../../basic/button.dart' show Button;

part 'keyboard.dart';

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

  /// 仅在没有单项、共享或祖先样式时构建顶层行的默认外观。
  Style buildItemStyle(BuildContext context, MenuBarItemState item) => .new(
    minHeight: 40,
    widthFactor: 1,
    heightFactor: 1,
    padding: .symmetric(horizontal: 12),
    alignment: .center,
    userSelect: .none,
    borderRadius: .circular(6),
    color: item.expanded ? const .new(0xff2861dd) : null,
    bgColor: item.expanded ? const .new(0xfff4f7fc) : null,
    onHover: const .new(bgColor: .new(0xfff4f7fc), color: .new(0xff2861dd)),
    onFocusVisible: const .new(bgColor: .new(0xffdce8ff), color: .new(0xff2861dd)),
    onDisabled: const .new(opacity: .4),
  );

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
    style: (menuStyle ?? const MenuStyle()).merge(item.submenuStyle),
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
  Object? _builtActive, _builtEntry;
  bool _refreshQueued = false;

  final _items = <Object, MenuItem>{};
  final _enabled = <Object>[];

  /// 保留声明顺序。每次收到配置时重新取业务键，即使调用方原地更新了列表；
  /// 切换焦点、切换弹层不再调用业务回调或反复构建过滤列表。
  void _indexItems() {
    _items.clear();
    _enabled.clear();
    for (final item in widget.items) {
      if (item.isGroup || item.isDivider) continue;
      final key = widget.itemKey?.call(item) ?? item.title ?? item;
      assert(!_items.containsKey(key), 'MenuBar 根项 key 必须唯一');
      _items[key] = item;
      if (!widget.disabled && !item.disabled) _enabled.add(key);
    }
    if (!_enabled.contains(_entry)) _entry = _enabled.firstOrNull;
  }

  @override
  void initState() {
    super.initState();
    _indexItems();
  }

  bool _available(Object key) => !widget.disabled && _items[key]?.disabled == false;

  /// 当前打开的业务键；没有面板时为 null。
  Object? get openedKey => _active;

  /// 仅替换标题的呈现，例如给助记字符加下划线。业务键、激活和焦点始终使用原始命令。
  @protected
  Object? buildItemTitle(MenuBarItemState item) => item.item.title;

  /// 指针展开时是否直接选中首个命令。关闭时由面板自身接管焦点，方向键仍可进入命令。
  @protected
  bool get focusFirstOnPointerOpen => true;

  /// 聚焦某顶层项，不展开菜单。
  void focusItem(Object key) {
    if (!mounted || !_available(key)) return;
    _entry = key;
    final node = _nodes[key];
    if (node != null) FocusUtil.requestFocus(node);
    _refresh();
  }

  /// 打开唯一的分支，并在面板挂载后移焦首项或末项。空分支/禁用项不打开。
  /// [reason] 在打开时确定，不在面板挂载后重新猜测按键状态。
  void open(Object key, {bool last = false, FocusReason reason = FocusReason.programmatic}) {
    if (!mounted || !_available(key) || _items[key]!.children.isEmpty) return;
    if (_active != key) {
      close(restoreFocus: false);
      _entry = key;
      setState(() => _active = key);
      _popups[key]?.currentState?.open();
    }
    if (reason == .pointer && !focusFirstOnPointerOpen) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || _active != key) return;
      final scope = _scopes[key];
      if (scope == null) return;
      // descendants 为后序，末尾可能是 Menu 自身的作用域，而不是最后一条命令。
      final candidates = scope.traversalDescendants.where((node) => node is! FocusScopeNode);
      final target = last ? candidates.lastOrNull : candidates.firstOrNull;
      // 直接进入首尾项不经过焦点遍历；长菜单需要同步露出实际接收 Enter 的命令。
      FocusUtil.requestFocus(target ?? scope, reason: reason, ensureVisible: target != null);
    });
  }

  /// 关闭当前分支。命令自行移焦时传 false，避免抢回编辑器或新路由的焦点。
  void close({bool restoreFocus = true}) {
    final key = _active;
    if (key == null) return;
    _active = null;
    _popups[key]?.currentState?.close();
    final node = _nodes[key];
    if (restoreFocus && mounted && node != null && FocusUtil.canRestoreFocus(node)) {
      FocusUtil.requestFocus(node);
    }
    _refresh();
  }

  void _refresh() {
    if (_refreshQueued || !mounted) return;
    _refreshQueued = true;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _refreshQueued = false;
      if (!mounted) return;
      final target = _nodes[_entry]?.context;
      if (target != null) Scroll.maybeOf(target, axis: .horizontal)?.ensureVisible(target, alignment: .5);
      // 同帧切换分支时，open 已重建标题和弹层。只滚动到目标，不再为同一状态重建一遍。
      if (_builtEntry != _entry || _builtActive != _active) setState(() {});
    });
  }

  void _activate(Object key, {FocusReason reason = FocusReason.programmatic}) {
    if (!mounted || !_available(key)) return;
    final item = _items[key]!;
    if (item.children.isNotEmpty) {
      if (_active == key) {
        close();
      } else {
        open(key, reason: reason);
      }
    } else {
      close(restoreFocus: false);
      item.onPressed?.call();
    }
  }

  @override
  void didUpdateWidget(MenuBar oldWidget) {
    super.didUpdateWidget(oldWidget);
    final old = _items[_active];
    _indexItems();
    final repairFocus = _nodes.keys.any(
      (key) => !_available(key) && (_nodes[key]!.hasFocus || (_scopes[key]?.hasFocus ?? false)),
    );
    final next = _items[_active];
    if (_active != null &&
        (widget.disabled || next == null || next.disabled || !identical(old?.children, next.children))) {
      close(restoreFocus: next != null && !next.disabled && !widget.disabled);
    }
    for (final key in _nodes.keys.where((k) => !_items.containsKey(k)).toList()) {
      _nodes.remove(key)!.dispose();
      _scopes.remove(key)?.dispose();
      _popups.remove(key);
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
    _builtEntry = _entry;
    _builtActive = _active;
    Widget root(int index, Object key) {
      final item = _items[key]!;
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
      final preset =
          item.style ??
          widget.itemStyle ??
          StyleContext(context).getStyle(Tokens.menuBarItem) ??
          widget.buildItemStyle(context, data);
      final row = Div(
        key: ValueKey(key),
        focusNode: node,
        disabled: data.disabled,
        autofocus: widget.autofocus && key == _entry,
        style: preset.widthFactor != null && preset.heightFactor != null
            ? preset
            : preset.copyWith(widthFactor: preset.widthFactor ?? 1, heightFactor: preset.heightFactor ?? 1),
        event: Button.wrapEvent(
          onTap: (event) => _activate(key, reason: event.keyEvent != null ? .keyboard : .pointer),
          event: Event(
            onKeyDown: (e) => _rootKey(e, key),
            onKeyRepeat: (e) => _rootKey(e, key),
            onFocus: (_) {
              _entry = key;
              _refresh();
            },
            onPointerHover: (_) {
              if (_active != null && _active != key && !data.disabled && item.children.isNotEmpty) {
                open(key, reason: .pointer);
              }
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
        child: buildItemTitle(data),
      );
      return Popup(
        key: popup,
        preventBack: true,
        placement: PopupPlacement.bottomLeading(context),
        viewportPadding: widget.viewportPadding,
        dismissOn: {.outsidePress},
        transition: widget.transition,
        onOpening: (_) => mounted && _available(key) && _items[key]!.children.isNotEmpty,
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
            _items[key] ?? const MenuItem(),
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
        child: Scroll(
          primary: false,
          scrollAxis: .horizontal,
          children: [
            Row(
              mainAxisSize: .min,
              children: [
                for (final (index, key) in _items.keys.indexed)
                  KeyedSubtree(key: ValueKey(key), child: root(index, key)),
              ],
            ),
          ],
        ),
      ),
    );
  }
}
