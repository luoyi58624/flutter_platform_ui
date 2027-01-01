part of 'index.dart';

/// 锚定菜单和右键菜单共用 Windows 命令面板与焦点归还。
class WinPopupMenuState extends base.PopupMenuState {
  @override
  PopupPlacement get placement => widget.placement ?? .bottomLeading(context);

  @override
  double get spacing => widget.spacing ?? 0;

  @override
  EdgeInsets get viewportPadding => widget.viewportPadding ?? const .all(4);

  @override
  Widget Function(BuildContext, Widget)? get popupBuilder => widget.popupBuilder ?? _WinCommandPanel.wrap;
}

/// 编辑器未组字时，菜单键和 Shift+F10 在持焦控件的起始边缘打开同一右键菜单。
class WinContextMenuState extends base.ContextMenuState {
  late final _fallback = GlobalKey<PopupState>();
  bool _cues = false;

  @override
  GlobalKey<PopupState> get popupKey => widget.popupKey ?? _fallback;

  @override
  EdgeInsets get viewportPadding => widget.viewportPadding ?? const .all(4);

  @override
  TransitionBuilder? get popupBuilder =>
      widget.popupBuilder ??
      (context, child) => _WinCommandPanel(
        child: _MenuCues(enabled: _cues, shell: true, child: child!),
      );

  @override
  void onOpening() => _cues = false;

  /// 键盘模式优先锚定真正持焦的后代；若空列表被拒绝，允许外层继续响应。
  KeyEventResult _onKey(FocusNode node, KeyEvent event) {
    if (!const Shortcut(LogicalKeyboardKey.contextMenu).matches(event) &&
        !const Shortcut(LogicalKeyboardKey.f10, shift: true).matches(event)) {
      return .ignored;
    }
    final popup = popupKey.currentState;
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
    _cues = true;
    return .handled;
  }

  @override
  Widget build(BuildContext context) {
    final target = super.build(context);
    if (widget.triggers?.isEmpty == true) return target;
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
    final menu = Menu(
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
      Scroll.reveal(row, alignment: first ? 0 : 1);
    }
    return .handled;
  }

  @override
  Widget build(BuildContext context) =>
      Focus(canRequestFocus: false, includeSemantics: false, onKeyEvent: _edge, child: widget.child);
}
