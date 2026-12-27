part of 'menu.dart';

/// 锚定到触发器的 Windows 下拉菜单。默认单击或 Enter 打开，靠近边缘时自动翻转。
class const WinPopupMenu({
  super.key,
  required final Widget child,
  final List<MenuItem> items = const [],

  /// 动态菜单优先，打开前与构建时读取，空列表不会打开。
  final ValueGetter<List<MenuItem>>? getItems,
  final GlobalKey<PopupState>? popupKey,
  final ValueChanged<bool>? onOpenChanged,

  /// 默认跟随阅读方向对齐到触发器的起点。
  final PopupPlacement? placement,
  final double spacing = 0,
  final EdgeInsets viewportPadding = const EdgeInsets.all(4),
  final Set<PopupTrigger> triggers = const {.click},
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,
  final MenuStyle? style,
  final PopupTransition? transition,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) => base.PopupMenu(
    popupKey: popupKey,
    placement: placement ?? PopupPlacement.bottomLeading(context),
    spacing: spacing,
    viewportPadding: viewportPadding,
    triggers: triggers,
    onOpenChanged: onOpenChanged,
    transition: transition,
    popupBuilder: _WinCommandPanel.wrap,
    menus: items,
    getMenus: getItems,
    menuBuilder: (context, items) => WinMenu(
      items: items,
      style: style,
      hoverIntent: hoverIntent,
      viewportPadding: viewportPadding,
      onClose: Popup.of(context).close,
    ),
    child: child,
  );
}

/// Windows 上下文菜单。Win10 使用资源管理器的右键外观，不沿用菜单栏下拉框的蓝色命令行。
/// 右键或长按按指针定位；后代持焦时还支持菜单键和 Shift+F10。
/// 持焦编辑器的输入法正在组字时不接管键盘，不影响显式的右键或长按。
class const WinContextMenu({
  super.key,
  required final Widget child,
  final List<MenuItem> items = const [],

  /// 每次打开时动态读取，优先于 [items]，应无副作用。
  final ValueGetter<List<MenuItem>>? getItems,
  final GlobalKey<PopupState>? popupKey,
  final ValueChanged<bool>? onOpenChanged,
  final Offset offset = Offset.zero,
  final EdgeInsets viewportPadding = const EdgeInsets.all(4),
  final Set<PopupTrigger> triggers = const {.rightClick, .longPress},
  final HoverIntent hoverIntent = Menu.defaultHoverIntent,
  final MenuStyle? style,
  final PopupTransition? transition,
}) extends StatefulWidget {
  List<MenuItem> get _items => getItems?.call() ?? items;

  /// 只让打开的面板订阅主题和视口。列表中即使有几百个触发器，换肤时也无需为每行合并样式。
  /// 用这一版配置构建，不能让上一个正在退场的面板读到下一次打开的命令。
  Widget _buildMenu(BuildContext context, {required bool cues}) {
    final skin = _MenuSkin(context, viewportPadding: viewportPadding, shell: true);
    return Menu.popup(
      context,
      items: _items,
      hoverIntent: hoverIntent,
      viewportPadding: viewportPadding,
      desktop: skin.inline ? false : null,
      backIcon: _MenuSkin.backIcon,
      style: skin.panel.merge(style),
      itemBuilder: skin.decorateRow,
      itemStyleBuilder: skin.branchStyle,
      itemTitleBuilder: cues ? WinMenu._cue : null,
      accessKey: WinMenu._accessKey,
    );
  }

  @override
  State<WinContextMenu> createState() => _WinContextMenuState();
}

class _WinContextMenuState extends State<WinContextMenu> {
  late final _fallback = GlobalKey<PopupState>();
  bool _cues = false;

  GlobalKey<PopupState> get _key => widget.popupKey ?? _fallback;

  /// 键盘模式优先锚定真正持焦的后代；若空列表被拒绝，允许外层继续响应。
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!const Shortcut(LogicalKeyboardKey.contextMenu).matches(event) &&
        !const Shortcut(LogicalKeyboardKey.f10, shift: true).matches(event)) {
      return .ignored;
    }
    final popup = _key.currentState;
    if (popup == null || popup.isOpen) return .ignored;
    final focus = FocusManager.instance.primaryFocus?.context;
    if (_WinCommandPanel.isComposing(focus)) return .ignored;
    final render = (focus ?? context).findRenderObject();
    if (render is! RenderBox || !render.attached || !render.hasSize) return .ignored;
    final anchor = Directionality.of(context) == .rtl
        ? render.size.bottomRight(Offset.zero)
        : render.size.bottomLeft(Offset.zero);
    popup.open(position: render.localToGlobal(anchor));
    if (!popup.isOpen) return .ignored;
    // onOpening 同步清掉了上一轮的标记，首帧构建前只为这次键盘展示打开助记线。
    _cues = true;
    return .handled;
  }

  @override
  Widget build(BuildContext context) {
    // 直接沿用核心指针弹窗，保留空列表否决与键盘打开逻辑，不在每个触发器上创建菜单。
    final source = widget;
    final target = Popup.pointer(
      key: _key,
      offset: widget.offset,
      viewportPadding: widget.viewportPadding,
      triggers: widget.triggers,
      preventBack: true,
      onOpening: (_) {
        if (widget._items.isEmpty) return false;
        _cues = false;
        return true;
      },
      onOpenChanged: widget.onOpenChanged,
      transition: widget.transition,
      popupBuilder: _WinCommandPanel.wrap,
      builder: (context) => source._buildMenu(context, cues: _cues),
      child: widget.child,
    );
    if (widget.triggers.isEmpty) return target;
    return Focus(canRequestFocus: false, includeSemantics: false, onKeyEvent: _onKey, child: target);
  }
}

