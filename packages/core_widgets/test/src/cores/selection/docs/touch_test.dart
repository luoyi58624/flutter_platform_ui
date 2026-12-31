import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/rendering.dart' show TextSelectionHandleType;
import 'package:flutter_test/flutter_test.dart';

import '../../../../testing.dart';
import '../support/el_test_app.dart';
import '../support/selection.dart';

/// 触摸选区合同（测试默认平台 Android）：长按选词、按词扩展、句柄拖动与交换、
/// 句柄自动滚动与可见性、拖动中隐藏句柄、放大镜跟随手指。
///
/// 附属层通过选区配置注入观测：句柄外包 [probeHandleKey]，
/// 工具条渲染为 [probeToolbarKey]，放大镜直接读取镜框的屏幕坐标。
/// 字体为测试默认等宽字体，字号 20、行高 1：每个字 20×20。

const _style = Style(fontSize: 20, lineHeight: 1);

Widget _app(SelectionProbeControls probe, Widget child) => ElTestApp(
  selectionStyle: probe,
  home: Directionality(
    textDirection: TextDirection.ltr,
    child: Div(
      style: Style(alignment: Alignment.topLeft),
      child: child,
    ),
  ),
);

Widget _text(Key key, String text) => Div(key: key, style: _style, child: text);

Finder _k(Key key) => find.byKey(key);

Finder _handle(TextSelectionHandleType type) => find.byKey(probeHandleKey(type));

const _p = Key('p');

/// 触摸按住超过长按时长（Android 默认 400ms），返回仍按住的手势。
Future<TestGesture> _longPress(WidgetTester tester, Offset position) async {
  final gesture = await tester.startGesture(position);
  await tester.pump(const Duration(milliseconds: 500));
  return gesture;
}

/// 让附属层的进退场与延迟显示走完。
Future<void> _settle(WidgetTester tester) async {
  for (var i = 0; i < 3; i++) {
    await tester.pump(const Duration(milliseconds: 300));
  }
}

Future<void> _moveInSteps(WidgetTester tester, TestGesture gesture, Offset from, Offset to, {int steps = 8}) async {
  for (var i = 1; i <= steps; i++) {
    await gesture.moveTo(Offset.lerp(from, to, i / steps)!);
    await tester.pump(const Duration(milliseconds: 16));
  }
}

Widget _single(SelectionProbeControls probe, SelectionController controller, String text) =>
    _app(probe, SelectionArea(controller: controller, child: _text(_p, text)));

Offset _atOffset(WidgetTester tester, int offset) {
  final participant = selectionRoots(tester).single.registry.ordered.single;
  final caret = participant.selectionCaretGeometryAt(offset)!;
  return participant.localToGlobal(caret.position + Offset(1, caret.lineHeight / 2));
}

