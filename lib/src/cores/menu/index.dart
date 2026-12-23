import 'dart:async' show Timer;
import 'dart:math' show max, min;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/rendering.dart' show PipelineOwner, RenderConstrainedBox, RenderProxyBox;
import 'package:flutter/services.dart' show KeyEvent, KeyUpEvent, LogicalKeyboardKey;

import '../../official_widgets.dart';
import '../div/index.dart'
    show ElEvent, ElEventConfig, ElPointerEventDetails, ElRenderView, ElSemantics, ElStyle, ElView;
import '../popup/hover_intent.dart' show ElHoverIntent, ElHoverIntentMachine;
import '../popup/index.dart';
import '../scroll/index.dart' show ElScroll;
import '../text/index.dart' show ElText;
import 'item.dart';
import 'style.dart';

export 'item.dart' show ElMenuItem;
export 'style.dart' show ElMenuStyle, ElMenuSlotPolicy;

part 'hover.dart';
part 'layout.dart';

/// 可直接嵌入页面或作为弹窗内容的命令菜单。根面板由调用方定位，子菜单由面板管理。
class ElMenu extends StatefulWidget {
  const ElMenu({
    super.key,
    required this.items,
    this.style = const ElMenuStyle(),
    this.hoverIntent = defaultHoverIntent,
    this.onClose,
    this.viewportPadding = EdgeInsets.zero,
    this.autofocus = true,
  }) : _parent = null;

  ElMenu._submenu(this.items, _MenuState parent)
    : _parent = parent,
      style = parent.widget.style,
      hoverIntent = parent.widget.hoverIntent,
      onClose = parent.widget.onClose,
      viewportPadding = parent.widget.viewportPadding,
      autofocus = false;

  /// 按显示顺序排列的菜单项，空列表不构建面板。
  final List<ElMenuItem> items;

  /// 本层与所有子菜单共享的外观。
  final ElMenuStyle style;

  /// 默认悬停 150 毫秒展开子菜单，移出整条菜单时立即收起子菜单。
  static const defaultHoverIntent = ElHoverIntent(closeDelay: Duration.zero);

  /// 各层子菜单的悬停策略。焦点和同级切换立即生效，点击与键盘展开不等待。
  final ElHoverIntent hoverIntent;

  /// 选择叶子项时先请求关闭根面板，再调用菜单项的 onPressed。
  /// 在根面板按 Esc 也会请求关闭。省略时面板可常驻页面。
  final VoidCallback? onClose;

  /// 子菜单与视口边缘的最小间距。
  final EdgeInsets viewportPadding;

  /// 是否在首次展示时让菜单接收键盘导航。
  final bool autofocus;

  final _MenuState? _parent;

  @override
  State<ElMenu> createState() => _MenuState();
}

/// 每层共享一个子菜单入口，末级只构建列表。
class _MenuState extends State<ElMenu> {
  late final _popup = GlobalKey<ElPopupState>();
  FocusScopeNode? _nextScope;
  ({int index, FocusNode anchor, double dy})? _open;
  ({int index, ElHoverIntentMachine intent})? _hover;
  Timer? _expiry;
  int? _dismissedPointer;

  ElMenuStyle get _style => widget.style;
  _MenuState get _root => widget._parent?._root ?? this;

  static const _defaultItem = ElStyle(
    alignment: AlignmentDirectional.centerStart,
    onFocus: ElStyle(bgColor: Color(0x18000000)),
    onSelected: ElStyle(bgColor: Color(0x18000000)),
    onDisabled: ElStyle(opacity: 0.5),
  );

  bool _reserve(ElMenuSlotPolicy? policy, bool Function(ElMenuItem) present) => switch (policy) {
    .always => true,
    .none => false,
    _ => widget.items.any(present),
  };

  double _slotWidth(ElStyle? style) => ElStyle.resolveLength(style?.width, double.infinity) ?? style?.iconSize ?? 16;

  Widget _slot(Object? icon, ElStyle? style, double width) => ElView(
    style: ElStyle(width: width),
    child: icon == null
        ? null
        : ExcludeSemantics(
            child: ElView(style: style, child: icon),
          ),
  );

