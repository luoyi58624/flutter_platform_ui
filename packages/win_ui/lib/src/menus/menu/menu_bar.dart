part of 'index.dart';

/// Windows 横向菜单栏。使用 MenuItem.children 声明下拉命令，支持嵌套与动态禁用。
///
/// 例如 WinMenuBar(items: [MenuItem(title: '文件(F)', children: commands)])。
/// 每个窗口通常保留一条开启 [globalShortcuts] 的主菜单栏。
class WinMenuBar extends base.MenuBar {
  const WinMenuBar({
    super.key,
    required super.items,
    super.disabled,
    super.autofocus,
    super.style,
    super.itemStyle,
    super.menuStyle,
    super.itemKey,
    super.viewportPadding = const .symmetric(vertical: 4),
    super.hoverIntent,
    super.transition,
    this.compact = true,
    this.globalShortcuts = true,
    this.accessKey,
  });

  /// 焦点在同一路由的其他控件时，允许 Alt / F10 和 Alt+助记键进入菜单栏。
  /// 输入法组字时将这些按键留给当前编辑器，确认候选后恢复菜单导航。
  /// 叶子命令仍由核心菜单按持焦范围分发，不在窗口注册 Ctrl+C 等编辑命令。
  final bool globalShortcuts;

  /// 默认使用经典桌面窗口的 20 像素菜单行（100% 缩放）。设为 false 保留宽松行距。
  /// 字号放大时随文本增高，不缩小命中区。
  final bool compact;

  /// 指定顶层项的单个助记字符；返回 null 表示不绑定。
  /// 未提供时优先识别“文件(F)”或“文件（F）”，否则使用英文或数字首字符。
  final String? Function(MenuItem)? accessKey;

  @override
  Style buildItemStyle(BuildContext context, base.MenuBarItemState item) {
    final bar = _MenuSkin(context).bar(compact: compact);
    return item.expanded ? bar.open : bar.normal;
  }

  @override
  Widget buildMenu(
    BuildContext context,
    MenuItem item,
    VoidCallback close,
    KeyEventResult Function(KeyEvent) onUnhandledKey,
  ) => WinMenu(
    items: item.children,
    style: (menuStyle ?? const MenuStyle()).merge(item.submenuStyle),
    onClose: close,
    onUnhandledKey: onUnhandledKey,
    hoverIntent: hoverIntent,
    viewportPadding: viewportPadding,
  );

  @override
  base.MenuBarState createState() => _WinMenuBarState();
}

/// 同一窗口中只有由键盘进入的菜单栏及其浮层显示助记线，其他窗口不订阅键盘状态。
class const _MenuCues({required final bool enabled, required super.child}) extends InheritedWidget {
  static bool visible(BuildContext context) =>
      context.dependOnInheritedWidgetOfExactType<_MenuCues>()?.enabled ?? false;

  @override
  bool updateShouldNotify(_MenuCues oldWidget) => enabled != oldWidget.enabled;
}

class _WinMenuBarState extends base.MenuBarState {
  final _root = FocusNode(debugLabel: 'WinMenuBar', skipTraversal: true);
  FocusNode? _returnTo;
  bool _visible = false;
  bool _cues = false;

  void _showCues(bool value) {
    if (mounted && value != _cues) setState(() => _cues = value);
  }

  @override
  Object? buildItemTitle(base.MenuBarItemState item) =>
      _cues ? WinMenu._cue(item.item, heading: true, custom: _bar.accessKey) : item.item.title;

  // Win32 只在键盘展开时定位到命令，点击或划过标题不能预先画出首行的蓝色选区。
  @override
  bool get focusFirstOnPointerOpen => false;

  WinMenuBar get _bar => widget as WinMenuBar;
  bool get _active => openedKey != null || _root.hasFocus;

  Iterable<MenuItem> get _enabled => widget.items.where((item) => !item.isGroup && !item.isDivider && !item.disabled);

  Object _key(MenuItem item) => widget.itemKey?.call(item) ?? item.title ?? item;

  @override
  void initState() {
    super.initState();
    if (_bars.isEmpty) FocusManager.instance.addEarlyKeyEventHandler(_dispatch);
    _bars.add(this);
  }

  @override
  void dispose() {
    _bars.remove(this);
    if (_bars.isEmpty) {
      FocusManager.instance.removeEarlyKeyEventHandler(_dispatch);
      _alt = null;
    }
    _root.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    _visible = TickerMode.valuesOf(context).enabled && ModalRoute.isCurrentOf(context) != false;
    return Focus(
      focusNode: _root,
      skipTraversal: true,
      includeSemantics: false,
      onFocusChange: (focused) {
        if (!focused) {
          _returnTo = null;
          _showCues(false);
        }
      },
      child: Div(
        style: _MenuSkin(context).bar(compact: _bar.compact).surface,
        event: Event(
          onPointerDown: (e) {
            // 按下后顶层项才会接管焦点；切换同一轮菜单时不能用菜单自身覆盖归还位置。
            if (widget.disabled || e.buttons != kPrimaryButton) return;
            _showCues(false);
            if (!_active) _returnTo = _WinCommandPanel.takeOver(dismiss: false);
          },
        ),
        child: _MenuCues(enabled: _cues, child: super.build(context)),
      ),
    );
  }