/// 文档、表单和只读文字块共用 Win32 右键菜单。沿用本轮命令的权限、语言和失效检查，
/// 不额外创建弹层或剪贴板监听；几何变化只重新定位，不重新生成命令。
class WinSelectionStyle extends SelectionStyle {
  const WinSelectionStyle();

  @override
  SelectionMenuBuilder get contextMenuBuilder => _contextMenu;

  static Widget _contextMenu(BuildContext context, SelectionMenuState state) {
    final menu = WinMenu(
      style: _MenuSkin(context, viewportPadding: const .all(4)).selection,
      items: [
        for (final item in SelectionMenus.items(context, state)) ...[
          if (item.shortcut == Shortcut.selectAll) const .divider(),
          item,
        ],
      ],
      onClose: state.close,
    );
    final panel = _WinCommandPanel(onDismiss: state.close, child: menu);
    return SelectionMenuPositioned(state: state, builder: (_, _) => panel);
  }
}

/// 仅在 Windows 下拉/右键面板打开时记录归还位置，不给每个触发器注册全局监听。
class const _WinCommandPanel({required final Widget child, final VoidCallback? onDismiss}) extends StatefulWidget {
  static Widget wrap(BuildContext context, Widget? child) => _WinCommandPanel(child: child!);

  /// 组字阶段，菜单快捷键不能抢走输入连接。只在命中菜单键时读取持焦编辑器，
  /// 不订阅文本变化，也不让窗口内其他输入框的旧候选影响当前控件。
  static bool isComposing(BuildContext? focus) {
    if (focus == null || !focus.mounted) return false;
    final editor = focus.findAncestorStateOfType<EditableState>();
    if (editor != null) return editor.isComposing;
    final value = focus.findAncestorStateOfType<EditableTextState>()?.widget.controller.value;
    return value != null && value.isComposingRangeValid && !value.composing.isCollapsed;
  }

  /// 从面板转入菜单栏时保留触发前的焦点。Alt / F10 主动收起整组命令；
  /// 鼠标按下已有外部关闭流程，只读归还位置，不重复触发关闭。
  static FocusNode? takeOver({bool dismiss = true}) {
    final focus = FocusManager.instance.primaryFocus;
    final context = focus?.context;
    if (context == null || !context.mounted) return focus;
    final panel = context.findAncestorStateOfType<_WinCommandPanelState>();
    if (panel == null) return focus;
    if (dismiss) {
      // 选区面板挂在自己的 OverlayPortal 下，不能误关编辑器所在的弹窗。
      final close = panel.widget.onDismiss;
      if (close != null) {
        close();
      } else {
        Popup.of(panel.context).close(immediate: true);
      }
    }
    return panel.previous;
  }

  @override
  State<_WinCommandPanel> createState() => _WinCommandPanelState();
}

class _WinCommandPanelState extends State<_WinCommandPanel> {
  // 只在面板首次挂载、子菜单自动聚焦之前拍快照，不能在换肤或重建时覆盖。
  final previous = FocusManager.instance.primaryFocus;

  /// Home / End 只在当前命令面板内跳转，不把焦点交给底层表格或另一层菜单。
  KeyEventResult _edge(FocusNode node, KeyEvent event) {
    final first = const Shortcut(LogicalKeyboardKey.home).matches(event);
    if (!first && !const Shortcut(LogicalKeyboardKey.end).matches(event)) return .ignored;
    final scope = FocusManager.instance.primaryFocus?.nearestScope;
    if (scope == null || !scope.ancestors.contains(node)) return .ignored;
    final targets = scope.traversalDescendants;
    final target = first ? targets.firstOrNull : targets.lastOrNull;
    if (target == null) return .ignored;
    FocusUtil.requestFocus(target, reason: .keyboard);
    if (target.context case final row? when row.mounted) {
      Scrollable.ensureVisible(row, alignment: first ? 0 : 1);
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) =>
      Focus(canRequestFocus: false, includeSemantics: false, onKeyEvent: _edge, child: widget.child);
}
