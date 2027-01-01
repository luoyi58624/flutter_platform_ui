import 'package:core_widgets/base_widgets.dart' show Checkbox, Radio, Button, InputState, Input;
import 'package:core_widgets/cores.dart' show Div, Stack, Text;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show KeyDownEvent;

import '../../components/skin/index.dart';
import '../../components/form/text_editor/index.dart';
import '../../components/form/text_search/index.dart';
import '../dialog/index.dart';
import '../dialog_units/index.dart';

/// Windows 查找与替换。命中后保持窗口打开，连续按 Enter 可逐个定位。
abstract final class WinFindReplaceDialog {
  /// [search] 由文档持有，关窗后保留查询和方向。正文有单行选区时优先填入查找内容。
  /// [replace] 仅用于可写纯文本；只读或带行内格式的文档只显示查找，避免重写全文丢失格式。
  /// [describe] 可以显示行号等状态。[showWrap] 为真时额外提供循环搜索开关。
  static Future<void> show(
    BuildContext context, {
    required InputState editor,
    required WinTextSearch search,
    bool replace = false,
    bool showWrap = false,
    String Function(TextSelection selection)? describe,
  }) {
    if (!editor.mounted || editor.disabled || editor.isComposing) return .value();
    if (!editor.selection.isCollapsed && editor.selection.isValid) {
      final selected = editor.selection.textInside(editor.text);
      if (selected.isNotEmpty && !selected.contains('\n') && !selected.contains('\r')) search.term = selected;
    }
    final enabled = replace && !editor.readOnly && editor is! WinRichEditBoxState;
    final columns = enabled ? 230 : 244;
    return WinDialog.show<void>(
      context,
      widthBuilder: (context) => ControlSkin.of(context).classic ? DialogUnits.of(context).x(columns) + 2 : 420,
      builder: (_) => _FindPanel(editor, search, enabled, showWrap, describe),
    );
  }
}

class const _FindPanel(
  final InputState editor,
  final WinTextSearch search,
  final bool replace,
  final bool wrap,
  final String Function(TextSelection selection)? describe,
) extends StatefulWidget {
  @override
  State<_FindPanel> createState() => _FindState();
}

class _FindState extends State<_FindPanel> {
  final _field = GlobalKey<InputState>();
  final _focus = [FocusNode(), FocusNode()];
  @override
  void dispose() {
    for (final node in _focus) {
      node.dispose();
    }
    super.dispose();
  }

  final _newText = GlobalKey<InputState>();
  WinTextSearch get search => widget.search;
  bool get replacing => widget.replace;
  String _message = '';

  @override
  void initState() {
    super.initState();
    WidgetsBinding.instance.addPostFrameCallback((_) {
      _field.currentState?.selectAll();
    });
  }

  void _select(GlobalKey<InputState> key) {
    final input = key.currentState;
    if (input == null || input.isComposing) return;
    _focus[key == _field ? 0 : 1].requestFocus();
    input.selectAll();
  }

  bool get _ready =>
      search.term.isNotEmpty &&
      _field.currentState?.isComposing != true &&
      _newText.currentState?.isComposing != true &&
      widget.editor.mounted &&
      !widget.editor.disabled &&
      !widget.editor.isComposing;

  String get _miss => '找不到“${search.term}”。';
  void _find({bool? backwards}) {
    if (!_ready) return;
    final hit = search.seek(widget.editor, backwards: backwards);
    final message = hit ? widget.describe?.call(widget.editor.selection) ?? '' : _miss;
    if (message != _message) setState(() => _message = message);
  }

