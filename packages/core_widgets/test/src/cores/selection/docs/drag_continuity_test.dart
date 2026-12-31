import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../support/el_test_app.dart';
import '../support/selection.dart' show selectionRoots;

const _textStyle = Style(fontFamily: 'Ahem', fontSize: 12, lineHeight: 1.5);

List<String> _paragraphs(int count) => [
  for (var i = 0; i < count; i++) ...[
    'heading ${i.toString().padLeft(2, '0')}',
    'body ${i.toString().padLeft(2, '0')} abcdef ghijkl mnopqr stuvwx yzABCD EFGHIJ KLMNOP QRSTUV WXYZ12 345678',
  ],
];

Widget _host(SelectionController selection, List<String> paragraphs, {GlobalKey<ScrollState>? scroll}) => ElTestApp(
  home: Div(
    style: Style(alignment: Alignment.topLeft),
    child: Div(
      style: Style(width: 420, height: 560),
      child: SelectionArea(
        controller: selection,
        child: Scroll(
          key: scroll,
          children: [
            Div(
              style: Style(padding: const EdgeInsets.all(32)),
              child: Column(
                crossAxisAlignment: CrossAxisAlignment.start,
                children: [
                  for (var i = 0; i < paragraphs.length; i++)
                    Div(
                      style: Style(padding: EdgeInsets.only(bottom: i.isOdd ? 24 : 8)),
                      child: Text(paragraphs[i], style: _textStyle),
                    ),
                ],
              ),
            ),
          ],
        ),
      ),
    ),
  ),
);

List<SelectionParticipant> _participants(WidgetTester tester, List<String> paragraphs) {
  final byText = <String, SelectionParticipant>{};
  for (final participant in selectionParticipantsOf(tester.allRenderObjects)) {
    if (participant.selectionContentKind != SelectionContentKind.text) continue;
    final text = participant.selectionTextForRange(TextRange(start: 0, end: participant.selectionTextLength));
    byText[text] = participant;
  }
  return [for (final text in paragraphs) byText[text]!];
}

Offset _point(SelectionParticipant participant, int offset) {
  final caret = participant.selectionCaretGeometryAt(offset)!;
  return participant.box.localToGlobal(caret.position + Offset(0, caret.lineHeight / 2));
}

void _expectContinuous(
  SelectionController selection,
  List<SelectionParticipant> participants, {
  required String reason,
}) {
  final selected = <int>[
    for (var i = 0; i < participants.length; i++)
      if (participants[i].currentSelectionRange != null) i,
  ];
  expect(selected, isNotEmpty, reason: reason);
  final first = selected.first;
  final last = selected.last;
  final text = StringBuffer();
  for (var i = first; i <= last; i++) {
    final participant = participants[i];
    final range = participant.currentSelectionRange;
    expect(range, isNotNull, reason: '$reason：第 $i 个正文不能在连续选区中留空');
    if (range!.isCollapsed) {
      expect(i, first, reason: '$reason：仅首段可只选段尾换行');
      expect(range.end, participant.selectionTextLength);
      expect(participant.selectionIncludesTrailingBreak, isTrue);
    }
    if (i > first && i < last) {
      expect(range, TextRange(start: 0, end: participant.selectionTextLength), reason: '$reason：中间正文 $i 必须完整选中');
    }
    text.write(participant.selectionTextForRange(range));
    if (i < last) expect(participant.selectionIncludesTrailingBreak, isTrue, reason: reason);
    if (participant.selectionIncludesTrailingBreak) text.writeln();
  }
  expect(selection.text, text.toString(), reason: '$reason：控制器内容必须与实际绘制范围一致');
}

void _expectEndpoints(
  SelectionController selection,
  List<SelectionParticipant> participants,
  (int, int) anchor,
  (int, int) focus, {
  required String reason,
}) {
  _expectContinuous(selection, participants, reason: reason);
  final forward = anchor.$1 < focus.$1 || anchor.$1 == focus.$1 && anchor.$2 <= focus.$2;
  final first = forward ? anchor : focus;
  final last = forward ? focus : anchor;
  for (var i = 0; i < participants.length; i++) {
    final range = participants[i].currentSelectionRange;
    if (i < first.$1 || i > last.$1) {
      expect(range == null || range.isCollapsed, isTrue, reason: '$reason：选区外的第 $i 个正文不能残留高亮 $range');
      continue;
    }
    expect(
      range,
      TextRange(start: i == first.$1 ? first.$2 : 0, end: i == last.$1 ? last.$2 : participants[i].selectionTextLength),
      reason: '$reason：第 $i 个正文范围应由固定锚点与当前鼠标共同决定',
    );
  }
}

