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

import '../../base_widgets/app/index.dart' show Tokens;
import '../../events/event.dart';
import '../../styles/menu.dart';
import '../../styles/style/dimension.dart';
import '../../styles/style/style.dart' hide Animation;

part 'rows.dart';
part 'desktop_interaction.dart';
part 'mobile/interaction.dart';
part 'mobile/submenu.dart';
part 'shared/keyboard.dart';
part 'shared/layout.dart';
part 'shared/panel.dart';

/// 为每项提供品牌默认样式，菜单共享样式和 MenuItem.style 仍可逐字段覆盖。
typedef MenuItemStyleBuilder = Style? Function(BuildContext context, MenuItem item);

/// 装饰基础行（例如添加波纹），不得改变行根的盒模型、事件或焦点边界。
/// 分组标题和分隔线不经过装饰器，触屏子菜单的返回首行也使用同一装饰器。
typedef MenuItemBuilder = Widget Function(BuildContext context, MenuItem item, Div row);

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
    this.itemStyleBuilder,
    this.itemBuilder,
    this.itemTitleBuilder,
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
    MenuItemStyleBuilder? itemStyleBuilder,
    MenuItemBuilder? itemBuilder,
    Object? Function(MenuItem)? itemTitleBuilder,
    Object? backIcon,
    bool? desktop,
    bool touchSelection = true,
    String? Function(MenuItem)? accessKey,
  }) => Menu(
    items: items,
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
    style: style ?? const MenuStyle(),
    onClose: Popup.of(context).close,
    itemStyleBuilder: itemStyleBuilder,
    itemBuilder: itemBuilder,
    itemTitleBuilder: itemTitleBuilder,
    backIcon: backIcon,
    desktop: desktop,
    touchSelection: touchSelection,
    accessKey: accessKey,
  );

  Menu._submenu(MenuItem item, _MenuState parent, this._incoming)
    : _parent = parent,
      items = item.children,
      style = parent._style.merge(item.submenuStyle),
      hoverIntent = parent.widget.hoverIntent,
      onClose = parent.widget.onClose,
      viewportPadding = parent.widget.viewportPadding,
      autofocus = false,
      desktop = parent.widget.desktop,
      itemStyleBuilder = parent.widget.itemStyleBuilder,
      itemBuilder = parent.widget.itemBuilder,
      itemTitleBuilder = parent.widget.itemTitleBuilder,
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

  /// 每行的品牌默认外观，不会替换基础交互。
  final MenuItemStyleBuilder? itemStyleBuilder;

  /// 在事件和语义完成后装饰普通行。
  final MenuItemBuilder? itemBuilder;

  /// 命令标题的显示内容，返回 null 时沿用 [MenuItem.title]。只在可见面板内解析。
  /// 可在文字里标注助记字符，不替换菜单数据、测量规则或键盘匹配时的原始标题。
  final Object? Function(MenuItem)? itemTitleBuilder;

  /// 触屏返回首行的前缀。均为空则保留父行原有图标。
  /// 替换可见图标时仍保留原槽位的元素与状态，不复制父行内容。
  final Object? backIcon;

  /// 触屏是否支持按住滑选；关闭后仍可普通点击、滚动及使用键盘。
  final bool touchSelection;

  /// 为本层每个命令或分支提供一个无修饰的单字符助记键，返回 null 跳过。
  /// 不传时不启用。各层独立匹配，显式 [MenuItem.shortcut] 优先；同键取首项，禁用项只拦截。
  final String? Function(MenuItem item)? accessKey;

  /// 本逻辑菜单及其级联层均未处理的按键。宿主可补充菜单栏切换/Tab 退出等行为，
  /// 已匹配的命令、子菜单收起和行内激活不重复通知。不传时保持原有焦点冒泡。
  final KeyEventResult Function(KeyEvent event)? onUnhandledKey;

  bool get _hasBranches => items.any((item) => !item.disabled && item.children.isNotEmpty);

  final _MenuState? _parent;
  final _MobileFlight? _incoming;

  @override
  State<Menu> createState() => _MenuState();
}

typedef _Branch = ({int index, FocusNode anchor, Rect row});

/// 每层共享一个子菜单入口，末级只构建列表。
class _MenuState extends State<Menu> {
  late MenuStyle _style;
  var _popup = GlobalKey<PopupState>();
  FocusScopeNode? _nextScope;
  _Branch? _open;
  _MenuInteraction? _platform;
  _MenuInteraction get _interaction => _platform!;
  _MenuState get _root => widget._parent?._root ?? this;

  @override
  void didChangeDependencies() {
    super.didChangeDependencies();
    _syncPlatform();
  }

  void _syncPlatform() {
    final desktop = widget.desktop ?? defaultTargetPlatform.isDesktop;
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
    if (widget.desktop != oldWidget.desktop) _syncPlatform();
    if (widget.hoverIntent != oldWidget.hoverIntent) _interaction.cancelPending();
    if (widget.items != oldWidget.items) {
      _interaction._anchors.removeWhere(
        (index, _) =>
            index >= widget.items.length || widget.items[index].disabled || widget.items[index].children.isEmpty,
      );
      _close();
    }
  }

  @override
  void dispose() {
    _interaction.dispose();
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
    _interaction.cancelPending();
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
    // 面板与各类行只合并一次；子菜单在父级结果上叠加自身的 submenuStyle。
    _style = widget._parent == null
        ? StyleContext(context).getVar<MenuStyle>(Tokens.menu)?.merge(widget.style) ?? widget.style
        : widget.style;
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
