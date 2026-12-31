import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';

/// 全页编辑器。正文、选区和撤销历史都由 Editable 管理，工具栏只调用公开操作。
class EditorPage extends StatefulWidget {
  const EditorPage({super.key});

  @override
  State<EditorPage> createState() => _EditorPageState();
}

class _EditorPageState extends State<EditorPage> {
  final _key = GlobalKey<EditableState>();
  final _focus = FocusNode();
  EditableState? _editor;
  bool _softWrap = true;

  @override
  void initState() {
    super.initState();
    // 首帧挂载后才能从 GlobalKey 取得 State。之后只让工具栏和计数监听 editingValue。
    WidgetsBinding.instance.addPostFrameCallback((_) {
      if (mounted) setState(() => _editor = _key.currentState);
    });
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  @override
  Widget build(BuildContext context) {
    final editor = _editor;
    return ExamplePage(
      title: '编辑器',
      trailing: editor == null
          ? null
          : ValueListenableBuilder(
              valueListenable: editor.editingValue,
              builder: (_, value, _) {
                final selection = value.selection;
                final count = selection.isCollapsed
                    ? '共 ${value.text.characters.length} 个字符'
                    : '已选 ${selection.textInside(value.text).characters.length} 个字符';
                return Div(
                  style: const Style(fontSize: 13, color: Color(0xff65738b)),
                  child: count,
                );
              },
            ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        // 点击工具栏不打断正文的选区和输入法连接。
        child: KeepFocusScope(
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.stretch,
            spacing: 12,
            children: [
              SizedBox(
                height: 40,
                child: editor == null
                    ? null
                    : Scroll(
                        scrollAxis: .horizontal,
                        children: [
                          ListenableBuilder(listenable: editor.editingValue, builder: (_, _) => _toolbar(editor)),
                        ],
                      ),
              ),
              // 不限制行数，正文占满剩余高度；长文在框内滚动，工具栏始终可见。
              Expanded(
                child: Editable(
                  key: _key,
                  focusNode: _focus,
                  softWrap: _softWrap,
                  initialText: '周末计划\n\n早上沿河骑车，午后去旧书店。\n出门前记得带上相机。',
                  placeholder: '在这里输入或粘贴文字…',
                  placeholderStyle: const Style(color: Color(0xff8290a6)),
                  caretStyle: const CaretStyle(color: Color(0xff2861dd), width: 2),
                  style: const Style(
                    fontSize: 16,
                    lineHeight: 1.7,
                    padding: EdgeInsets.all(16),
                    border: Border.all(borderColor: Color(0xffd4dce9)),
                    borderRadius: BorderRadius.all(Radius.circular(12)),
                    onFocus: Style(border: Border.all(borderColor: Color(0xff2861dd))),
                  ),
                ),
              ),
            ],
          ),
        ),
      ),
    );
  }

  Widget _toolbar(EditableState editor) {
    Widget action(String label, VoidCallback command, {bool disabled = false}) => Button(
      disabled: disabled,
      style: const Style(
        height: 40,
        padding: EdgeInsets.symmetric(horizontal: 14),
        fontSize: 14,
        fontWeight: .w600,
        color: Color(0xff2756ae),
        bgColor: Color(0xffedf3ff),
        borderRadius: BorderRadius.all(Radius.circular(9)),
        cursor: SystemMouseCursors.click,
        onHover: Style(bgColor: Color(0xffdce9ff)),
        onTap: Style(bgColor: Color(0xffcbdcff)),
        onFocusVisible: Style(border: Border.all(borderColor: Color(0xff2861dd))),
        onDisabled: Style(opacity: .4, cursor: SystemMouseCursors.forbidden),
      ),
      onTap: (_) {
        _focus.requestFocus();
        command();
      },
      child: label,
    );

    final empty = editor.text.isEmpty;
    return Row(
      spacing: 8,
      children: [
        action('撤销', editor.undo, disabled: !editor.canUndo),
        action('重做', editor.redo, disabled: !editor.canRedo),
        action('全选', editor.selectAll, disabled: empty),
        action('插入日期', () {
          // insertText 默认替换当前选区。让这次插入可以独立撤销。
          editor
            ..closeHistoryRun()
            ..insertText(DateTime.now().toIso8601String().split('T').first)
            ..closeHistoryRun();
        }),
        action('清空', editor.clear, disabled: empty),
        action(_softWrap ? '关闭换行' : '自动换行', () => setState(() => _softWrap = !_softWrap)),
      ],
    );
  }
}