  /// 先验证当前选区是否还是完整命中。替换全部作为一次编辑写回，Ctrl+Z 可整步还原。
  void _replace({bool all = false}) {
    final editor = widget.editor;
    if (!replacing || !_ready || editor.readOnly) return;
    if (!all) {
      if (search.selected(editor.text, editor.selection)) {
        editor.closeHistoryRun();
        editor.insertText(search.replacement);
        editor.closeHistoryRun();
      }
      _find();
      return;
    }
    final before = editor.text;
    final (next, count) = search.replaceAll(before);
    if (next != before) {
      editor.closeHistoryRun();
      editor.replaceRange(0, before.length, next);
      editor.closeHistoryRun();
    }
    setState(() => _message = count == 0 ? _miss : '已替换 $count 处。');
  }

  void _edit(VoidCallback action) => setState(() {
    action();
    _message = '';
  });

  Widget _input(bool second, DialogUnits? d) {
    final key = second ? _newText : _field;
    void submit() {
      if (second) {
        _replace();
      } else {
        _find();
      }
    }

    return Input(
      key: key,
      autofocus: !second,
      focusNode: _focus[second ? 1 : 0],
      value: second ? search.replacement : search.term,
      style: d?.editStyle,
      onChanged: (v) => _edit(() {
        if (second) {
          search.replacement = v;
        } else {
          search.term = v;
        }
      }),
      onKeyEvent: (_, e) {
        if (e is! KeyDownEvent ||
            key.currentState?.isComposing == true ||
            (e.logicalKey != .enter && e.logicalKey != .numpadEnter)) {
          return .ignored;
        }
        submit();
        return .handled;
      },
      onSubmitted: (_) => submit(),
    );
  }

