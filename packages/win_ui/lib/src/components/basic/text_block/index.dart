import 'package:core_widgets/cores.dart' show Div, DocsSelection, SelectionController;
import 'package:core_widgets/style.dart' show Style;
import 'package:core_widgets/flutter_widgets.dart';

import '../../skin/index.dart';

/// 只读文字块。默认仅排版，启用 [selectable] 或传入选区控制器后支持拖选、全选和复制。
///
/// 与只读输入框不同，它随文字换行增高，不创建编辑会话、撤销历史或独立滚动区域。
class const WinTextBlock(
  final String text, {
  super.key,
  final bool selectable = false,
  final Style? style,

  /// 由调用方持有并释放。可在外部菜单里读取选区或调用 selectAll、copy、clear。
  final SelectionController? controller,

  /// 外层提供自定义右键菜单时可关闭内置菜单，触摸和键盘选区不受影响。
  final bool contextMenuEnabled = true,
}) extends StatelessWidget {
  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context);
    final enabled = selectable || controller != null;
    final body = Div(
      style: Style(
        color: skin.ink,
        fontSize: skin.fluent ? 14 : 13,
        lineHeight: 1.35,
        cursor: enabled ? SystemMouseCursors.text : null,
        userSelect: enabled ? .text : .none,
      ).merge(style),
      child: text,
    );
    if (!enabled) return body;
    return DocsSelection(controller: controller, contextMenuEnabled: contextMenuEnabled, child: body);
  }
}
