import 'dart:async' show Timer;
import 'dart:math' show max, min;
import 'dart:ui' show SemanticsRole;

import 'package:flutter/animation.dart' show Animation;
import 'package:flutter/rendering.dart' show PipelineOwner, RenderConstrainedBox, RenderProxyBox;
import 'package:flutter/services.dart' show HardwareKeyboard, KeyDownEvent, KeyEvent, KeyUpEvent, LogicalKeyboardKey;

import '../../components/index.dart' show ComponentProvider;
import '../../components/token.dart' show TokenExt;
import '../../extensions/color.dart' show ColorExt;
import '../../official_widgets.dart';
import '../../widgets/touch_action.dart' show TouchAction, TouchActionScope;
import '../div/index.dart'
    show Dimension, Event, EventConfig, PointerEventDetails, RenderDiv, Semantics, Style, Div, ThemeModeProvider;
import '../popup/index.dart' show HoverIntent, HoverIntentMachine, Popup, PopupDismiss, PopupState, PopupTransition;
import '../scroll/index.dart' show Scroll;
import '../text/index.dart' show Text;
import 'shortcut.dart';
import 'style.dart';

part 'mobile_submenu.dart';

/// 解析菜单样式，供右键或长按菜单及选区命令菜单复用。
typedef MenuStyleBuilder = MenuStyle Function(BuildContext context);

/// 菜单和浮动工具条共用的分割线，仅分割线订阅所在面板的颜色变量。
class const MenuDivider(final Style style, {super.key}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    if (style.bgColor != null) return Div(style: style);
    return Div(style: style.copyWith(bgColor: Div.of(context).dividerColor));
  }
}

/// 命令菜单项，可以执行命令、展开子菜单或显示分割线。
@immutable
class MenuItem {
  const MenuItem({
    this.title,
    this.leading,
    this.shortcut,
    this.trailing,
    this.disabled = false,
    this.onPressed,
    this.children = const [],
    this.submenuStyle,
  }) : _divider = false;

  /// 创建分割线
  const MenuItem.divider()
    : _divider = true,
      title = null,
      leading = null,
      shortcut = null,
      trailing = null,
      disabled = false,
      onPressed = null,
      submenuStyle = null,
      children = const [];

  /// 是否为分割线
  bool get isDivider => _divider;
  final bool _divider;

  /// 定义菜单标题，默认渲染文本
  final Object? title;

  /// 定义前缀，支持 [IconData]、[Widget]
  final Object? leading;

  /// 叶子命令的快捷键，例如 [Shortcut.copy]。菜单持焦时从当前层向父层匹配，
  /// 同层按列表顺序取首个匹配项。禁用项不执行，也不向外传递该组合键。
  /// 命中可用项时与点击一样请求关闭菜单，即使未设置 [onPressed]。不会注册全局快捷键。
  final Shortcut? shortcut;

  /// 菜单末尾的图标，支持 [IconData] 或 [Widget]。
  /// 未指定且 [children] 非空时显示子菜单箭头。
  final Object? trailing;

  /// 禁用菜单
  final bool disabled;

  /// 激活叶子项时，在请求关闭菜单前调用。父项只展开子菜单。
  final VoidCallback? onPressed;

  /// 点击、悬停或按右方向键时展开的下一层菜单。
  final List<MenuItem> children;

  /// 仅覆盖此项展开的子菜单样式。未声明的字段沿用父菜单，不影响当前行或同级分支。
  /// 例如 `MenuStyle(style: Style(width: 180))` 只改变子面板宽度。
  final MenuStyle? submenuStyle;
}

/// 可直接嵌入页面或作为弹窗内容的命令菜单。根面板由调用方定位，子菜单由面板管理。
///
/// 触屏下可从一行按住滑到另一行，松手执行，移出后松手取消。
/// 列表可滚动时，直接拖动只滚动；长按后滑选，靠近边缘可自动滚动。
/// 触屏下父项会变成子菜单的首行，再点首行或面板外返回上一级；桌面子菜单向两侧级联。
class Menu extends StatefulWidget {
  const Menu({
    super.key,
    required this.items,
    this.style = const MenuStyle(),
    this.hoverIntent = defaultHoverIntent,
    this.onClose,
    this.viewportPadding = EdgeInsets.zero,
    this.autofocus = true,
  }) : _parent = null,
       _incoming = null;

