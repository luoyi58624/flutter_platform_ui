import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/text/painter.dart' show ParagraphLayout;
import 'package:flutter_test/flutter_test.dart';

import '../../../testing.dart' show EditableLine, RenderEditableLine;
import '../selection/support/el_test_app.dart';

/// 统计正文读取，不用帧耗时推断缓存命中。
class _Document(String value) extends EditableDocument {
  final _data = FlatDocument(value);
  int reads = 0;

  @override
  int get length => _data.length;
  @override
  int get breakCount => _data.breakCount;
  @override
  String get text => _data.text;
  @override
  int breaksBefore(int offset) => _data.breaksBefore(offset);
  @override
  int offsetOfBreak(int index) => _data.offsetOfBreak(index);
  @override
  int replace(int start, int end, String text, {required int firstLine, required int lastLine}) =>
      _data.replace(start, end, text, firstLine: firstLine, lastLine: lastLine);
  @override
  void writeTo(StringSink sink) => _data.writeTo(sink);

  @override
  String slice(int start, int end) {
    reads++;
    return _data.slice(start, end);
  }
}

void main() {
  Widget page(Editable editor) => ElTestApp(
    home: Center(child: SizedBox(width: 320, height: 160, child: editor)),
  );

  testWidgets('只读取修改区，后续行重新求值绝对偏移，重复行迁移和改色不重排', (t) async {
    final key = GlobalKey<EditableState>();
    final starts = <int, int>{};
    Widget view(Color color) => page(
      Editable(
        key: key,
        style: .new(color: color),
        scrollbars: false,
        spanBuilder: ({required line, required text, required start, required style, required composing}) {
          starts[line] = start;
          return TextSpan(text: text, style: style);
        },
      ),
    );
    await t.pumpWidget(view(const .new(0xff000000)));
    final state = key.currentState!;
    final doc = _Document(List.filled(1000, 'same').join('\n'));
    state.debugBuffer.reset(doc);
    await t.pumpAndSettle();
    final rows = t.renderObjectList<RenderEditableLine>(find.byType(EditableLine)).first.scope.lines;
    final second = rows[1]!.lineLayout;
    final count = second.painter.debugLayoutCount;
    doc.reads = 0;
    state.insertText('a');
    state.insertText('b');
    await t.pump();
    expect(doc.reads, 2);
    expect((second.start, starts[1]), (7, 7));
    state.insertText('\n');
    await t.pump();
    expect(rows[2]!.lineLayout, same(second));
    expect((second.start, starts[2]), (8, 8));
    expect(doc.reads, 4);
    state.undo();
    await t.pump();
    expect(rows[1]!.lineLayout, same(second));
    expect((second.start, starts[1]), (5, 5));
    await t.pumpWidget(view(const .new(0xff123456)));
    expect(second.painter.debugLayoutCount, count);
    expect(second.painter.text!.style!.color, const Color(0xff123456));
  });

  testWidgets('离窗行修改撤销旧宽度，仍保留其余离窗行的测量', (t) async {
    final key = GlobalKey<EditableState>();
    final text = ['X' * 120, 'X' * 80, ...List.filled(198, 'short')].join('\n');
    await t.pumpWidget(page(Editable(key: key, initialText: text, cacheExtent: 0, softWrap: false)));
    final state = key.currentState!, scroll = state.scrollState!;
    double width() => scroll.dimensionsOf(.horizontal)!.max;
    final old = width();
    scroll.jumpTo(1800);
    await t.pumpAndSettle();
    state.replaceRange(0, 120, 'x');
    await t.pumpAndSettle();
    expect(width(), inExclusiveRange(0, old));
    state.replaceRange(2, 82, 'x');
    await t.pumpAndSettle();
    expect(width(), 0);
    expect(scroll.offset2D.dy, greaterThan(1000));
  });

  for (final cache in [0.0, 500.0]) {
    testWidgets('行内标签和返回 null 的原文规则在离窗与挂载时一致，缓存 $cache', (t) async {
      final key = GlobalKey<EditableState>();
      await t.pumpWidget(
        page(
          Editable(
            key: key,
            initialText: List.filled(100, '@Alex @null').join('\n'),
            cacheExtent: cache,
            style: const .new(fontSize: 20, lineHeight: 1),
            inlineRules: {
              RegExp(r'@\w+'): (_, match) => match[0] == '@null' ? null : const SizedBox.square(dimension: 12),
            },
          ),
        ),
      );
      final state = key.currentState!;
      final start = state.debugBuffer.lineRange(20).start;
      state.setSelection(.collapsed(offset: start + 2));
      state.insertText('x');
      state.setSelection(.collapsed(offset: start + 9));
      state.insertText('y');
      await t.pumpAndSettle();
      expect(state.debugBuffer.lineText(20), 'x@Alex @nyull');
    });
  }
}
