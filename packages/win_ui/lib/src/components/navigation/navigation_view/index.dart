import 'dart:math' as math;

import 'package:core_widgets/base_widgets.dart' show Button, ButtonGroup, SelectOption;
import 'package:core_widgets/cores.dart' show Div, Scroll, Stack, TapEventDetails, Text;
import 'package:flutter/services.dart';
import 'package:core_widgets/flutter_widgets.dart';

import '../../basic/command/index.dart';
import '../../skin/index.dart';
import '../../basic/symbol/index.dart';

/// Windows 应用的分栏导航。宽窗口常驻侧栏，窄窗口显示可关闭的覆盖面板。
///
/// [paneHeader] 放置主页、检索框或分组标题；[header] 是正文上方不随页面滚动的标题。
/// [child] 获得剩余的有界空间，自行管理滚动。方向键移动焦点，Enter 激活选项。
class const WinNavigationView<T extends Object>({
  super.key,
  required final T value,

  /// value 是导航身份，leading / trailing 用于图标和徽标。
  required final List<SelectOption<T>> items,
  required final ValueChanged<T> onChanged,
  required final Widget child,
  final Widget? paneHeader,
  final Widget? header,
  final double paneWidth = 320,
  final double collapseAt = 800,
  final String openLabel = '打开导航',
  final String closeLabel = '关闭导航',
  final bool autofocus = false,
}) extends StatefulWidget {
  /// 标题栏可使用相同背景色延伸侧栏。
  static Color paneColorOf(BuildContext context) => .new(ControlSkin.of(context).dark ? 0xff2b2b2b : 0xffe6e6e6);

  @override
  State<WinNavigationView<T>> createState() => WinNavigationViewState<T>();
}

/// 可选命令入口，例如窄窗口中搜索快捷键先展开导航，再交给输入框。
class WinNavigationViewState<T extends Object> extends State<WinNavigationView<T>> {
  final _menu = FocusNode(debugLabel: '导航菜单');
  final _scope = FocusScopeNode(debugLabel: '导航栏', traversalEdgeBehavior: .closedLoop);
  // ButtonGroup 自己管理每项的焦点；侧栏只记住选中项和本次要显露的焦点。
  FocusNode? _selected;
  bool _open = false;
  bool _wide = false;
  bool _measured = false;

  /// 当前侧栏是常驻的，还是需要用导航按钮唤出。
  bool get isInline => _wide;
  bool get isPaneOpen => _wide || _open;

