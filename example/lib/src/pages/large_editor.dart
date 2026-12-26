import 'package:core_widgets/base_widgets.dart' show Button;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';

import 'example_page.dart';
import 'segment_document.dart';

/// 大文本编辑器示例：继承 Editable，只把文档存储换成 [SegmentDocument]。
class LargeEditorPage extends StatefulWidget {
  const LargeEditorPage({super.key});

  @override
  State<LargeEditorPage> createState() => _LargeEditorPageState();
}

class _LargeEditorPageState extends State<LargeEditorPage> {
  static const _lineCount = 10000;

  final _editorKey = GlobalKey<EditableState>();
  final _focus = FocusNode();
  late final String _source = _buildSource();

  static String _buildSource() {
    final buffer = StringBuffer();
    for (var line = 1; line <= _lineCount; line++) {
      buffer.write('第 $line 行 · 大文本编辑器使用分段树存储正文，只排版视口附近的行；编辑时无需复制全文。');
      if (line < _lineCount) buffer.write('\n');
    }
    return buffer.toString();
  }

  @override
  void dispose() {
    _focus.dispose();
    super.dispose();
  }

  void _moveCaret(int offset) {
    _focus.requestFocus();
    _editorKey.currentState?.setSelection(TextSelection.collapsed(offset: offset));
  }

  @override
  Widget build(BuildContext context) {
    return ExamplePage(
      title: '大文本编辑器',
      trailing: const Div(
        style: Style(fontSize: 13, color: Color(0xff65738b)),
        child: '10000 行',
      ),
      child: Padding(
        padding: EdgeInsets.fromLTRB(16, 12, 16, 16 + MediaQuery.viewInsetsOf(context).bottom),
        child: Column(
          crossAxisAlignment: CrossAxisAlignment.stretch,
          spacing: 12,
          children: [
            Row(
              spacing: 8,
              children: [
                const Expanded(
                  child: Div(
                    style: Style(fontSize: 13, color: Color(0xff65738b)),
                    child: '继承 Editable，覆写 createDocument 返回分段文档；滚动、输入、选区和撤销都沿用内核。',
                  ),
                ),
                Button(
                  style: const Style(
                    height: 36,
                    padding: EdgeInsets.symmetric(horizontal: 12),
                    fontSize: 13,
                    color: Color(0xff2756ae),
                    bgColor: Color(0xffedf3ff),
                    borderRadius: BorderRadius.all(Radius.circular(8)),
                    cursor: SystemMouseCursors.click,
                  ),
                  onTap: (_) => _moveCaret(0),
                  child: const Div(child: '回到开头'),
                ),
              ],
            ),
            Expanded(
              child: SegmentEditable(
                key: _editorKey,
                focusNode: _focus,
                initialText: _source,
                style: const Style(
                  fontSize: 15,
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
    );
  }
}

/// 只用继承接入分段存储：其余构造参数、样式与交互仍交给 [Editable]。
class SegmentEditable extends Editable {
  /// 创建使用分段文档的编辑视图。
  const SegmentEditable({super.key, required super.initialText, super.focusNode, super.style});

  @override
  EditableState createState() => _SegmentEditableState();
}

class _SegmentEditableState extends EditableState<SegmentEditable> {
  @override
  EditableDocument createDocument() => SegmentDocument(widget.initialText);

  // 大文本从文首开始看，不把光标放到全文末尾。
  @override
  TextSelection initialSelection(EditableDocument document) => const TextSelection.collapsed(offset: 0);
}
