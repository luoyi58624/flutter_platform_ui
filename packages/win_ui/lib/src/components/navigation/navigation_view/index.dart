import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' as base show ButtonGroup;
import 'package:core_widgets/cores.dart' show Div, Scroll, ScrollState, Semantics, Stack, Text;
import 'package:core_widgets/style.dart' show Style;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../basic/command/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

/// 左侧导航中的一条命令。唯一的 [value] 用于保持选中项和键盘焦点。
class const WinNavigationItem<T extends Object>({
  required final T value,
  required final String title,
  final Widget? icon,
  final Widget? badge,
  final bool disabled = false,
});

/// Windows 应用的分栏导航。宽窗口常驻侧栏，窄窗口显示可关闭的覆盖面板。
///
/// [paneHeader] 放置主页、检索框或分组标题；[header] 是正文上方不随页面滚动的标题。
/// [child] 获得剩余的有界空间，自行管理滚动。方向键移动焦点，Enter 激活选项。
class const WinNavigationView<T extends Object>({
  super.key,
  required final T value,
  required final List<WinNavigationItem<T>> items,
  required final ValueChanged<T> onChanged,
  required final Widget child,
  final Widget? paneHeader,
  final Widget? paneFooter,
  final Widget? header,
  final double paneWidth = 320,
  final double collapseAt = 800,
  final Color? paneColor,
  final String openLabel = '打开导航',
  final String closeLabel = '关闭导航',
  final bool autofocus = false,
}) extends StatefulWidget {
  /// 标题栏可使用相同背景色延伸侧栏。
  static Color paneColorOf(BuildContext context) => Color(ControlSkin.of(context).dark ? 0xff2b2b2b : 0xffe6e6e6);

  @override
  State<WinNavigationView<T>> createState() => WinNavigationViewState<T>();
}

/// 可选命令入口，例如窄窗口中搜索快捷键先展开导航，再交给输入框。
class WinNavigationViewState<T extends Object> extends State<WinNavigationView<T>> {
  final _scroll = GlobalKey<ScrollState>();
  final _menu = FocusNode(debugLabel: '导航菜单');
  final _scope = FocusScopeNode(debugLabel: '导航栏', traversalEdgeBehavior: TraversalEdgeBehavior.closedLoop);
  final _anchors = <T, GlobalKey>{};
  bool _open = false;
  bool _wide = false;
  bool _measured = false;
  T? _target;

  /// 当前侧栏是常驻的，还是需要用导航按钮唤出。
  bool get isInline => _wide;
  bool get isPaneOpen => _wide || _open;