  /// 展开临时面板；宽窗口不会重复创建导航栏。
  void openPane() {
    if (!mounted || isPaneOpen) return;
    setState(() => _open = true);
    _reveal();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted && _open && !_scope.hasFocus) _scope.requestFocus();
    });
  }

  /// 收起临时面板，并把焦点交还给打开它的按钮。
  void closePane() {
    if (!mounted || !_open || _wide) return;
    setState(() => _open = false);
    if (_menu.canRequestFocus) _menu.requestFocus();
  }

  @override
  void didUpdateWidget(WinNavigationView<T> oldWidget) {
    super.didUpdateWidget(oldWidget);
    if (widget.value != oldWidget.value || widget.items.length != oldWidget.items.length) _reveal();
  }

  /// 获焦时显露对应行，外部跳转到另一页时只滚动、不从正文取走焦点。
  void _reveal([FocusNode? node]) {
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (!mounted || !isPaneOpen) return;
      final target = (node ?? _selected)?.context;
      if (target != null && target.mounted) target.findRenderObject()?.showOnScreen();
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
    if (row.selected) _selected = row.focusNode;
    // 重复点击当前项也要收起窄屏导航。
    void activate(TapEventDetails event) {
      if (!mounted || !isPaneOpen || event.defaultPrevented) return;
      if (!widget.items.any((i) => i.value == item.value && !i.disabled)) return;
      closePane();
      if (item.value != widget.value) widget.onChanged(item.value);
    }

    // 不另建焦点或命中层，键盘索引和移动方向仍由基础按钮组管理。
    return Div(
      autofocus: row.autofocus,
      focusNode: row.focusNode,
      event: row.event!.copyWith(
        onTap: activate,
        onFocus: (event) {
          row.event!.onFocus?.call(event);
          _reveal(row.focusNode);
        },
      ),
      disabled: row.disabled,
      selected: row.selected,
      style: row.style,
      semantics: Button.wrapSemantics(
        disabled: row.disabled,
        selected: row.selected,
        label: item.text,
        onTap: activate,
      ),
      child: row.child,
    );
  }

  Widget _items(ControlSkin skin, double height) {
    _selected = null;
    return ButtonGroup<T>.single(
      value: widget.value,
      axis: .vertical,
      block: true,
      autofocus: widget.autofocus && _wide,
      itemBuilder: _row,
      itemStyle: .new(
        height: height,
        alignment: AlignmentDirectional.centerStart,
        userSelect: .none,
        cursor: SystemMouseCursors.basic,
        color: skin.ink,
        fontSize: 14,
        lineHeight: 1.35,
        padding: const EdgeInsetsDirectional.only(end: 16),
        onHover: .new(bgColor: .new(skin.dark ? 0x19ffffff : 0x19000000)),
        onTap: .new(bgColor: .new(skin.dark ? 0x30ffffff : 0x30000000)),
        onDisabled: const .new(opacity: .48),
        onFocusVisible: .new(outline: skin.focus.outline?.copyWith(outlineOffset: -2)),
      ),
      children: [
        for (final item in widget.items)
          .new(
            value: item.value,
            disabled: item.disabled,
            label: ExcludeSemantics(
              child: Row(
                children: [
                  Div(style: .new(width: 4, height: 24, bgColor: item.value == widget.value ? skin.accent : null)),
                  if (item.leading != null)
                    Div(
                      style: const .new(width: 36, padding: EdgeInsetsDirectional.only(start: 4), alignment: .center),
                      child: item.leading,
                    ),
                  const SizedBox(width: 8),
                  Expanded(
                    child: Text(item.label ?? item.value, style: const .new(maxLines: 1, textOverflow: .ellipsis)),
                  ),
                  if (item.trailing != null)
                    Div(
                      style: .new(maxWidth: widget.paneWidth * .25),
                      child: item.trailing,
                    ),
                ],
              ),
            ),
          ),
      ],
    );
  }

  Widget _pane(ControlSkin skin, double rowHeight) => Div(
    style: .new(bgColor: WinNavigationView.paneColorOf(context)),
    child: FocusScope(
      node: _scope,
      onKeyEvent: (_, e) {
        if (!_open || e is! KeyDownEvent || e.logicalKey != .escape) return .ignored;
        closePane();
        return .handled;
      },
      child: Scroll(padding: const .only(bottom: 8), children: [?widget.paneHeader, _items(skin, rowHeight)]),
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
          _scope.traversalEdgeBehavior = wide ? .parentScope : .closedLoop;
          _measured = true;
          _open = false;
          if (_wide) _reveal();
        }
        final overlay = !_wide && _open;
        final pane = math.min(widget.paneWidth, _wide ? box.maxWidth : math.max(0.0, box.maxWidth - 40));
        return Stack(
          fit: .expand,
          children: [
            Padding(
              padding: EdgeInsetsDirectional.only(start: _wide ? pane : 0),
              child: ExcludeFocus(
                excluding: overlay,
                child: ExcludeSemantics(
                  excluding: overlay,
                  child: Column(
                    crossAxisAlignment: .stretch,
                    children: [
                      if (widget.header != null || !_wide)
                        Row(
                          children: [
                            if (!_wide)
                              WinCommandButton(
                                style: const .new(width: 48, height: 48),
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
                color: const .new(0x26000000),
                dismissible: true,
                onDismiss: closePane,
                semanticsLabel: widget.closeLabel,
              ),
            PositionedDirectional(
              start: 0,
              top: 0,
              bottom: 0,
              width: pane,
              child: Visibility(visible: isPaneOpen, maintainState: true, child: _pane(skin, rowHeight)),
            ),
          ],
        );
      },
    );
  }
}