  Menu._submenu(MenuItem item, _MenuState parent, this._incoming)
    : _parent = parent,
      items = item.children,
      style = parent.widget.style.merge(item.submenuStyle),
      hoverIntent = parent.widget.hoverIntent,
      onClose = parent.widget.onClose,
      viewportPadding = parent.widget.viewportPadding,
      autofocus = false;

  /// 按显示顺序排列的菜单项，空列表不构建面板。
  final List<MenuItem> items;

  /// 本层外观。子菜单默认继承，可通过 [MenuItem.submenuStyle] 覆盖。
  final MenuStyle style;

  /// 菜单预设按当前组件作用域选择桌面或触屏样式。设为 null 时不应用默认预设。
  ///
  /// 建议在 runApp 前配置。组件预设可替换此构建器，单个菜单仍可逐字段覆盖样式。
  static MenuStyleBuilder? defaultStyleBuilder = (context) =>
      ComponentProvider.of(context).isDesktop ? MenuStyle.defaultDesktopStyle : MenuStyle.defaultMobileStyle;

  /// 默认悬停 150 毫秒展开子菜单，移出整条菜单时立即收起子菜单。
  static const defaultHoverIntent = HoverIntent(closeDelay: Duration.zero);

  /// 各层子菜单的悬停策略。焦点和同级切换立即生效，点击与键盘展开不等待。
  final HoverIntent hoverIntent;

  /// 选择叶子项时先调用 [MenuItem.onPressed]，再请求关闭根面板。
  /// 在根面板按 Esc 也会请求关闭。省略时面板可常驻页面。
  final VoidCallback? onClose;

  /// 子菜单与视口边缘的最小间距。
  final EdgeInsets viewportPadding;

  /// 是否在首次展示时让菜单接收键盘导航。
  final bool autofocus;

  final _MenuState? _parent;
  final _MobileFlight? _incoming;

  @override
  State<Menu> createState() => _MenuState();
}

typedef _Branch = ({int index, FocusNode anchor, Rect row});

/// 每层共享一个子菜单入口，末级只构建列表。
class _MenuState extends State<Menu> {
  late final _popup = GlobalKey<PopupState>();
  ScrollController? _touchScroll;
  FocusScopeNode? _nextScope;
  _Branch? _open;
  _MobileFlight? _flight;
  final _rowKeys = <int, GlobalKey>{};
  ({int index, HoverIntentMachine intent})? _hover;
  Timer? _expiry;
  int? _dismissedPointer;

  MenuStyle get _style => widget.style;
  _MenuState get _root => widget._parent?._root ?? this;
  bool get _touch => !ComponentProvider.of(context).isDesktop;

  static const _defaultItem = Style(
    alignment: AlignmentDirectional.centerStart,
    onFocus: Style(bgColor: Color(0x18000000)),
    onSelected: Style(bgColor: Color(0x18000000)),
    onDisabled: Style(opacity: 0.5),
  );

  // 未提供面板预设的独立 Menu 也只在触摸按下时反馈，不用焦点和展开状态着色。
  static const _touchItem = Style(
    alignment: AlignmentDirectional.centerStart,
    onTap: MobileActionStyle.pressed,
    onDisabled: Style(opacity: MobileActionStyle.disabledOpacity),
  );

  /// 每层只检查一次整列是否有内容，只有 none 需要逐行决定是否占位。
  bool Function(MenuItem) _showSlot(MenuSlotPolicy? policy, bool Function(MenuItem) present) {
    if (policy == .none) return present;
    final visible = policy == .always || (policy != .hidden && widget.items.any(present));
    return (_) => visible;
  }

  double _slotWidth(Style? style) => Style.resolveLength(style?.width, double.infinity) ?? style?.iconSize ?? 16;

