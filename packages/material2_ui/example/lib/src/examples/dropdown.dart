import 'package:flutter/services.dart';

import '../widgets/demo_imports.dart';
import '../widgets/my_card.dart';

/// 独立下拉示例：按钮选择导出格式，编辑器根据焦点/查询事件手动管理搜索面板。
class DropdownExample extends StatefulWidget {
  const DropdownExample({super.key});
  @override
  State<DropdownExample> createState() => _DropdownExampleState();
}

class _DropdownExampleState extends State<DropdownExample> {
  final _popup = GlobalKey<PopupState>();
  final _input = GlobalKey<InputState>();
  final _highlight = GlobalKey();
  final _results = ValueNotifier<({List<String> items, String? active})>((items: _choices, active: null));
  final _focus = FocusNode(debugLabel: 'Dropdown example search');
  String _format = 'PDF';
  bool _choosing = false;
  static const _choices = ['Flutter', 'Dart', 'Android', 'iOS'];

  @override
  void dispose() {
    _results.dispose();
    _focus.dispose();
    super.dispose();
  }

  /// 输入框自己保管自由文本。只过滤已确认的查询；多项匹配时等待用户明确选择。
  void _search(String text) {
    if (_choosing || !_focus.hasPrimaryFocus) return;
    final query = text.trim().toLowerCase();
    final items = _choices.where((v) => v.toLowerCase().contains(query)).toList();
    _results.value = (items: items, active: items.singleOrNull);
    _popup.currentState?.open();
  }

  void _open() {
    if (_popup.currentState?.isOpen != true) _search(_input.currentState!.value);
  }

  /// 仅接管无修饰的上下键。提交、组字、Escape 和 Tab 仍由原输入框与下拉处理。
  KeyEventResult _navigate(FocusNode node, KeyEvent event) {
    if (!node.hasPrimaryFocus || _input.currentState!.isComposing) return .ignored;
    final keyboard = HardwareKeyboard.instance;
    final up = const SingleActivator(LogicalKeyboardKey.arrowUp).accepts(event, keyboard);
    if (!up && !const SingleActivator(LogicalKeyboardKey.arrowDown).accepts(event, keyboard)) return .ignored;
    _open();
    final (:items, :active) = _results.value;
    if (items.isNotEmpty) {
      final index = active == null ? (up ? 0 : -1) : items.indexOf(active);
      _results.value = (items: items, active: items[(index + (up ? -1 : 1)) % items.length]);
      // 短屏只容得下部分候选；焦点留在输入框，滚动实际高亮行而非估计行高。
      WidgetsBinding.instance.addPostFrameCallback((_) {
        final target = _highlight.currentContext;
        if (target != null && _popup.currentState?.isOpen == true) Scrollable.ensureVisible(target, alignment: .5);
      });
    }
    return .handled;
  }

  /// 硬件回车和软键盘搜索均在组字提交后执行，不依赖上一帧展示的列表。
  void _submit(String _) {
    final active = _results.value.active;
    if (active == null) {
      _popup.currentState?.close();
    } else {
      _choose(active);
    }
  }

  void _choose(String value) {
    final editor = _input.currentState;
    if (editor == null || _popup.currentState?.isOpen != true || !_results.value.items.contains(value)) return;
    _choosing = true;
    try {
      // 作为一次完整的补全操作，光标跟到新内容末尾，撤销可回到原查询。
      editor.replaceRange(0, editor.text.length, value);
    } finally {
      _choosing = false;
    }
    _popup.currentState?.close();
  }

  @override
  Widget build(BuildContext context) => MyCard(
    title: '导出与搜索',
    child: Column(
      mainAxisSize: .min,
      crossAxisAlignment: .stretch,
      spacing: 12,
      children: [
        Align(
          alignment: AlignmentDirectional.centerStart,
          child: M2Dropdown(
            builder: (context) => M2Menu(
              onClose: Popup.of(context).close,
              items: [
                for (final format in ['PDF', 'PNG', 'SVG'])
                  M2MenuItem(
                    title: format,
                    selected: _format == format,
                    onPressed: () => setState(() => _format = format),
                  ),
              ],
            ),
            child: M2Button(
              type: .primary,
              child: Row(
                mainAxisSize: .min,
                spacing: 8,
                children: [
                  Flexible(child: Div(child: '导出格式：$_format')),
                  Icon(Icons.arrow_drop_down),
                ],
              ),
            ),
          ),
        ),
        LayoutBuilder(
          builder: (context, constraints) => M2Dropdown(
            popupKey: _popup,
            triggers: {},
            // Dropdown 只保证最小宽度。卡片默认填满可用空间，须显式收束到搜索框两边。
            popupBuilder: (context, child) {
              final theme = Div.of(context);
              return SizedBox(
                width: constraints.maxWidth,
                child: M2Card(
                  variant: .outline,
                  // 翻转后面板可能叠在同色卡片上；沿用菜单的浮起层次，暗色再轻微提亮。
                  style: Style(
                    bgColor: theme.isDark
                        ? Color.alphaBlend(theme.textColor.withValues(alpha: .06), theme.cardColor)
                        : null,
                    borderRadius: .circular(4),
                    boxShadow: M2Shadow.menu,
                  ),
                  child: child,
                ),
              );
            },
            builder: (_) => ValueListenableBuilder(
              valueListenable: _results,
              builder: (context, results, _) => ExcludeFocus(
                child: Scroll.single(
                  primary: false,
                  child: Column(
                    mainAxisSize: .min,
                    children: [
                      if (results.items.isEmpty) const M2ListTile(title: '没有匹配项', disabled: true),
                      for (final value in results.items)
                        M2ListTile(
                          key: value == results.active ? _highlight : null,
                          title: value,
                          selected: value == results.active,
                          onTap: (_) => _choose(value),
                        ),
                    ],
                  ),
                ),
              ),
            ),
            child: M2Input(
              key: _input,
              focusNode: _focus,
              placeholder: '搜索开发技术',
              clearable: true,
              inputConfiguration: const TextInputConfiguration(inputAction: .search),
              onFocus: (_) => _open(),
              onPressed: (_) => _open(),
              onBlur: (_) => _popup.currentState?.close(),
              onKeyEvent: _navigate,
              onSubmitted: _submit,
              onChanged: _search,
            ),
          ),
        ),
      ],
    ),
  );
}