  /// 展开临时面板；宽窗口不会重复创建导航栏。
  void openPane() {
    if (isPaneOpen) return;
    setState(() => _open = true);
    _reveal(widget.value);
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _open && !_scope.hasFocus) _scope.requestFocus();
    });
  }

  /// 收起临时面板，并把焦点交还给打开它的按钮。
  void closePane() {
    if (!_open || _wide) return;
    setState(() => _open = false);
    if (_menu.canRequestFocus) _menu.requestFocus();
  }

  void _select(T value) {
    closePane();
    if (value != widget.value) widget.onChanged(value);
  }

  @override
  void didUpdateWidget(WinNavigationView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    final keys = widget.items.map((item) => item.value).toSet();
    assert(keys.length == widget.items.length, '导航项必须有唯一的值');
    _anchors.removeWhere((key, _) => !keys.contains(key));
    if (widget.value != oldWidget.value || widget.items.length != oldWidget.items.length) _reveal(widget.value);
  }

  /// 只移动导航栏自己的视口，不滚动右侧内容、外层应用或整个桌面。
  void _reveal(T value) {
    final queued = _target != null;
    _target = value;
    if (queued) return;
    WidgetsBinding.instance.addPostFrameCallback((_) {
      final key = _target;
      _target = null;
      if (!mounted || !isPaneOpen || _scroll.currentState == null || key == null) return;
      final target = _anchors[key]?.currentContext?.findRenderObject();
      if (target is! RenderBox || !target.hasSize) return;
      target.showOnScreen();
    });
  }

  @override
  void dispose() {
    _scope.dispose();
    _menu.dispose();
    super.dispose();
  }

  Widget _row(BuildContext context, int index, Div row) {
    final item = widget.items[index];
    final key = item.value;
    // 重复点击当前项也要收起窄屏导航。
    void activate() => _select(key);
    // 不另建焦点或命中层，键盘索引和移动方向仍由基础按钮组管理。
    return Div(
      key: _anchors.putIfAbsent(key, GlobalKey.new),
      autofocus: row.autofocus,
      focusNode: row.focusNode,
      event: row.event?.copyWith(
        onTap: (_) => activate(),
        onFocus: (event) {
          row.event?.onFocus?.call(event);
          _reveal(key);
        },
      ),
      disabled: row.disabled,
      selected: row.selected,
      style: row.style,
      semantics: Semantics(
        container: true,
        button: true,
        selected: row.selected,
        enabled: !row.disabled,
        label: item.title,
        onTap: row.disabled ? null : activate,
      ),
      child: row.child,
    );
  }

  Widget _items(ControlSkin skin, double rowHeight) => base.ButtonGroup<T>.single(
    inheritTheme: false,
    value: widget.value,
    axis: .vertical,
    block: true,
    autofocus: widget.autofocus && _wide,
    itemBuilder: _row,
    itemStyle: Style(
      height: rowHeight,
      alignment: AlignmentDirectional.centerStart,
      userSelect: .none,
      cursor: SystemMouseCursors.basic,
      onHover: Style(bgColor: Color(skin.dark ? 0x19ffffff : 0x19000000)),
      onTap: Style(bgColor: Color(skin.dark ? 0x30ffffff : 0x30000000)),
      onDisabled: const Style(opacity: .48),
      onFocusVisible: Style(outline: skin.focus.outline?.copyWith(outlineOffset: -2)),
    ),
    children: [
      for (final item in widget.items)
        .new(
          value: item.value,
          disabled: item.disabled,
          label: ExcludeSemantics(
            child: Row(
              children: [
                SizedBox(
                  width: 4,
                  height: 24,
                  child: item.value == widget.value ? Div(style: .new(bgColor: skin.accent)) : null,
                ),
                if (item.icon != null)
                  Padding(
                    padding: const EdgeInsetsDirectional.only(start: 4),
                    child: SizedBox(width: 32, child: Center(child: item.icon)),
                  ),
                const SizedBox(width: 8),
                Expanded(
                  child: Text(
                    item.title,
                    style: .new(color: skin.ink, fontSize: 14, lineHeight: 1.35, maxLines: 1, textOverflow: .ellipsis),
                  ),
                ),
                if (item.badge case final badge?)
                  Div(
                    style: .new(maxWidth: widget.paneWidth * .25),
                    child: badge,
                  ),
                const SizedBox(width: 16),
              ],
            ),
          ),
        ),
    ],
  );

  Widget _pane(ControlSkin skin, double rowHeight) => Div(
    style: .new(bgColor: widget.paneColor ?? WinNavigationView.paneColorOf(context)),
    child: FocusScope(
      node: _scope,
      onKeyEvent: (_, e) {
        if (!_open || e is! KeyDownEvent || e.logicalKey != LogicalKeyboardKey.escape) return .ignored;
        closePane();
        return .handled;
      },
      child: Scroll(
        key: _scroll,

        children: [
          Padding(
            padding: const .only(bottom: 8),
            child: Column(
              mainAxisSize: .min,
              crossAxisAlignment: .stretch,
              children: [?widget.paneHeader, _items(skin, rowHeight), ?widget.paneFooter],
            ),
          ),
        ],
      ),
    ),
  );

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final rowHeight = math.max(48.0, MediaQuery.textScalerOf(context).scale(14) * 1.35 + 18);
    return LayoutBuilder(
      builder: (context, box) {
        assert(box.hasBoundedWidth && box.hasBoundedHeight);
        final wide = box.maxWidth >= widget.collapseAt && box.maxWidth >= widget.paneWidth + 220;
        if (!_measured || _wide != wide) {
          _wide = wide;
          _scope.traversalEdgeBehavior = wide ? TraversalEdgeBehavior.parentScope : TraversalEdgeBehavior.closedLoop;
          _measured = true;
          _open = false;
          if (_wide) _reveal(widget.value);
        }
        final overlay = !_wide && _open;
        final pane = math.min(widget.paneWidth, _wide ? box.maxWidth : math.max(0.0, box.maxWidth - 40));
        return Stack(
          fit: StackFit.expand,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(start: _wide ? pane : 0),
              child: ExcludeFocus(
                excluding: overlay,
                child: ExcludeSemantics(
                  excluding: overlay,
                  child: Column(
                    crossAxisAlignment: CrossAxisAlignment.stretch,
                    children: [
                      if (widget.header != null || !_wide)
                        Row(
                          children: [
                            if (!_wide)
                              WinCommandButton(
                                width: 48,
                                height: 48,
                                focusNode: _menu,
                                tooltip: widget.openLabel,
                                onPressed: openPane,
                                child: WinIcon(.menu, size: 17, color: skin.ink),
                              ),
                            if (widget.header case final title?) Expanded(child: title),
                          ],
                        ),
                      Expanded(child: widget.child),
                    ],
                  ),
                ),
              ),
            ),
            if (overlay)
              ModalBarrier(
                color: const Color(0x26000000),
                dismissible: true,
                onDismiss: closePane,
                semanticsLabel: widget.closeLabel,
              ),
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: pane,
              child: Offstage(
                offstage: !isPaneOpen,
                child: TickerMode(
                  enabled: isPaneOpen,
                  child: ExcludeFocus(excluding: !isPaneOpen, child: _pane(skin, rowHeight)),
                ),
              ),
            ),
          ],
        );
      },
    );
  }
}