  Widget _slot(Object? icon, Style? style, double width) => Div(
    style: Style(width: width),
    child: icon == null
        ? null
        : ExcludeSemantics(
            child: Div(style: style, child: icon),
          ),
  );

  Widget _buildPanel() {
    final items = widget.items;
    final style = _style;
    final showLeading = _showSlot(style.leadingPolicy, (item) => item.leading != null);
    final showTrailing = _showSlot(style.trailingPolicy, (item) => item.trailing != null || item.children.isNotEmpty);
    final showShortcut = _showSlot(style.shortcutPolicy, (item) => item.shortcut != null);
    final leadingWidth = _slotWidth(style.leadingStyle);
    final trailingWidth = _slotWidth(style.trailingStyle);
    final leadingGap = style.leadingGap ?? 0;
    final touch = _touch;
    final itemStyle = style.itemStyle ?? (touch ? _touchItem : _defaultItem);
    final insets = (itemStyle.padding?.horizontal ?? 0) + (itemStyle.margin?.horizontal ?? 0);
    final shortcutStyle = Style(
      padding: EdgeInsetsDirectional.only(start: style.shortcutGap ?? 0),
      textAlign: .end,
      maxLines: 1,
      textOverflow: .ellipsis,
    ).merge(style.shortcutStyle);

    Widget shortcutText(String label) {
      if (style.shortcutStyle == null || shortcutStyle.color != null || shortcutStyle.opacity != null) {
        return Div(style: shortcutStyle, child: label);
      }
      // 在行内订阅级联文字色，让焦点、按压和子菜单选中态共用同一套判断。
      return Builder(
        builder: (context) {
          final color = Div.of(context).textStyle.color;
          final foreground = color != null && color.isDark ? color.withValues(alpha: color.a * .54) : color;
          return Div(
            style: shortcutStyle.copyWith(color: foreground),
            child: label,
          );
        },
      );
    }

    Widget content(MenuItem item) {
      final icon = item.trailing ?? (item.children.isEmpty ? null : style.submenuIcon ?? '›');
      final hasLeading = showLeading(item);
      final hasTrailing = showTrailing(item);
      final hasShortcut = showShortcut(item);
      final shortcutLabel = hasShortcut ? item.shortcut?.label : null;
      return Row(
        children: [
          if (hasLeading) ...[
            _slot(item.leading, style.leadingStyle, leadingWidth),
            Div(style: Style(width: leadingGap)),
          ],
          Expanded(
            child: _MenuCell(
              fixed: insets + (hasLeading ? leadingWidth + leadingGap : 0) + (hasTrailing ? trailingWidth : 0),
              child: Text(item.title, maxLines: 1, overflow: .ellipsis),
            ),
          ),
          if (hasShortcut) _MenuCell(shortcut: true, child: shortcutLabel == null ? null : shortcutText(shortcutLabel)),
          if (hasTrailing) _slot(icon, style.trailingStyle, trailingWidth),
        ],
      );
    }

    // 触屏面板把上下留白划给首尾行。滑到圆角附近松手时仍能命中首尾命令。
    final padding = touch ? style.style?.padding?.resolve(Directionality.of(context)) : null;
    final incoming = widget._incoming;
    final top = padding?.top ?? 0.0;
    final bottom = padding?.bottom ?? 0.0;
    final panel = top == 0 && bottom == 0
        ? style.style
        : style.style!.copyWith(padding: padding!.copyWith(top: 0, bottom: 0));

    Widget buildRow(int index) {
      final item = items[index];
      final before = index == 0 && incoming == null ? top : 0.0;
      final after = index == items.length - 1 ? bottom : 0.0;
      if (item.isDivider) {
        final line = style.dividerStyle ?? const Style(height: 1);
        return MenuDivider(_extendEdge(line, before, after));
      }
      final rowStyle = _extendEdge(itemStyle, before, after);
      Widget body = content(item);
      if (touch && !item.disabled && item.children.isNotEmpty) {
        final flight = _flight?.branch;
        if (flight != null && flight.index == index) {
          // 内容已移到前景。保留原行的尺寸和焦点节点，不让列表跳动。
          body = _MenuCell(
            child: SizedBox(
              width: flight.row.width,
              height: max(0, flight.row.height - (rowStyle.padding?.vertical ?? 0)),
            ),
          );
        } else {
          body = KeyedSubtree(key: _rowKeys.putIfAbsent(index, GlobalKey.new), child: body);
        }
      }
      final row = _buildItem(index, rowStyle, body, touch: touch);
      // 包在锚点 Builder 外面，保持子菜单定位读取到行本身的 RenderDiv。
      return touch && !item.disabled ? TouchAction(child: row) : row;
    }

    final controller = touch ? (_touchScroll ??= ScrollController(keepScrollOffset: false)) : null;
    Widget list = Scroll.sliver(
      controller: controller,
      shrinkWrap: true,
      primary: false,
      slivers: [
        SliverToBoxAdapter(
          child: Column(
            mainAxisSize: .min,
            crossAxisAlignment: .stretch,
            children: [for (var i = 0; i < items.length; i++) buildRow(i)],
          ),
        ),
      ],
    );
    if (controller != null) {
      list = CustomPaint(
        foregroundPainter: _Thumb(controller, ThemeModeProvider.isDark(context), Directionality.of(context) == .rtl),
        child: list,
      );
      if (incoming != null) {
        final divider = items.first.isDivider ? null : MenuDivider(style.dividerStyle ?? const Style(height: 1));
        list = incoming.buildCard(list, divider);
      }
      list = TouchActionScope(scrollController: controller, child: list);
      if (items.any((item) => !item.disabled && item.children.isNotEmpty)) {
        list = _MobileSubmenu.fadeContents(_flight?.progress, list);
      }
    }
    return Div(
      semantics: Semantics(container: true, explicitChildNodes: true, role: SemanticsRole.menu),
      style: panel,
      event: touch
          ? null
          : Event(
              onPointerEnter: (_) {
                if (widget.hoverIntent.enterable) widget._parent?._hover?.intent.pointerEntered(open: false);
              },
              onPointerExit: (e) => _leavePanel(e.globalPosition),
            ),
      child: _MenuLayout(
        fillWidth: incoming != null || Dimension.parse(style.style?.width) != null,
        minShortcutWidth: style.minShortcutWidth ?? 0,
        child: list,
      ),
    );
  }

