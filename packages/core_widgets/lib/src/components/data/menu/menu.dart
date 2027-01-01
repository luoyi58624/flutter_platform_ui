import 'dart:async' show Timer;
import 'dart:math' show max, min;
import 'dart:ui' show SemanticsRole;

import 'package:core_widgets/cores.dart';

import 'package:core_widgets/extensions.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:flutter/animation.dart' show Animation;
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart' show PointerEvent, PointerHoverEvent;
import 'package:flutter/rendering.dart' show PipelineOwner, RenderConstrainedBox, RenderProxyBox;
import 'package:flutter/services.dart' show KeyDownEvent, KeyEvent, KeyUpEvent, LogicalKeyboardKey;

import '../../app/index.dart' show Components, Tokens;
import '../../../styles/menu/platform.dart';
import '../../../events/event.dart';
import '../../../styles/menu.dart';
import '../../../styles/style/dimension.dart';
import '../../../styles/style/style.dart' hide Animation;

part 'rows.dart';
part 'desktop_interaction.dart';
part 'mobile/interaction.dart';
part 'mobile/submenu.dart';
part 'shared/keyboard.dart';
part 'shared/layout.dart';
part 'shared/panel.dart';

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
    this.desktop,
    this.backIcon,
    this.touchSelection = true,
    this.accessKey,
    this.onUnhandledKey,
  }) : _parent = null,
       _incoming = null;

  /// 在 [Popup.builder] 内构建菜单，执行命令后关闭所在弹窗。
  /// [context] 必须来自面板内部，不能使用触发器的上下文。
  factory Menu.popup(
    BuildContext context, {
    required List<MenuItem> items,
    MenuStyle? style,
    HoverIntent hoverIntent = defaultHoverIntent,
    EdgeInsets viewportPadding = EdgeInsets.zero,
  }) => Menu(
    items: items,
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
    style: style ?? const MenuStyle(),
    onClose: Popup.of(context).close,
  );

  Menu._submenu(MenuItem item, MenuState parent, this._incoming)
    : _parent = parent,
      items = item.children,
      style = parent._style.merge(item.submenuStyle),
      hoverIntent = parent.widget.hoverIntent,
      onClose = parent.widget.onClose,
      viewportPadding = parent.widget.viewportPadding,
      autofocus = false,
      desktop = parent.widget.desktop,
      backIcon = parent.widget.backIcon,
      touchSelection = parent.widget.touchSelection,
      accessKey = parent.widget.accessKey,
      onUnhandledKey = parent.widget.onUnhandledKey;

  /// 按显示顺序排列的菜单项，空列表不构建面板。
  final List<MenuItem> items;

  /// 使用桌面级联或触屏返回式交互；未指定时按当前平台选择，子菜单沿用根菜单的选择。
  final bool? desktop;

  /// 本层外观。子菜单默认继承，可通过 [MenuItem.submenuStyle] 覆盖。
  final MenuStyle style;

  /// 桌面默认连续悬停 400 毫秒展开，连续失焦 400 毫秒收起。
  static const defaultHoverIntent = HoverIntent(
    openDelay: Duration(milliseconds: 400),
    closeDelay: Duration(milliseconds: 400),
  );

  /// 桌面各层共用的焦点策略。新行的 [HoverIntent.openDelay] 和旧分支的
  /// [HoverIntent.closeDelay] 分别计时，返回原行或进入其子菜单会取消收起。
  ///
  /// 只有指针悬停才会延迟展开。行内移动不重置等待，穿过间隙进入子菜单会
  /// 保留父行焦点，从其他方向离开则失焦。上下键、Tab 和程序聚焦只移焦；
  /// 点击、Enter 和向前键（从右到左布局时为左键）显式展开时不等待。
  final HoverIntent hoverIntent;

  /// 选择叶子项时先调用 [MenuItem.onPressed]，再请求关闭根面板。
  /// 在根面板按 Esc 也会请求关闭。省略时面板可常驻页面。
  final VoidCallback? onClose;

  /// 子菜单与视口边缘的最小间距。
  final EdgeInsets viewportPadding;

  /// 是否在首次展示时让菜单接收键盘导航。
  final bool autofocus;

  /// 触屏返回首行的前缀。省略时使用当前平台的返回图标。
  /// 替换可见图标时仍保留原槽位的元素与状态，不复制父行内容。
  final Object? backIcon;

  /// 触屏是否支持按住滑选；关闭后仍可普通点击、滚动及使用键盘。
  final bool touchSelection;

  /// 为本层每个命令或分支提供一个无修饰的单字符助记键，返回 null 跳过。
  /// 省略时沿用平台默认策略。各层独立匹配，显式 [MenuItem.shortcut] 优先；同键取首项，禁用项只拦截。
  final String? Function(MenuItem item)? accessKey;

  /// 本逻辑菜单及其级联层均未处理的按键。宿主可补充菜单栏切换/Tab 退出等行为，
  /// 已匹配的命令、子菜单收起和行内激活不重复通知。不传时保持原有焦点冒泡。
  final KeyEventResult Function(KeyEvent event)? onUnhandledKey;

  bool get _hasBranches => items.any((item) => !item.disabled && item.children.isNotEmpty);

  final MenuState? _parent;
  final _MobileFlight? _incoming;

  @override
  // ignore: no_logic_in_create_state
  MenuState createState() => Components.instance.createMenuState();
}