  Widget _buildPanel() {
    final items = widget.items;
    final style = _style;
    final leading = _reserve(style.leadingPolicy, (item) => item.leading != null);
    final trailing = _reserve(style.trailingPolicy, (item) => item.trailing != null || item.children.isNotEmpty);
    final shortcut = _reserve(style.shortcutPolicy, (item) => item.shortcut != null);
    final leadingWidth = _slotWidth(style.leadingStyle);
    final trailingWidth = _slotWidth(style.trailingStyle);
    final leadingGap = style.leadingGap ?? 0;
    final itemStyle = style.itemStyle ?? _defaultItem;
    final insets = (itemStyle.padding?.horizontal ?? 0) + (itemStyle.margin?.horizontal ?? 0);
    final shortcutStyle = ElStyle(
      padding: EdgeInsetsDirectional.only(start: style.shortcutGap ?? 0),
      textAlign: .end,
      maxLines: 1,
      textOverflow: .ellipsis,
    ).merge(style.shortcutStyle);

    Widget content(ElMenuItem item) {
      final icon = item.trailing ?? (item.children.isEmpty ? null : style.submenuIcon ?? '›');
      final hasLeading = leading || item.leading != null;
      final hasTrailing = trailing || icon != null;
      final hasShortcut = shortcut || item.shortcut != null;
      return Row(
        children: [
          if (hasLeading) ...[
            _slot(item.leading, style.leadingStyle, leadingWidth),
            ElView(style: ElStyle(width: leadingGap)),
          ],
          Expanded(
            child: _MenuCell(
              fixed: insets + (hasLeading ? leadingWidth + leadingGap : 0) + (hasTrailing ? trailingWidth : 0),
              child: ElText(item.title, maxLines: 1, overflow: .ellipsis),
            ),
          ),
          if (hasShortcut)
            _MenuCell(
              shortcut: true,
              child: item.shortcut == null ? null : ElView(style: shortcutStyle, child: item.shortcut),
            ),
          if (hasTrailing) _slot(icon, style.trailingStyle, trailingWidth),
        ],
      );
    }

    return ElView(
      semantics: ElSemantics(container: true, explicitChildNodes: true, role: SemanticsRole.menu),
      style: style.style,
      event: ElEvent(
        onPointerEnter: (_) {
          if (widget.hoverIntent.enterable) widget._parent?._hover?.intent.pointerEntered(open: false);
        },
        onPointerExit: (e) => _leavePanel(e.globalPosition),
      ),
      child: _MenuLayout(
        minShortcutWidth: style.minShortcutWidth ?? 0,
        child: ElScroll.sliver(
          shrinkWrap: true,
          primary: false,
          slivers: [
            SliverToBoxAdapter(
              child: Column(
                mainAxisSize: .min,
                crossAxisAlignment: .stretch,
                children: [
                  for (var i = 0; i < items.length; i++)
                    if (items[i].isDivider)
                      ElView(style: style.dividerStyle ?? const ElStyle(height: 1, bgColor: Color(0x20000000)))
                    else
                      _buildItem(i, itemStyle, content(items[i])),
                ],
              ),
            ),
          ],
        ),
      ),
    );
  }