  /// 把面板留白计入首尾行的命中区域和固定尺寸，保留百分比等相对尺寸的声明。
  static Style _extendEdge(Style style, double top, double bottom) {
    if (top == 0 && bottom == 0) return style;
    final inset = EdgeInsets.only(top: top, bottom: bottom);
    Object? extend(Object? length) => length is num ? length + inset.vertical : length;
    return style.copyWith(
      padding: style.padding?.add(inset) ?? inset,
      minHeight: extend(style.minHeight),
      height: extend(style.height),
    );
  }

  @override
  void didUpdateWidget(Menu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hoverIntent != oldWidget.hoverIntent) _cancelHover();
    if (widget.items != oldWidget.items) _close();
  }

  @override
  void dispose() {
    _cancelHover();
    _endFlight();
    _touchScroll?.dispose();
    _nextScope?.dispose();
    super.dispose();
  }

  /// 点击、语义激活和快捷键共用命令出口。先执行命令，避免关闭面板使选区等上下文失效。
  void _invoke(MenuItem item) {
    _cancelHover();
    final focus = FocusManager.instance;
    final previous = focus.primaryFocus;
    try {
      item.onPressed?.call();
    } finally {
      // requestFocus 默认延后生效。先落实命令指定的新焦点，避免立即退场时被旧焦点覆盖。
      focus.applyFocusChangesIfNeeded();
      if (mounted) {
        _root._close(restoreFocus: widget.onClose == null && focus.primaryFocus == previous);
        widget.onClose?.call();
      }
    }
  }

  void _close({bool restoreFocus = false}) {
    _cancelHover();
    if (restoreFocus) _open?.anchor.requestFocus();
    if (_open != null) _popup.currentState?.close();
  }

  /// Popup 开始退场时已通知关闭，但这一行到最后一帧才能从浮层交回列表。
  void _onFlight() {
    if (mounted && _flight?.progress.isDismissed == true) setState(_endFlight);
  }

  Future<void> _show(int index, BuildContext row, {bool enter = false, Widget? header}) async {
    if (!row.mounted || Popup.maybeOf(context)?.isOpen == false) return;
    if (_open?.index != index) {
      // 通过行本身取锚点，语义点击时该行可能还没有焦点。
      final render = row.findRenderObject() as RenderDiv;
      final anchor = render.eventFocus!.node;
      // 使用面板内坐标，保留列表滚动距离，不把外层的进场缩放重复计入锚点。
      final panel = anchor.nearestScope!.context!.findRenderObject()!;
      final rect = render.localToGlobal(Offset.zero, ancestor: panel) & render.size;
      _nextScope ??= FocusScopeNode();
      final branch = (index: index, anchor: anchor, row: rect);
      setState(() => _open = branch);
      final popup = _popup.currentState!..open();
      if (header != null && popup.isOpen) _startFlight(branch, header, popup.animation!);
    }
    // 触屏只让最上层接收键盘返回，不依赖焦点绘制按压态。
    if (!enter && (!_touch || !_root.widget.autofocus)) return;
    await WidgetsBinding.instance.endOfFrame;
    if (mounted && _open?.index == index) _nextScope?.traversalDescendants.firstOrNull?.requestFocus();
  }

  /// 子菜单在独立浮层中，不能依赖焦点树把未命中的按键转发给父菜单。
  bool _handleShortcut(KeyEvent event) {
    if (event is! KeyDownEvent || event.synthesized) return false;
    for (_MenuState? menu = this; menu != null; menu = menu.widget._parent) {
      for (final item in menu.widget.items) {
        final shortcut = item.shortcut;
        if (shortcut == null || shortcut.trigger != event.logicalKey || item.children.isNotEmpty) continue;
        if (!shortcut.accepts(event, HardwareKeyboard.instance)) continue;
        // 禁用命令仍占用组合键，避免穿透到父菜单或底层编辑器。
        if (!item.disabled && Popup.maybeOf(context)?.isOpen != false) {
          _invoke(item);
        }
        return true;
      }
    }
    return false;
  }

  KeyEventResult _onKey(FocusNode scope, KeyEvent event) {
    if (event is KeyUpEvent) return .ignored;
    if (_handleShortcut(event)) return .handled;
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

  Widget _buildItem(int index, Style itemStyle, Widget content, {required bool touch}) {
    final item = widget.items[index];
    final branch = item.children.isNotEmpty;
    final expanded = _open?.index == index;
    Widget row([BuildContext? anchor]) {
      void activate({bool enter = true}) {
        if (item.disabled || Popup.maybeOf(context)?.isOpen == false) return;
        if (anchor != null) {
          _cancelHover();
          _show(index, anchor, enter: enter, header: touch ? _header(itemStyle, content) : null);
        } else {
          _invoke(item);
        }
      }

      return Div(
        disabled: item.disabled,
        selected: expanded,
        style: itemStyle,
        semantics: Semantics(
          container: true,
          mergeDescendants: true,
          role: SemanticsRole.menuItem,
          enabled: !item.disabled,
          expanded: branch ? expanded : null,
          onTap: item.disabled ? null : activate,
        ),
        event: item.disabled
            ? null
            : Event(
                config: touch
                    ? const EventConfig(keyboardActivation: .enter, delayTouchUp: Duration.zero)
                    : const EventConfig(keyboardActivation: .enter),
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
                  // 退场停止命中也会合成移出事件，此时让面板移除时统一归还焦点。
                  if (e.hasPrimaryFocus && Popup.maybeOf(context)?.isOpen != false) e.unfocus();
                },
                onKeyDown: (e) {
                  // 这两类按键会在行内消费，必须先匹配组合键（例如 Ctrl+Enter）。
                  final expand = branch && e.logicalKey == LogicalKeyboardKey.arrowRight;
                  final enter =
                      e.logicalKey == LogicalKeyboardKey.enter || e.logicalKey == LogicalKeyboardKey.numpadEnter;
                  if (!expand && !enter) return;
                  if (_handleShortcut(e.originalEvent)) {
                    e.preventDefault();
                    return;
                  }
                  if (!expand) return;
                  e.preventDefault();
                  activate();
                },
              ),
        child: content,
      );
    }

    if (!touch && item.disabled && _open != null) {
      return Div(
        event: Event(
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
    // 根弹窗销毁整个菜单链时，子面板可能跳过退场直接移除。
    if (_flight != null && _popup.currentState?.animation == null) _endFlight();
    if (widget.items.isEmpty) return const Div(style: Style(width: 0, height: 0));
    // 焦点域只包住本层列表，上下键不会走进其他面板。
    Widget panel = FocusScope(
      node: widget._parent?._nextScope,
      autofocus: widget.autofocus,
      onKeyEvent: _onKey,
      child: _buildPanel(),
    );
    // 子面板位于独立的浮层，点击它仍属于根面板的内部操作。
    final root = _root;
    final host = Popup.maybeOf(root.context);
    if (host == null || (root != this && host.widget.dismissOn.contains(PopupDismiss.outsidePress))) {
      panel = TapRegion(
        groupId: host ?? root,
        behavior: HitTestBehavior.opaque,
        onTapOutside: root == this && _open != null ? (_) => _close() : null,
        child: panel,
      );
    }
    if (!widget.items.any((item) => !item.disabled && item.children.isNotEmpty)) return panel;
    final open = _open;
    final item = open == null ? null : widget.items[open.index];
    final flight = _flight;
    Widget submenu(BuildContext context) => Menu._submenu(item!, this, flight);
    void onOpenChanged(bool visible) {
      if (visible) return;
      _cancelHover();
      setState(() => _open = null);
    }

    if (_touch) {
      final transition = _MobileSubmenu(
        row: open?.row ?? Rect.zero,
        progress: flight?.progress ?? kAlwaysDismissedAnimation,
        width: item?.submenuStyle?.style?.width,
        group: host ?? root,
        padding: widget.viewportPadding,
        reducedMotion: MediaQuery.maybeDisableAnimationsOf(context) == true,
      );
      return Popup(
        key: _popup,
        placement: .center,
        viewportPadding: EdgeInsets.zero, // 返回区覆盖安全视口，面板内缩由过渡层处理。
        preventBack: true,
        transition: transition,
        onOpenChanged: onOpenChanged,
        builder: submenu,
        child: transition.buildParent(panel),
      );
    }

    final left = Popup.watch(context)?.geometry?.direction == AxisDirection.left;
    final padding = item?.submenuStyle?.style?.padding ?? _style.style?.padding;
    return Popup(
      key: _popup,
      placement: left ? .leftStart : .rightStart,
      offset: _style.submenuOffset ?? Offset.zero,
      crossOffset: open == null ? 0 : open.row.top - (padding?.resolve(Directionality.of(context)).top ?? 0),
      viewportPadding: widget.viewportPadding,
      preventBack: true,
      onOpenChanged: onOpenChanged,
      builder: submenu,
      child: panel,
    );
  }
}

extension _MenuHover on _MenuState {
  bool _acceptsHover(PointerEventDetails event) =>
      !event.defaultPrevented && (widget.hoverIntent.devices?.contains(event.pointerEvent.kind) ?? true);

  void _cancelHover() {
    _hover?.intent.dispose();
    _hover = null;
    _expiry?.cancel();
    _expiry = null;
  }

  void _enterRow(int index, BuildContext? anchor, PointerEventDetails event) {
    if (!_acceptsHover(event) || event.buttons != 0) return;
    // 触屏设备的外接鼠标仍可移交键盘焦点，但不会悬停展开或切换分支。
    if (_touch) {
      if (_open == null) event.requestFocus();
      return;
    }
    if (_open?.index != index && _towardChild(event.globalPosition, event.delta)) return;
    event.requestFocus();
    if (_open?.index == index) {
      _hover?.intent.pointerEntered(open: false);
    } else if (_hover?.index != index) {
      // 切换行立即清理旧分支，只有新分支的展开需要等待。
      _close();
      if (anchor != null) _waitForHover(index, anchor, event.globalPosition);
    }
  }

  // 每层只跟踪一个候选行。移出、切换输入方式或更换数据时直接销毁旧等待。
  void _waitForHover(int index, BuildContext row, Offset point) {
    final config = widget.hoverIntent;
    void open() {
      if (!mounted || !row.mounted || _hover?.index != index) return;
      final node = (row.findRenderObject() as RenderDiv).eventFocus?.node;
      // 零延迟时焦点请求还在本次事件的微任务队列中。
      if ((config.openDelay > Duration.zero && node?.hasPrimaryFocus != true) ||
          Popup.maybeOf(_root.context)?.isOpen == false) {
        _cancelHover();
        return;
      }
      _show(index, row);
      if (config.showDuration case final duration?) _expiry = Timer(duration, _close);
    }

    final intent = HoverIntentMachine(
      config: config,
      requestOpen: open,
      requestClose: _close,
      rectsOf: () => [
        if (_open case final open?) open.anchor.rect,
        if (_nextScope?.context?.mounted == true) _nextScope!.rect,
      ],
    );
    _hover = (index: index, intent: intent);
    if (config.openDelay <= Duration.zero) return open();
    intent.pointerEntered(position: point);
  }

  void _leavePanel(Offset point) {
    final config = widget.hoverIntent;
    if (config.enterable &&
        _open != null &&
        _nextScope?.context?.mounted == true &&
        _nextScope!.rect.inflate(1).contains(point)) {
      return;
    }
    if (_open == null || _hover == null || (config.closeOnExit && config.closeDelay == Duration.zero)) {
      _close();
    } else {
      _hover!.intent.pointerExited();
    }
    final parent = widget._parent;
    if (parent != null && parent._open?.anchor.nearestScope?.rect.contains(point) == false) {
      parent._leavePanel(point);
    }
  }

  // 沿指针移动方向投影到子菜单近边。左右翻转后仍使用实际面板位置。
  bool _towardChild(Offset point, Offset delta) {
    final config = widget.hoverIntent;
    if (!config.enterable ||
        !config.safePolygon ||
        delta.dx.abs() <= delta.dy.abs() ||
        _open == null ||
        _nextScope?.context?.mounted != true) {
      return false;
    }
    final rect = _nextScope!.rect.inflate(config.safePolygonPadding);
    final distance = (delta.dx > 0 ? rect.left : rect.right) - point.dx;
    if (distance * delta.dx < 0) return false;
    final y = point.dy + distance * delta.dy / delta.dx;
    return y >= rect.top && y <= rect.bottom;
  }
}

/// 定宽时只测量快捷键列，自适应时再测量标题。图标与间距使用行内已知的固定宽度。
class _MenuLayout extends SingleChildRenderObjectWidget {
  const _MenuLayout({required this.fillWidth, required this.minShortcutWidth, required super.child});

  final bool fillWidth;
  final double minShortcutWidth;

  @override
  _RenderMenuLayout createRenderObject(BuildContext context) => _RenderMenuLayout(fillWidth, minShortcutWidth);

  @override
  void updateRenderObject(BuildContext context, _RenderMenuLayout renderObject) {
    renderObject
      ..fillWidth = fillWidth
      ..minShortcutWidth = minShortcutWidth;
  }
}

class _RenderMenuLayout extends RenderProxyBox {
  _RenderMenuLayout(this._fillWidth, this._minShortcutWidth);

  bool _fillWidth;
  set fillWidth(bool value) {
    if (_fillWidth == value) return;
    _fillWidth = value;
    markNeedsLayout();
  }

  double _minShortcutWidth;
  set minShortcutWidth(double value) {
    if (_minShortcutWidth == value) return;
    _minShortcutWidth = value;
    markNeedsLayout();
  }

  final cells = <_RenderMenuCell>{};

  @override
  void performLayout() {
    // Div 将显式宽度扣除 padding 后作为宽松上限；无界时仍需按内容定宽。
    final fill = constraints.hasBoundedWidth && (_fillWidth || constraints.hasTightWidth);
    var title = 0.0;
    var shortcut = 0.0;
    var fixed = 0.0;
    for (final cell in cells) {
      if (cell.shortcut) {
        final width = cell.child?.getMaxIntrinsicWidth(double.infinity) ?? 0;
        shortcut = max(shortcut, max(_minShortcutWidth, width.ceilToDouble()));
      } else {
        fixed = max(fixed, cell.fixed);
        if (!fill) {
          final width = cell.child?.getMaxIntrinsicWidth(double.infinity) ?? 0;
          title = max(title, width + cell.fixed);
        }
      }
    }
    // 窄窗口至少为标题留出 24，剩余宽度才分给快捷键。
    shortcut = min(shortcut, max(0, constraints.maxWidth - fixed - 24));
    final column = BoxConstraints.tightFor(width: shortcut);
    invokeLayoutCallback<BoxConstraints>((_) {
      for (final cell in cells) {
        if (cell.shortcut) cell.additionalConstraints = column;
      }
    });
    final width = fill ? constraints.maxWidth : title + shortcut;
    child!.layout(constraints.tighten(width: width), parentUsesSize: true);
    size = child!.size;
  }
}

class _MenuCell extends SingleChildRenderObjectWidget {
  const _MenuCell({this.shortcut = false, this.fixed = 0, required super.child});

  final bool shortcut;
  final double fixed;

  @override
  _RenderMenuCell createRenderObject(BuildContext context) => _RenderMenuCell(shortcut, fixed);

  @override
  void updateRenderObject(BuildContext context, _RenderMenuCell renderObject) {
    renderObject.fixed = fixed;
  }
}

class _RenderMenuCell extends RenderConstrainedBox {
  _RenderMenuCell(this.shortcut, this._fixed) : super(additionalConstraints: const BoxConstraints());

  final bool shortcut;
  late _RenderMenuLayout _layout;

  double _fixed;
  double get fixed => _fixed;
  set fixed(double value) {
    if (_fixed == value) return;
    _fixed = value;
    if (attached) _layout.markNeedsLayout();
  }

  @override
  void attach(PipelineOwner owner) {
    super.attach(owner);
    var ancestor = parent;
    while (ancestor is! _RenderMenuLayout) {
      ancestor = ancestor!.parent;
    }
    _layout = ancestor;
    _layout.cells.add(this);
  }

  @override
  void detach() {
    _layout.cells.remove(this);
    super.detach();
  }
}

/// 触屏列表的滚动位置指示条。内容无需滚动时不绘制。
class _Thumb extends CustomPainter {
  _Thumb(this.scroll, this.dark, this.rtl) : super(repaint: scroll);
  final ScrollController scroll;
  final bool dark, rtl;

  @override
  void paint(Canvas canvas, Size size) {
    if (scroll.positions.length != 1 || !scroll.position.hasContentDimensions) return;
    final max = scroll.position.maxScrollExtent;
    if (max <= 0) return;
    final h = size.height * size.height / (size.height + max);
    final y = (size.height - h) * (scroll.offset / max).clamp(0, 1);
    final rect = Rect.fromLTWH(rtl ? 2 : size.width - 5, y, 3, h);
    canvas.drawRRect(
      RRect.fromRectAndRadius(rect, const Radius.circular(2)),
      Paint()..color = dark ? const Color(0x66ffffff) : const Color(0x66000000),
    );
  }

  @override
  bool shouldRepaint(_Thumb old) => scroll != old.scroll || dark != old.dark || rtl != old.rtl;
}