typedef _Branch = ({int index, FocusNode anchor, Rect row});

/// 每层共享一个子菜单入口，末级只构建列表。
class MenuState extends State<Menu> {
  late MenuStyle _style;
  var _popup = GlobalKey<PopupState>();
  FocusScopeNode? _nextScope;
  _Branch? _open;
  _MenuInteraction? _platform;
  _MenuInteraction get _interaction => _platform!;
  MenuState get _root => widget._parent?._root ?? this;

  /// 系统命令和收纳栏给出完整的面板时，子菜单沿用相同的行策略。
  bool get _system => widget.style is SystemMenuStyle;

  /// 根菜单合并一次祖先配置和业务样式，子菜单只合并自身覆盖。
  @protected
  MenuStyle buildDefaultStyle() =>
      StyleContext(context).getVar<MenuStyle>(Tokens.menu)?.merge(widget.style) ?? widget.style;

  /// 在面板内计算默认行样式，公共实现再覆盖组样式和单项样式。
  @protected
  Style? buildItemStyle(BuildContext context, MenuItem item, MenuStyle style) => null;

  /// 仅装饰命令行，不替换它的语义和激活动作。
  @protected
  Widget decorateItem(MenuItem item, Div row) => row;

  /// 助记线不改变快捷键使用的原始标题。
  @protected
  Object? buildItemTitle(MenuItem item) => item.title;

  /// 默认按输入平台选择级联或触屏返回式菜单。
  @protected
  bool get desktop => widget.desktop ?? defaultTargetPlatform.isDesktop;

  /// 触屏返回首行优先使用指定的图标。
  @protected
  Object? get backIcon => widget.backIcon ?? Components.instance.icons.back;

  /// 显式的助记规则优先于平台习惯。
  @protected
  String? Function(MenuItem)? get accessKey => widget.accessKey;

  void _syncPlatform(bool desktop) {
    if (_platform != null) {
      if (desktop == (_platform is _DesktopMenu)) return;
      // 交互模式切换时连同旧平台的浮层一起卸载，不能沿用计时器或正在飞行的行。
      _interaction.dispose();
      _open = null;
      _popup = GlobalKey<PopupState>();
    }
    _platform = desktop ? _DesktopMenu(this) : _MobileMenu(this);
  }

