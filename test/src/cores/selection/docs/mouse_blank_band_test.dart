import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/painting.dart' as flutter show BoxShadow;
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart';
import '../support/el_test_app.dart';
import '../support/selection.dart' show selectionRoots;

const _text = 'alpha beta';
const _style = Style(fontSize: 20, lineHeight: 1, fontFamily: 'Ahem');

Widget _host(Widget child) => ElTestApp(
  home: Div(
    style: Style(alignment: Alignment.topLeft),
    child: Div(
      style: Style(padding: const EdgeInsets.all(40)),
      child: Div(style: Style(width: 360, height: 240), child: child),
    ),
  ),
);

void main() {
  for (final height in [1.0, 1.4, 1.6]) {
    testWidgets('卡片悬停切换后在行带上缘拖选不跳到整行：$height', (tester) async {
      final document = SelectionController();
      addTearDown(document.dispose);
      await tester.pumpWidget(
        _host(
          DocsSelection(
            controller: document,
            child: Column(
              crossAxisAlignment: CrossAxisAlignment.start,
              children: [
                const Text('翻转与滚动跟随'),
                const Div(style: Style(height: 40)),
                // 还原文档示例卡片：hovered 变体让卡片在拖选跨过边缘时切换悬停态，
                // 级联通知会令文本成员向同一文档原样重复登记，拖选取点规则不能因此改变。
                Div(
                  semantics: Semantics(container: true, explicitChildNodes: true),
                  style: Style(
                    padding: const EdgeInsets.all(20),
                    bgColor: const Color(0xffffffff),
                    onHover: Style(boxShadow: [const flutter.BoxShadow(blurRadius: 8)]),
                    transition: [.all(const Duration(milliseconds: 200))],
                  ),
                  child: Text(
                    _text,
                    style: Style(fontFamily: 'Ahem', fontSize: 14, lineHeight: height),
                  ),
                ),
              ],
            ),
          ),
        ),
      );
      final member = selectionParticipantsOf(tester.allRenderObjects)
          .firstWhere((p) => p.selectionTextForRange(TextRange(start: 0, end: p.selectionTextLength)) == _text);
      final line = member.selectionLineGeometryAt(6)!;
      Offset at(int offset) {
        final caret = member.selectionCaretGeometryAt(offset)!;
        return member.box.localToGlobal(caret.position + Offset(0, caret.lineHeight / 2));
      }

      final mouse = await tester.startGesture(at(_text.length), kind: PointerDeviceKind.mouse);
      addTearDown(mouse.removePointer);
      await mouse.moveTo(at(6));
      await tester.pump();
      expect(document.text, 'beta');
      // 固定横坐标，往返跨过行带上缘及上方留白，范围应始终按该横坐标更新。
      final top = member.box.localToGlobal(Offset(0, line.lineTop)).dy;
      for (final dy in [...List.generate(60, (i) => -30 + i * .5), ...List.generate(60, (i) => -i * .5)]) {
        await mouse.moveTo(Offset(at(6).dx, top + dy));
        await tester.pump();
        expect(document.text, 'beta', reason: 'height=$height，距行带上缘 $dy');
      }
      await mouse.moveTo(Offset(at(8).dx, top - 10));
      await tester.pump();
      expect(document.text, 'ta', reason: '留白中横向移动仍需更新选区');
      await mouse.moveTo(Offset(at(6).dx, top - 10));
      await tester.pump();
      await mouse.up();
      expect(document.text, 'beta', reason: '留白中抬手也不能跳到整行');
      await tester.pumpWidget(const Div());
    });
  }

  testWidgets('拖选中成员真实重挂后，留白中的指针仍按行带规则保留范围', (tester) async {
    final document = SelectionController();
    addTearDown(document.dispose);
    final wrapped = ValueNotifier(false);
    addTearDown(wrapped.dispose);
    // GlobalKey 让同一渲染对象换父节点时先撤下再登记；字符串载荷重新激活后按值判等，不会被当成内容变化。
    final text = Div(
      key: GlobalKey(),
      style: const Style(fontSize: 14, lineHeight: 1.4, fontFamily: 'Ahem'),
      child: _text,
    );
    await tester.pumpWidget(
      _host(
        DocsSelection(
          controller: document,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Text('翻转与滚动跟随'),
              const Div(style: Style(height: 40)),
              // 与悬停用例同款卡片但不带 hovered，只由换父节点触发成员增减。
              Div(
                semantics: Semantics(container: true, explicitChildNodes: true),
                style: const Style(padding: EdgeInsets.all(20), bgColor: Color(0xffffffff)),
                child: ValueListenableBuilder(
                  valueListenable: wrapped,
                  builder: (context, wrap, _) => wrap
                      ? Div(
                          style: Style(padding: EdgeInsets.zero),
                          child: text,
                        )
                      : text,
                ),
              ),
            ],
          ),
        ),
      ),
    );
    final member = selectionParticipantsOf(tester.allRenderObjects)
        .firstWhere((p) => p.selectionTextForRange(TextRange(start: 0, end: p.selectionTextLength)) == _text);
    final line = member.selectionLineGeometryAt(6)!;
    Offset at(int offset) {
      final caret = member.selectionCaretGeometryAt(offset)!;
      return member.box.localToGlobal(caret.position + Offset(0, caret.lineHeight / 2));
    }

    final mouse = await tester.startGesture(at(_text.length), kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.moveTo(at(6));
    await tester.pump();
    expect(document.text, 'beta');
    // 横坐标固定，沿行带上缘及上方留白逐点触发重挂，重放应与指针移动本身取点一致。
    final top = member.box.localToGlobal(Offset(0, line.lineTop)).dy;
    for (final dy in List.generate(60, (i) => -30 + i * .5)) {
      await mouse.moveTo(Offset(at(6).dx, top + dy));
      await tester.pump();
      expect(document.text, 'beta', reason: '移动到距行带上缘 $dy');
      wrapped.value = !wrapped.value;
      await tester.pump();
      expect(selectionParticipantsOf(tester.allRenderObjects), contains(member), reason: '重挂应保留同一成员');
      expect(selectionRoots(tester).single.session.isPointerDragging, isTrue, reason: '重挂不能结束拖选，否则后续断言失去意义');
      expect(document.text, 'beta', reason: '重挂后重放不能放开留白投影：距行带上缘 $dy');
    }
    await mouse.up();
    expect(document.text, 'beta');
    await tester.pumpWidget(const Div());
  });

  testWidgets('文档反向拖选离开行带后保留范围，进入下一行带才重新定位', (tester) async {
    final document = SelectionController();
    addTearDown(document.dispose);
    await tester.pumpWidget(
      _host(
        DocsSelection(
          controller: document,
          child: const Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              Div(style: _style, child: _text),
              Div(style: Style(height: 80)),
              Div(style: _style, child: 'gamma delta'),
            ],
          ),
        ),
      ),
    );
    SelectionParticipant member(String text) =>
        selectionParticipantsOf(tester.allRenderObjects)
            .firstWhere((p) => p.selectionTextForRange(TextRange(start: 0, end: p.selectionTextLength)) == text);
    Offset at(SelectionParticipant p, int offset) {
      final caret = p.selectionCaretGeometryAt(offset)!;
      return p.box.localToGlobal(caret.position + Offset(0, caret.lineHeight / 2));
    }

    final first = member(_text), second = member('gamma delta');
    final mouse = await tester.startGesture(at(first, _text.length), kind: PointerDeviceKind.mouse);
    await mouse.moveTo(at(first, 6));
    await tester.pump();
    expect(document.text, 'beta');
    // 下方和上方空白都不能把活动端直接投影回固定端，导致选区消失。
    for (final point in [at(first, 6) + const Offset(0, 35), at(first, 6) - const Offset(0, 30)]) {
      await mouse.moveTo(point);
      await tester.pump();
      expect(document.text, 'beta');
    }
    await mouse.moveTo(at(second, 4));
    await tester.pump();
    final next = document.text;
    expect(next, contains('gamm'));
    expect(next, isNot('beta'));
    await mouse.moveTo(at(second, 4) + const Offset(0, 35));
    await tester.pump();
    expect(document.text, next);
    await mouse.up();
    expect(document.text, next, reason: '在空白中松手也保留最后有效范围');
    await tester.pumpWidget(const Div());
  });
}