  /// FocusManager 会调用所有 early handler 再合并结果。统一选择一个窗口内的一个菜单栏，
  /// 优先使用已经展开或持焦的实例，避免一个 Alt+字母在多条菜单栏上重复触发。
  static final _bars = <_WinMenuBarState>{};
  static LogicalKeyboardKey? _alt;
  static final _letter = RegExp(r'^[a-z0-9]$', caseSensitive: false);

  static KeyEventResult _dispatch(KeyEvent event) {
    final key = event.logicalKey;
    final alt = key == LogicalKeyboardKey.altLeft || key == LogicalKeyboardKey.altRight;
    final keyboard = HardwareKeyboard.instance;
    final modified = keyboard.isControlPressed || keyboard.isMetaPressed || keyboard.isShiftPressed;
    if (event.synthesized) {
      _alt = null;
      return .ignored;
    }
    if (alt && event is KeyDownEvent) {
      // 输入法可能在 Alt 按下后、抬起前提交候选，不能把这次抬起识别为菜单操作。
      final bare = !modified && keyboard.logicalKeysPressed.length == 1;
      _alt = bare && !_WinCommandPanel.isComposing(FocusManager.instance.primaryFocus?.context) ? key : null;
      return .ignored;
    }
    final bareAlt = alt && event is KeyUpEvent && _alt == key;
    if (event is KeyDownEvent || alt && event is KeyUpEvent) _alt = null;
    if (modified || !bareAlt && event is! KeyDownEvent) return .ignored;
    final withAlt = keyboard.isAltPressed;
    final toggle = bareAlt || !withAlt && key == LogicalKeyboardKey.f10;
    final leave = !withAlt && key == LogicalKeyboardKey.escape;
    final label = key.keyLabel;
    if (!toggle && !leave && !_letter.hasMatch(label)) return .ignored;

    final primary = FocusManager.instance.primaryFocus?.context;
    _WinMenuBarState? owner;
    for (final bar in _bars) {
      final active = bar._active;
      // 普通打字不应触发后台菜单；面板已打开时让 Menu 先处理自身按键和逐级 Esc。
      if (!active && (!bar._bar.globalShortcuts || !toggle && !withAlt)) continue;
      if (!bar._visible || bar.widget.disabled || !FocusUtil.canRestoreFocus(bar._root) || bar._enabled.isEmpty) {
        continue;
      }
      if (primary != null && primary.mounted && View.maybeOf(primary) != View.maybeOf(bar.context)) continue;
      if (active) {
        owner = bar;
        break;
      }
      if (owner == null || bar._root.enclosingScope?.hasFocus == true && owner._root.enclosingScope?.hasFocus != true) {
        owner = bar;
      }
    }
    if (owner == null || _WinCommandPanel.isComposing(primary)) return .ignored;
    if (toggle) {
      if (owner._active) {
        owner._exit();
      } else {
        owner._returnTo = _WinCommandPanel.takeOver();
        owner._showCues(true);
        owner.focusItem(owner._key(owner._enabled.first));
      }
      return .handled;
    }
    if (!withAlt && owner.openedKey != null) return .ignored;
    if (leave) {
      owner._exit();
      return .handled;
    }
    return owner._access(label.toUpperCase());
  }

  void _exit() {
    _showCues(false);
    close(restoreFocus: false);
    final previous = _returnTo;
    _returnTo = null;
    // 如果进来前只有路由作用域持焦，重新请求它会找回刚才的标题，Esc 后蓝框和助记键仍然生效。
    if (previous != null && !(previous is FocusScopeNode && previous.hasFocus) && FocusUtil.canRestoreFocus(previous)) {
      FocusUtil.requestFocus(previous, reason: .keyboard);
    } else {
      _root.unfocus();
    }
  }

  static String? _defaultAccessKey(MenuItem item) {
    final title = item.title;
    if (title is! String || title.trim().isEmpty) return null;
    final text = title.trim();
    return WinMenu._accessKey(item) ?? text[0];
  }

  /// 与核心行走同一业务键，保留自定义 itemKey、禁用、按列表顺序取首项的约定。
  KeyEventResult _access(String label) {
    final resolve = _bar.accessKey ?? _defaultAccessKey;
    for (final item in _enabled) {
      if (resolve(item)?.toUpperCase() != label) continue;
      if (!_active) _returnTo = _WinCommandPanel.takeOver();
      if (item.children.isEmpty) {
        _exit();
        item.onPressed?.call();
      } else {
        _showCues(true);
        open(_key(item), reason: .keyboard);
      }
      return .handled;
    }
    return .ignored;
  }
}