  @override
  void didUpdateWidget(ElMenu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hoverIntent != oldWidget.hoverIntent) _cancelHover();
    if (widget.items != oldWidget.items) _close();
  }

  @override
  void dispose() {
    _cancelHover();
    _nextScope?.dispose();
    super.dispose();
  }

  void _finish() {
    _root._close(restoreFocus: widget.onClose == null);
    widget.onClose?.call();
  }

  void _close({bool restoreFocus = false}) {
    _cancelHover();
    if (restoreFocus) _open?.anchor.requestFocus();
    if (_open != null) _popup.currentState?.close();
  }

  Future<void> _show(int index, BuildContext row, {bool enter = false}) async {
    if (!row.mounted || ElPopup.maybeOf(context)?.isOpen == false) return;
    if (_open?.index != index) {
      // 通过行本身取锚点，语义点击时该行可能还没有焦点。
      final anchor = (row.findRenderObject() as ElRenderView).eventFocus!.node;
      final padding = _style.style?.padding?.resolve(Directionality.of(context));
      final dy = anchor.rect.top - anchor.nearestScope!.rect.top - (padding?.top ?? 0);
      _nextScope ??= FocusScopeNode();
      setState(() => _open = (index: index, anchor: anchor, dy: dy));
      _popup.currentState!.open();
    }
    if (!enter) return;
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && _open?.index == index) _nextScope?.traversalDescendants.firstOrNull?.requestFocus();
  }

  KeyEventResult _onKey(FocusNode scope, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    switch (event.logicalKey) {
      case LogicalKeyboardKey.arrowDown:
        if (_open == null) _cancelHover();
        scope.nextFocus();
      case LogicalKeyboardKey.arrowUp:
        if (_open == null) _cancelHover();
        scope.previousFocus();
      case LogicalKeyboardKey.arrowLeft:
      case LogicalKeyboardKey.escape:
        _cancelHover();
        final owner = _open == null ? widget._parent : this;
        if (owner != null) {
          owner._close(restoreFocus: true);
        } else if (event.logicalKey == LogicalKeyboardKey.escape && widget.onClose != null) {
          widget.onClose!();
        } else {
          return .ignored;
        }
      default:
        return .ignored;
    }
    return .handled;
  }

  Widget _buildItem(int index, ElStyle itemStyle, Widget content) {
    final item = widget.items[index];
    final branch = item.children.isNotEmpty;
    final expanded = _open?.index == index;
    Widget row([BuildContext? anchor]) {
      void activate({bool enter = true}) {
        if (item.disabled || ElPopup.maybeOf(context)?.isOpen == false) return;
        _cancelHover();
        if (anchor != null) {
          _show(index, anchor, enter: enter);
        } else {
          _finish();
          item.onPressed?.call();
        }
      }

      return ElView(
        disabled: item.disabled,
        selected: expanded,
        style: itemStyle,
        semantics: ElSemantics(
          container: true,
          mergeDescendants: true,
          role: SemanticsRole.menuItem,
          enabled: !item.disabled,
          expanded: branch ? expanded : null,
          onTap: item.disabled ? null : activate,
        ),
        event: item.disabled
            ? null
            : ElEvent(
                config: const ElEventConfig(keyboardActivation: .enter),
                onTap: (e) {
                  if (e.keyEvent == null && _dismissedPointer == e.pointer) return;
                  activate(enter: e.keyEvent != null);
                },
                onPointerDown: (e) {
                  _dismissedPointer = null;
                  if (_open == null) _cancelHover();
                  if (_hover?.index == index && widget.hoverIntent.closeOnPress) {
                    _dismissedPointer = e.pointer;
                    _close();
                  }
                },
                onFocus: (_) {
                  if (_open?.index != index && _hover?.index != index) _close();
                },
                onPointerEnter: (e) => _enterRow(index, anchor, e),
                onPointerHover: (e) {
                  if (_hover?.index == index && _open == null) {
                    if (_acceptsHover(e)) _hover!.intent.pointerMoved(e.globalPosition);
                  } else if (!e.hasPrimaryFocus && e.delta != Offset.zero) {
                    _enterRow(index, anchor, e);
                  }
                },
                onPointerExit: (e) {
                  if (!_acceptsHover(e)) return;
                  if (_hover?.index == index && _open == null) _cancelHover();
                  if (e.hasPrimaryFocus) e.unfocus();
                },
                onKeyDown: (e) {
                  if (!branch || e.logicalKey != LogicalKeyboardKey.arrowRight) return;
                  e.preventDefault();
                  activate();
                },
              ),
        child: content,
      );
    }

    if (item.disabled && _open != null) {
      return ElView(
        event: ElEvent(
          onPointerEnter: (e) {
            if (!_towardChild(e.globalPosition, e.delta)) _close();
          },
        ),
        child: row(),
      );
    }
    return branch && !item.disabled ? Builder(builder: row) : row();
  }

  @override
  Widget build(BuildContext context) {
    if (widget.items.isEmpty) return const ElView(style: ElStyle(width: 0, height: 0));
    // 焦点域只包住本层列表，上下键不会走进其他面板。
    Widget panel = FocusScope(
      node: widget._parent?._nextScope,
      autofocus: widget.autofocus,
      onKeyEvent: _onKey,
      child: _buildPanel(),
    );
    // 子面板位于独立的浮层，点击它仍属于根面板的内部操作。
    final root = _root;
    final host = ElPopup.maybeOf(root.context);
    if (host == null || (root != this && host.widget.dismissOn.contains(ElPopupDismiss.outsidePress))) {
      panel = TapRegion(
        groupId: host ?? root,
        behavior: HitTestBehavior.opaque,
        onTapOutside: root == this && _open != null ? (_) => _close() : null,
        child: panel,
      );
    }
    if (!widget.items.any((item) => !item.disabled && item.children.isNotEmpty)) return panel;
    final left = ElPopup.watch(context)?.geometry?.direction == AxisDirection.left;
    return ElPopup(
      key: _popup,
      placement: left ? .leftStart : .rightStart,
      offset: _style.submenuOffset ?? Offset.zero,
      crossOffset: _open?.dy ?? 0,
      viewportPadding: widget.viewportPadding,
      preventBack: true,
      onOpenChanged: (open) {
        if (!open) {
          _cancelHover();
          setState(() => _open = null);
        }
      },
      builder: (_) => ElMenu._submenu(widget.items[_open!.index].children, this),
      child: panel,
    );
  }
}