void main() {
  testWidgets('普通鼠标跨段反复改变方向时，每一帧都只有一个连续选区', (tester) async {
    final paragraphs = _paragraphs(8);
    final selection = SelectionController();
    addTearDown(selection.dispose);
    await tester.pumpWidget(_host(selection, paragraphs));
    await tester.pumpAndSettle();
    final participants = _participants(tester, paragraphs);
    const anchor = (5, 8);
    final mouse = await tester.startGesture(_point(participants[anchor.$1], anchor.$2), kind: PointerDeviceKind.mouse);
    await tester.pump();
    for (final focus in [(7, 20), (3, 30), (9, 8), (1, 8), (7, 40), (5, 35), (3, 7), (5, 2)]) {
      await mouse.moveTo(_point(participants[focus.$1], focus.$2));
      await tester.pump(const Duration(milliseconds: 16));
      _expectEndpoints(selection, participants, anchor, focus, reason: '鼠标移动到 $focus');
    }
    await mouse.up();
    await mouse.removePointer();
    await tester.pump();
    _expectEndpoints(selection, participants, anchor, (5, 2), reason: '抬手后');
  });

  for (final wheel in [false, true]) {
    testWidgets('全量文档底部拖选时滚动并反向，固定锚点与中间正文不丢失 wheel=$wheel', (tester) async {
      final paragraphs = _paragraphs(80);
      final selection = SelectionController();
      final scroll = GlobalKey<ScrollState>();
      addTearDown(selection.dispose);
      await tester.pumpWidget(_host(selection, paragraphs, scroll: scroll));
      await tester.pumpAndSettle();
      scroll.currentState!.jumpTo(scroll.currentState!.maxScrollExtent);
      await tester.pumpAndSettle();
      final participants = _participants(tester, paragraphs);
      const anchor = (155, 8);
      final mouse = await tester.startGesture(
        _point(participants[anchor.$1], anchor.$2),
        kind: PointerDeviceKind.mouse,
      );
      await tester.pump();
      final bottom = scroll.currentState!.offset;
      for (final step in [
        (0.0, (151, 30)),
        (0.0, (159, 20)),
        (-180.0, (149, 8)),
        (-360.0, (145, 35)),
        (-180.0, (155, 10)),
        (0.0, (159, 12)),
        (-360.0, (147, 7)),
      ]) {
        final target = bottom + step.$1;
        if (wheel) {
          await tester.sendEventToBinding(
            PointerScrollEvent(
              position: const Offset(200, 280),
              scrollDelta: Offset(0, target - scroll.currentState!.offset),
            ),
          );
          await tester.pumpAndSettle();
          expect(scroll.currentState!.offset, closeTo(target, 1), reason: '滚轮必须实际把视口滚到测试位置');
        } else {
          scroll.currentState!.jumpTo(target);
          await tester.pump();
        }
        final focus = _point(participants[step.$2.$1], step.$2.$2);
        expect(const Rect.fromLTWH(20, 20, 380, 520).contains(focus), isTrue, reason: '测试鼠标必须留在实际可见正文：$focus');
        await mouse.moveTo(focus);
        await tester.pump(const Duration(milliseconds: 16));
        _expectEndpoints(selection, participants, anchor, step.$2, reason: '滚动 ${step.$1} 后移动到 ${step.$2}');
      }
      await mouse.up();
      await mouse.removePointer();
      await tester.pump();
    });
  }

  testWidgets('鼠标在段间空白和正文之间反复穿越时不留下断裂的选区', (tester) async {
    final paragraphs = _paragraphs(8);
    final selection = SelectionController();
    addTearDown(selection.dispose);
    await tester.pumpWidget(_host(selection, paragraphs));
    await tester.pumpAndSettle();
    final participants = _participants(tester, paragraphs);
    final mouse = await tester.startGesture(_point(participants[5], 8), kind: PointerDeviceKind.mouse);
    await tester.pump();
    for (final index in [9, 3, 7, 1, 5, 9, 3]) {
      await mouse.moveTo(_point(participants[index], 15));
      await tester.pump(const Duration(milliseconds: 16));
      _expectContinuous(selection, participants, reason: '正文 $index');
      final bottom = participants[index].box.localToGlobal(Offset(0, participants[index].box.size.height));
      await mouse.moveTo(bottom + const Offset(170, 12));
      await tester.pump(const Duration(milliseconds: 16));
      _expectContinuous(selection, participants, reason: '正文 $index 下方段间空白');
    }
    await mouse.up();
    await mouse.removePointer();
    await tester.pump();
  });

  testWidgets('全量文档向上自动滚动时，每一帧都保留原锚点并完整选中经过的正文', (tester) async {
    final paragraphs = _paragraphs(80);
    final selection = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(selection.dispose);
    await tester.pumpWidget(_host(selection, paragraphs, scroll: scroll));
    await tester.pumpAndSettle();
    scroll.currentState!.jumpTo(scroll.currentState!.maxScrollExtent);
    await tester.pumpAndSettle();
    final participants = _participants(tester, paragraphs);
    const anchor = (155, 8);
    final mouse = await tester.startGesture(_point(participants[anchor.$1], anchor.$2), kind: PointerDeviceKind.mouse);
    await tester.pump();
    await mouse.moveTo(_point(participants[159], 20));
    await tester.pump(const Duration(milliseconds: 16));
    _expectEndpoints(selection, participants, anchor, (159, 20), reason: '先向下拖选');
    await mouse.moveTo(const Offset(140, 5));
    final before = scroll.currentState!.offset;
    for (var frame = 0; frame < 120; frame++) {
      await tester.pump(const Duration(milliseconds: 16));
      _expectContinuous(selection, participants, reason: '自动滚动第 $frame 帧');
      expect(participants[anchor.$1].currentSelectionRange, const TextRange(start: 0, end: 8), reason: '自动滚动时固定逻辑锚点');
      for (var i = anchor.$1 + 1; i < participants.length; i++) {
        final range = participants[i].currentSelectionRange;
        expect(range == null || range.isCollapsed, isTrue, reason: '向上反选后不能残留锚点下方的正文 $i');
      }
    }
    expect(scroll.currentState!.offset, lessThan(before), reason: '该路径必须实际触发向上自动滚动');
    await mouse.up();
    await mouse.removePointer();
    await tester.pump();
  });

  for (final touch in [false, true]) {
    testWidgets('拖选中 Text 随选区变化重建，等值内容不打断拖选：${touch ? '长按' : '鼠标'}', (tester) async {
      final selection = SelectionController();
      addTearDown(selection.dispose);
      final content = ValueNotifier('alpha beta gamma');
      addTearDown(content.dispose);
      var builds = 0;
      await tester.pumpWidget(
        ElTestApp(
          home: Div(
            style: Style(alignment: Alignment.topLeft),
            child: Div(
              style: Style(width: 420),
              child: SelectionArea(
                controller: selection,
                // 选区一变就重建，等值的 Text 声明不应打断拖选。
                child: ListenableBuilder(
                  listenable: Listenable.merge([selection, content]),
                  builder: (context, _) {
                    builds++;
                    return Text(content.value, style: _textStyle);
                  },
                ),
              ),
            ),
          ),
        ),
      );
      final participant = selectionParticipantsOf(tester.allRenderObjects).single;
      final root = selectionRoots(tester).single;
      final initialBuilds = builds;
      final TestGesture gesture;
      if (touch) {
        gesture = await tester.startGesture(_point(participant, 2), kind: PointerDeviceKind.touch);
        await tester.pump(const Duration(milliseconds: 550));
      } else {
        gesture = await tester.startGesture(_point(participant, 0), kind: PointerDeviceKind.mouse);
        await gesture.moveTo(_point(participant, 5));
      }
      addTearDown(gesture.removePointer);
      await tester.pump();
      expect(selection.text, 'alpha');
      expect(builds, greaterThan(initialBuilds), reason: '选区变化必须实际触发重建');
      expect(root.session.isPointerDragging, isTrue, reason: '等值重建不能结束拖选');

      final rebuilt = builds;
      // 鼠标按字符取到末尾，长按落在 gamma 内按词扩展到词尾。
      await gesture.moveTo(_point(participant, touch ? 13 : 16));
      await tester.pump();
      expect(selection.text, 'alpha beta gamma', reason: '重建后继续跟随指针扩展');
      expect(builds, greaterThan(rebuilt));
      expect(root.session.isPointerDragging, isTrue);

      content.value = 'alpha beta gamma delta';
      await tester.pump();
      expect(root.session.isPointerDragging, isFalse, reason: '内容真实变化仍按原规则结束拖选');
      await gesture.up();
      await tester.pump();
    });
  }
}