  @override
  Widget build(BuildContext context) {
    final skin = ControlSkin.of(context), d = DialogUnits.of(context);
    final paper = skin.contrast ? skin.paper : Color(skin.dark ? 0xff202020 : 0xfff0f0f0);
    final scaler = MediaQuery.textScalerOf(context).scale(12);
    final width = replacing ? 230 : 244;
    final blocked = search.term.isEmpty;
    final whole = Checkbox.toggle(
      label: '全字匹配(W)',
      value: search.wholeWord,
      onChanged: (v) => _edit(() => search.wholeWord = v),
      style: const .new(alignment: AlignmentDirectional.centerStart),
    );
    final exact = Checkbox.toggle(
      label: '区分大小写(C)',
      value: search.matchCase,
      onChanged: (v) => _edit(() => search.matchCase = v),
      style: const .new(alignment: AlignmentDirectional.centerStart),
    );
    final wrap = Checkbox.toggle(
      label: '循环搜索(L)',
      value: search.wrap,
      onChanged: (v) => _edit(() => search.wrap = v),
      style: const .new(alignment: AlignmentDirectional.centerStart),
    );
    Widget direction(bool up) => Radio.toggle(
      toggleable: false,
      label: up ? '向上(U)' : '向下(D)',
      value: search.reverse == up,
      style: const .new(alignment: AlignmentDirectional.centerStart),
      onChanged: (v) {
        if (v) _edit(() => search.reverse = up);
      },
    );
    return CallbackShortcuts(
      bindings: {
        const SingleActivator(.keyN, alt: true): () => _select(_field),
        const SingleActivator(.keyF, alt: true): _find,
        const SingleActivator(.f3): () => _find(backwards: false),
        const SingleActivator(.f3, shift: true): () => _find(backwards: true),
        const SingleActivator(.keyW, alt: true): () => _edit(() => search.wholeWord = !search.wholeWord),
        const SingleActivator(.keyC, alt: true): () => _edit(() => search.matchCase = !search.matchCase),
        if (widget.wrap) const SingleActivator(.keyL, alt: true): () => _edit(() => search.wrap = !search.wrap),
        if (replacing) ...{
          const SingleActivator(.keyP, alt: true): () => _select(_newText),
          const SingleActivator(.keyR, alt: true): _replace,
          const SingleActivator(.keyA, alt: true): () => _replace(all: true),
        } else ...{
          const SingleActivator(.keyU, alt: true): () => _edit(() => search.reverse = true),
          const SingleActivator(.keyD, alt: true): () => _edit(() => search.reverse = false),
        },
      },
      child: WinDialog(
        title: replacing ? '替换' : '查找',
        padding: .zero,
        child: Div(
          style: .new(bgColor: paper, color: skin.controlInk, fontSize: skin.controlFontSize),
          child: LayoutBuilder(
            builder: (context, box) {
              final compact = skin.classic && scaler <= 12.1 && box.maxWidth + .1 >= d.x(width);
              final metrics = compact ? d : null;
              final current = _input(false, metrics);
              final replacement = KeyedSubtree(key: const ValueKey('note-replacement'), child: _input(true, metrics));
              final style = metrics?.buttonStyle(skin, columns: 50);
              final commands = [
                Button(
                  key: const ValueKey('note-next'),
                  disabled: blocked,
                  child: '查找下一个(F)',
                  onTap: (_) => _find(),
                  style: metrics?.buttonStyle(skin, columns: 50, primary: !blocked),
                ),
                if (replacing) ...[
                  Button(
                    key: const ValueKey('note-one'),
                    disabled: blocked,
                    child: '替换(R)',
                    onTap: (_) => _replace(),
                    style: style,
                  ),
                  Button(
                    key: const ValueKey('note-all'),
                    disabled: blocked,
                    child: '全部替换(A)',
                    onTap: (_) => _replace(all: true),
                    style: style,
                  ),
                ],
                Button(
                  onTap: (_) {
                    if (context.mounted && ModalRoute.isCurrentOf(context) == true) Navigator.pop(context);
                  },
                  child: '取消',
                  style: style,
                ),
              ];
              final status = _message.isEmpty
                  ? null
                  : Div(
                      semantics: const .new(properties: .new(liveRegion: true)),
                      child: Text(_message, style: const .new(maxLines: 2, textOverflow: .ellipsis)),
                    );
              const prompt = Text('查找内容(N):');
              const replaceLabel = Text('替换为(P):');
              if (!compact) {
                return Padding(
                  padding: const .all(12),
                  child: Column(
                    mainAxisSize: .min,
                    crossAxisAlignment: .stretch,
                    spacing: 7,
                    children: [
                      prompt,
                      current,
                      if (replacing) ...[replaceLabel, replacement],
                      Wrap(spacing: 12, runSpacing: 6, children: [whole, exact, if (widget.wrap) wrap]),
                      if (!replacing) Wrap(spacing: 10, children: [direction(true), direction(false)]),
                      ?status,
                      Wrap(spacing: 6, runSpacing: 6, alignment: .end, children: commands),
                    ],
                  ),
                );
              }
              final slot = d.slot;
              final h = replacing ? 94 : 74;
              return SizedBox(
                height: d.y(h + (status == null ? 0 : 20)),
                child: Stack(
                  children: [
                    if (replacing) ...[
                      slot(4, 9, 48, prompt),
                      slot(54, 7, 114, current),
                      slot(4, 26, 48, replaceLabel),
                      slot(54, 24, 114, replacement),
                      slot(4, 46, 104, whole, h: 12),
                      slot(4, 62, 103, exact, h: 12),
                      if (widget.wrap) slot(4, 78, 103, wrap, h: 12),
                    ] else ...[
                      slot(4, 8, 42, prompt),
                      slot(47, 7, 128, current),
                      slot(4, 26, 100, whole, h: 12),
                      slot(4, 42, 100, exact, h: 12),
                      if (widget.wrap) slot(4, 58, 100, wrap, h: 12),
                      slot(106, 26, 81, PaperDialog.frame('方向', paper), h: 28),
                      slot(108, 38, 33, direction(true), h: 12),
                      slot(146, 38, 35, direction(false), h: 12),
                    ],
                    for (final (i, button) in commands.indexed)
                      slot(replacing ? 174 : 190, replacing ? 4 + i * 17 : 5 + i * 18, 50, button),
                    if (status != null) slot(4, h, width - 8, status),
                  ],
                ),
              );
            },
          ),
        ),
      ),
    );
  }
}