  @override
  void didUpdateWidget(Menu oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.hoverIntent != oldWidget.hoverIntent) _platform?.cancelPending();
    if (widget.items != oldWidget.items) {
      _platform?._anchors.removeWhere(
        (index, _) =>
            index >= widget.items.length || widget.items[index].disabled || widget.items[index].children.isEmpty,
      );
      _close();
    }
  }

  @override
  void dispose() {
    _platform?.dispose();
    _nextScope?.dispose();
    super.dispose();
  }

  /// 点击、语义激活和快捷键共用命令出口。先执行命令，避免关闭面板使选区等上下文失效。
  void _invoke(MenuItem item) {
    _interaction.cancelPending();
    final focus = FocusManager.instance;
    final previous = focus.primaryFocus;
    try {
      item.onPressed?.call();
    } finally {
      // requestFocus 默认延后生效。先落实命令指定的新焦点，避免立即退场时被旧焦点覆盖。
      focus.applyFocusChangesIfNeeded();
      if (mounted) {
        final root = _root;
        final close = widget.onClose;
        // 先让宿主决定整组如何退场。常驻菜单或只通知、不关闭的宿主才需要自行收起分支。
        close?.call();
        if (root.mounted && root._open != null) {
          root._close(restoreFocus: close == null && focus.primaryFocus == previous);
        }
      }
    }
  }

  void _close({bool restoreFocus = false}) {
    _platform?.cancelPending();
    final anchor = _open?.anchor;
    if (restoreFocus && anchor != null && FocusUtil.canRestoreFocus(anchor)) FocusUtil.requestFocus(anchor);
    if (_open != null) _popup.currentState?.close();
  }

  /// 最后一帧交还前景标题时，父行要与子弹层一起重建。
  void _refresh(VoidCallback update) {
    if (mounted) setState(update);
  }

  void _onOpenChanged(bool visible) {
    if (visible) return;
    // 显式关闭由 _close 取消等待。旧分支失焦退场时，新行可能还在等待展开。
    setState(() => _open = null);
  }

  /// 两端都从真实行取得锚点。展开成功后，触屏交互可将原行交给子面板。
  void _show(int index, {FocusReason? enter, void Function(_Branch, Animation<double>)? onOpen}) {
    final item = _interaction._anchor(index);
    if (item == null || Popup.maybeOf(context)?.isOpen == false) return;
    if (_open?.index != index) {
      // 语义点击时该行可能还没有焦点，不能从当前主焦点反推锚点。
      final render = item.renderObject;
      final anchor = item.focusNode!;
      // 使用面板内坐标，保留列表滚动距离，不把外层的进场缩放重复计入锚点。
      final panel = anchor.nearestScope!.context!.findRenderObject()!;
      final rect = render.localToGlobal(Offset.zero, ancestor: panel) & render.size;
      _nextScope ??= FocusScopeNode();
      final branch = (index: index, anchor: anchor, row: rect);
      setState(() => _open = branch);
      final popup = _popup.currentState!..open();
      if (popup.isOpen) onOpen?.call(branch, popup.animation!);
    }
    if (enter != null) _focusChild(index, enter);
  }

  /// 等浮层挂载后才进入新焦点域，快速切换时不把焦点交给旧分支。
  Future<void> _focusChild(int index, FocusReason reason) async {
    await WidgetsBinding.instance.endOfFrame;
    if (!mounted || _open?.index != index) return;
    final first = _nextScope?.traversalDescendants.firstOrNull;
    if (first != null) FocusUtil.requestFocus(first, reason: reason);
  }

  @override
  Widget build(BuildContext context) {
    _syncPlatform(desktop);
    _style = widget._parent == null && !_system ? buildDefaultStyle() : widget.style;
    if (widget.items.isEmpty) return const Div(style: Style(width: 0, height: 0));
    // 焦点域只包住本层列表，上下键不会走进其他面板。
    Widget panel = FocusScope(
      node: widget._parent?._nextScope,
      autofocus: widget.autofocus,
      onKeyEvent: _onKey,
      child: _interaction.buildPanel(),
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
    if (!widget._hasBranches) return panel;
    return _interaction.buildSubmenu(panel, host ?? root);
  }
}