void main() {
  for (final tapCount in [2, 3]) {
    testWidgets('触摸连续 $tapCount 次点击不选中内容，随后长按仍能选词', (tester) async {
      final probe = SelectionProbeControls();
      final controller = SelectionController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_single(probe, controller, 'hello world again'));
      final point = glyphCenter(tester, _k(_p), 7);

      // 在连击窗口内点击，分别覆盖双击选词和三击选段的旧入口。
      for (var tap = 0; tap < tapCount; tap++) {
        await tester.tapAt(point);
        await tester.pump(const Duration(milliseconds: 40));
      }
      await _settle(tester);
      expect(controller.hasSelection, isFalse);
      expect(find.byKey(probeToolbarKey), findsNothing);
      expect(_handle(TextSelectionHandleType.left), findsNothing);
      expect(_handle(TextSelectionHandleType.right), findsNothing);

      final hold = await _longPress(tester, point);
      expect(controller.text, 'world');
      await hold.up();
      await _settle(tester);
      expect(find.byKey(probeToolbarKey), findsOneWidget);
    }, variant: const TargetPlatformVariant({TargetPlatform.android, TargetPlatform.iOS}));
  }

  testWidgets('长按选词，抬手后出现两个句柄与工具条', (tester) async {
    final probe = SelectionProbeControls();
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_single(probe, controller, 'hello world again'));

    // 未到长按时长就被取消（例如被滚动抢走）：不产生选区，也不会稍后补出选区。
    final cancelled = await tester.startGesture(glyphCenter(tester, _k(_p), 7));
    await tester.pump(const Duration(milliseconds: 100));
    await cancelled.cancel();
    await tester.pump(const Duration(milliseconds: 600));
    expect(controller.hasSelection, isFalse);

    final hold = await _longPress(tester, glyphCenter(tester, _k(_p), 7));
    expect(controller.text, 'world');
    await hold.up();
    await _settle(tester);
    expect(controller.text, 'world');
    expect(isPainted(tester, _handle(TextSelectionHandleType.left)), isTrue);
    expect(isPainted(tester, _handle(TextSelectionHandleType.right)), isTrue);
    expect(find.byKey(probeToolbarKey), findsOneWidget);
    expect(
      probe.toolbarItems!.map((item) => item.title),
      contains(const DefaultWidgetsLocalizations().copyButtonLabel),
    );
  });

  testWidgets('长按汉字右半边，选中手指下的字而不是下一个插入点的字', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_single(SelectionProbeControls(), controller, '白塔码头'));
    final hold = await _longPress(tester, caretPoint(tester, _k(_p), 3, after: true));
    expect(controller.text, '码');
    await hold.up();
    await _settle(tester);
  });

  testWidgets('触摸长按保留完整的扩展汉字', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_single(SelectionProbeControls(), controller, '甲乙𠮷丙'));

    final hold = await _longPress(tester, _atOffset(tester, 2));
    expect(controller.text, '𠮷');
    await hold.up();
    await _settle(tester);
  });

  testWidgets('长按向前拖选时按完整的扩展汉字推进', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_single(SelectionProbeControls(), controller, '甲乙𠮷丙'));

    final origin = _atOffset(tester, 0);
    final hold = await _longPress(tester, origin);
    expect(controller.text, '甲');
    await _moveInSteps(tester, hold, origin, _atOffset(tester, 2));
    expect(controller.text, '甲乙𠮷');
    await hold.up();
    await _settle(tester);
  });

  for (final (side, text, grapheme) in [
    (SelectionHandleSide.end, '👩🏽‍💻 tail', '👩🏽‍💻'),
    (SelectionHandleSide.start, 'lead\u200b e\u0301', 'e\u0301'),
  ]) {
    testWidgets('句柄缩到固定端时保留完整字素 $grapheme', (tester) async {
      final controller = SelectionController();
      addTearDown(controller.dispose);
      await tester.pumpWidget(_single(SelectionProbeControls(), controller, text));
      controller.selectAll();
      await tester.pump();

      final backend = selectionRoots(tester).single.session.backend;
      final fixedOffset = side == SelectionHandleSide.end ? 0 : text.length;
      final anchor = backend.prepareHandle(side)!;
      expect(backend.moveHandle(anchor, side, _atOffset(tester, fixedOffset)).changed, isTrue);
      expect(controller.text, grapheme);
    });
  }

  testWidgets('长按后拖动按词扩展：越过起点反向、最少保留 1 字符、跨换行黏滞', (tester) async {
    final probe = SelectionProbeControls();
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_single(probe, controller, 'one two three four'));

    final origin = glyphCenter(tester, _k(_p), 5);
    final hold = await _longPress(tester, origin);
    expect(controller.text, 'two');
    await _moveInSteps(tester, hold, origin, glyphCenter(tester, _k(_p), 15));
    expect(controller.text, 'two three four');
    await _moveInSteps(tester, hold, glyphCenter(tester, _k(_p), 15), glyphCenter(tester, _k(_p), 1), steps: 12);
    expect(controller.text, 'one two', reason: '越过起点后反向扩展，仍包含最初的词');
    await _moveInSteps(tester, hold, glyphCenter(tester, _k(_p), 1), origin);
    final back = controller.text;
    expect(back, isNotNull);
    expect(back, isNotEmpty, reason: '回到起点也至少保留 1 个字符');
    expect('two'.contains(back!), isTrue, reason: '回到起点时只剩最初的词或其中的一部分，实际为 "$back"');
    await hold.up();
    await _settle(tester);
    // 撤下上一段的选区与句柄，避免句柄热区盖住下一次长按的位置。
    controller.clear();
    await _settle(tester);

    // 跨换行黏滞：手指刚越过行界时选区仍停在原行，明显进入下一行后才换行。
    await tester.pumpWidget(_single(probe, controller, 'alpha beta\ngamma delta'));
    await _settle(tester);
    final word = glyphCenter(tester, _k(_p), 7);
    final press = await _longPress(tester, word);
    expect(controller.text, 'beta');
    final rect = tester.getRect(_k(_p));
    final justBelow = Offset(word.dx + 20, rect.top + 20 + 2);
    await _moveInSteps(tester, press, word, justBelow, steps: 4);
    expect(controller.text, 'beta', reason: '只越过行界 2px，仍按原行处理');
    final farBelow = Offset(word.dx + 20, rect.bottom + 30);
    await _moveInSteps(tester, press, justBelow, farBelow, steps: 4);
    expect(controller.text, 'beta\ngamma delta');
    await press.up();
    await _settle(tester);
  });

  testWidgets('句柄拖过另一端时交换角色，同一指针持续有效', (tester) async {
    final probe = SelectionProbeControls();
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_single(probe, controller, 'one two three four'));
    final hold = await _longPress(tester, glyphCenter(tester, _k(_p), 5));
    await hold.up();
    await _settle(tester);
    expect(controller.text, 'two');
    expect(isPainted(tester, _handle(TextSelectionHandleType.left)), isTrue);

    final rect = tester.getRect(_k(_p));
    // 起点句柄对应插入点 4（x = left + 80）。
    final start = tester.getCenter(_handle(TextSelectionHandleType.left));
    final drag = await tester.startGesture(start);
    await tester.pump(const Duration(milliseconds: 16));
    final pastEnd = start + Offset(rect.right + 20 - (rect.left + 80), 0);
    await _moveInSteps(tester, drag, start, pastEnd, steps: 10);
    expect(controller.text, ' three four', reason: '起点句柄越过终点后变成终点，原终点（插入点 7）成为固定端');

    final pastStart = start + Offset(rect.left - 20 - (rect.left + 80), 0);
    await _moveInSteps(tester, drag, pastEnd, pastStart, steps: 14);
    expect(controller.text, 'one two', reason: '同一指针继续拖回，越过固定端后再次交换');
    await drag.up();
    await _settle(tester);
    expect(controller.text, 'one two');
    expect(isPainted(tester, _handle(TextSelectionHandleType.left)), isTrue);
    expect(isPainted(tester, _handle(TextSelectionHandleType.right)), isTrue);
  });

  testWidgets('句柄拖到视口边缘触发自动滚动；端点滚出视口时句柄隐藏，回来后恢复', (tester) async {
    final probe = SelectionProbeControls();
    final controller = SelectionController();
    final scroll = GlobalKey<ScrollState>();
    addTearDown(controller.dispose);
    Finder row(int i, {bool skipOffstage = true}) => find.byKey(ValueKey('row-$i'), skipOffstage: skipOffstage);
    await tester.pumpWidget(
      _app(
        probe,
        Div(
          style: Style(width: 400, height: 200),
          child: SelectionArea(
            controller: controller,
            child: Scroll(
              key: scroll,
              children: <Widget>[for (var i = 0; i < 40; i++) _text(ValueKey('row-$i'), 'row-$i')],
            ),
          ),
        ),
      ),
    );
    final hold = await _longPress(tester, glyphCenter(tester, row(2), 1));
    await hold.up();
    await _settle(tester);
    expect(controller.text, 'row');

    final end = tester.getCenter(_handle(TextSelectionHandleType.right));
    final drag = await tester.startGesture(end);
    await tester.pump(const Duration(milliseconds: 16));
    await _moveInSteps(tester, drag, end, Offset(end.dx, 195));
    for (var i = 0; i < 40; i++) {
      await tester.pump(const Duration(milliseconds: 16));
    }
    expect(scroll.currentState!.offset, greaterThan(0), reason: '句柄停在视口底边触发自动滚动');
    expect(controller.text, startsWith('row-2\n'));
    expect(controller.text, contains('row-10'), reason: '选区随滚动延伸到原视口之外的行');
    await drag.up();
    await _settle(tester);

    scroll.currentState!.jumpTo(300);
    await _settle(tester);
    expect(participantRange(tester, row(2, skipOffstage: false)), isNotNull, reason: '起点仍在选区内');
    expect(isPainted(tester, _handle(TextSelectionHandleType.left)), isFalse, reason: '起点滚出视口时句柄隐藏');

    scroll.currentState!.jumpTo(0);
    await _settle(tester);
    expect(isPainted(tester, _handle(TextSelectionHandleType.left)), isTrue, reason: '起点回到视口后句柄恢复');
    final handle = tester.getRect(_handle(TextSelectionHandleType.left));
    final text = tester.getRect(row(2));
    expect(handle.top, greaterThanOrEqualTo(text.top), reason: '句柄挂在起点所在行下方');
    expect(handle.top, lessThan(text.bottom + 20));
    expect(handle.left, lessThan(text.left + 20));
    expect(handle.right, greaterThan(text.left - 40));
  });

  testWidgets('拖动中被拖的句柄视觉隐藏，手势不中断，抬手后恢复', (tester) async {
    final probe = SelectionProbeControls();
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_single(probe, controller, 'one two three four'));
    final hold = await _longPress(tester, glyphCenter(tester, _k(_p), 5));
    await hold.up();
    await _settle(tester);
    expect(controller.text, 'two');

    final rect = tester.getRect(_k(_p));
    // 终点句柄对应插入点 7（x = left + 140）。
    final end = tester.getCenter(_handle(TextSelectionHandleType.right));
    final drag = await tester.startGesture(end);
    await tester.pump(const Duration(milliseconds: 16));
    await drag.moveBy(const Offset(12, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await drag.moveBy(const Offset(12, 0));
    await tester.pump(const Duration(milliseconds: 16));
    expect(isPainted(tester, _handle(TextSelectionHandleType.right)), isFalse, reason: '被拖动的句柄隐藏');

    final target = end + Offset(rect.right + 20 - (rect.left + 140), 0);
    await _moveInSteps(tester, drag, end + const Offset(24, 0), target);
    expect(controller.text, 'two three four', reason: '句柄隐藏期间同一手势继续生效');
    await drag.up();
    await _settle(tester);
    expect(controller.text, 'two three four');
    expect(isPainted(tester, _handle(TextSelectionHandleType.right)), isTrue);
  });

  testWidgets('长按拖动中手指在同一字符内移动，放大镜继续跟随手指', (tester) async {
    final probe = SelectionProbeControls();
    final controller = SelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_single(probe, controller, 'one two three four'));

    // 长按第 5 个字（w），先移到第 6 个字（o，x ∈ [120, 140)）的左半边让放大镜跟着拖动出现；
    // 之后每次只移动 3px，始终不离开这个字的左半边，选区与插入点都不变。
    final hold = await _longPress(tester, glyphCenter(tester, _k(_p), 5));
    expect(controller.text, 'two');
    final origin = caretPoint(tester, _k(_p), 6) + const Offset(1, 0);
    await hold.moveTo(origin);
    await tester.pump(const Duration(milliseconds: 16));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, 'two');
    final lens = find.byType(RawMagnifier);
    expect(lens, findsOneWidget);
    final first = tester.getCenter(lens);
    expect(first.dx, closeTo(origin.dx, 0.5));

    await hold.moveBy(const Offset(3, 0));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, 'two');
    expect(tester.getCenter(lens).dx, closeTo(first.dx + 3, 0.5));

    await hold.moveBy(const Offset(3, 0));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, 'two');
    expect(tester.getCenter(lens).dx, closeTo(first.dx + 6, 0.5));
    await hold.up();
    await _settle(tester);
  });
}
