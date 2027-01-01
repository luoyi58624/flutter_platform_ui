part of 'index.dart';

/// Windows 菜单栏专属选项，放在 [Tokens.menuBarItem] 下。单个窗口通常只启用一条全局菜单栏。
class const WinMenuBarThemeData({
  /// 是否使用紧凑行距，大字号仍允许项目增高。
  final bool compact = true,

  /// 允许 Alt、F10 和 Alt+字母进入菜单栏，编辑器组字时不抢键。
  final bool globalShortcuts = true,

  /// 自定义顶层助记字符。未提供时优先识别「文件(F)」，否则取英文或数字首字符。
  final String? Function(MenuItem)? accessKey,
}) extends Style {
  @override
  Style merge(Style? other) => other is WinMenuBarThemeData ? other : super.merge(other);

  @override
  bool operator ==(Object other) =>
      other is WinMenuBarThemeData &&
      other.compact == compact &&
      other.globalShortcuts == globalShortcuts &&
      other.accessKey == accessKey;

  @override
  int get hashCode => Object.hash(compact, globalShortcuts, accessKey);
}

/// 同一窗口中只有由键盘进入的菜单栏及其浮层显示助记线，其他窗口不订阅键盘状态。
class const _MenuCues({required final bool enabled, final bool shell = false, required super.child})
    extends InheritedWidget {
  @override
  bool updateShouldNotify(_MenuCues oldWidget) => enabled != oldWidget.enabled || shell != oldWidget.shell;
}

/// 顶层跟踪窗口焦点和全局助记键，面板与返回导航由公共菜单栏负责。
class WinMenuBarState extends base.MenuBarState {
  final _root = FocusNode(debugLabel: 'MenuBar', skipTraversal: true);
  FocusNode? _returnTo;
  bool _visible = false;
  bool _cues = false;

  void _showCues(bool value) {
    if (mounted && value != _cues) setState(() => _cues = value);
  }

  @override
  Object? buildItemTitle(MenuItem item) =>
      _cues ? WinMenuState._cue(item, heading: true, custom: _bar.accessKey) : item.title;

  // Win32 只在键盘展开时定位到命令，点击或划过标题不能预先画出首行的蓝色选区。
  @override
  bool get focusFirstOnPointerOpen => false;

  WinMenuBarThemeData get _bar => switch (themeData) {
    final WinMenuBarThemeData data => data,
    _ => const .new(),
  };

  bool get _active => openedKey != null || _root.hasFocus;

  @override
  EdgeInsets get viewportPadding => widget.viewportPadding ?? const .symmetric(vertical: 4);

  @override
  Style buildItemStyle(MenuItem item, bool expanded) {
    final bar = _MenuSkin(context).bar(compact: _bar.compact);
    return expanded ? bar.open : bar.normal;
  }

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
    final bar = super.build(context);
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
        child: _MenuCues(enabled: _cues, child: bar),
      ),
    );
  }

  /// FocusManager 会调用所有 early handler 再合并结果。统一选择一个窗口内的一个菜单栏，
  /// 优先使用已经展开或持焦的实例，避免一个 Alt+字母在多条菜单栏上重复触发。
  static final _bars = <WinMenuBarState>{};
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
    WinMenuBarState? owner;
    for (final bar in _bars) {
      final active = bar._active;
      // 普通打字不应触发后台菜单；面板已打开时让 Menu 先处理自身按键和逐级 Esc。
      if (!active && (!bar._bar.globalShortcuts || !toggle && !withAlt)) continue;
      if (!bar._visible || bar.widget.disabled || !FocusUtil.canRestoreFocus(bar._root) || bar.enabledItems.isEmpty) {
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
        owner.focusItem(owner.enabledItems.first.$1);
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
    return WinMenuState._accessKey(item) ?? text[0];
  }

  /// 与核心行走同一业务键，保留自定义 itemKey、禁用、按列表顺序取首项的约定。
  KeyEventResult _access(String label) {
    final resolve = _bar.accessKey ?? _defaultAccessKey;
    for (final (key, item) in enabledItems) {
      if (resolve(item)?.toUpperCase() != label) continue;
      if (!_active) _returnTo = _WinCommandPanel.takeOver();
      if (item.children.isEmpty) {
        _exit();
        item.onPressed?.call();
      } else {
        _showCues(true);
        open(key, reason: .keyboard);
      }
      return .handled;
    }
    return .ignored;
  }
}
