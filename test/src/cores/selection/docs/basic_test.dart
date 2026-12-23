import 'package:base_ui/base_ui.dart'
    show ElEvent, ElImageView, ElScroll, ElSelectionController, ElDocsSelection, ElStyle, ElUserSelect, ElView;

import 'dart:convert';

import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../support/selection.dart';
import '../support/el_test_app.dart';

/// 文档选区基本交互合同（桌面鼠标 + 键盘），全部经由公开控制器、手势与剪贴板断言。
///
/// 字体为测试默认等宽字体，字号 20、行高 1：每个字 20×20。

const _style = ElStyle(fontSize: 20, lineHeight: 1);

Widget _app(Widget child) => ElTestApp(
  home: Directionality(
    textDirection: TextDirection.ltr,
    child: Align(alignment: Alignment.topLeft, child: child),
  ),
);

Widget _text(Key key, String text, {ElStyle style = _style}) => ElView(key: key, style: style, child: text);

Widget _column(List<Widget> children) =>
    Column(mainAxisSize: MainAxisSize.min, crossAxisAlignment: CrossAxisAlignment.start, children: children);

Finder _k(Key key) => find.byKey(key);

const _a = Key('a');
const _b = Key('b');
const _c = Key('c');

/// 三段正文：alpha one / bravo two / charlie three。
Widget _paragraphs(ElSelectionController controller, {ValueChanged<String?>? onChanged}) => ElDocsSelection(
  controller: controller,
  onSelectionChanged: onChanged,
  child: _column([_text(_a, 'alpha one'), _text(_b, 'bravo two'), _text(_c, 'charlie three')]),
);

final _imageBytes = base64Decode(
  'iVBORw0KGgoAAAANSUhEUgAAAAEAAAABCAYAAAAfFcSJAAAACklEQVR4AWMAAQAABQABDQottAAAAABJRU5ErkJggg==',
);

void main() {
  testWidgets('单击不产生选区；按下后移动不超过拖动阈值不选', (tester) async {
    final changes = <String?>[];
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_paragraphs(controller, onChanged: changes.add)));

    await mouseClick(tester, glyphCenter(tester, _k(_b), 3));
    expect(controller.hasSelection, isFalse);
    expect(controller.text, isNull);

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.down(caretPoint(tester, _k(_b), 2));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(2, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveBy(const Offset(1, 1));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.hasSelection, isFalse, reason: '累计位移 3px，未超过拖动阈值');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.removePointer();
    await tester.pump(kSelectionClickGap);
    expect(controller.hasSelection, isFalse);
    expect(changes.whereType<String>(), isEmpty, reason: '从未出现过非空选区');
  });

  testWidgets('单段部分拖选、跨三段拖选与反向拖选，复制时段间以换行连接', (tester) async {
    final clipboard = mockClipboard(tester);
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_paragraphs(controller)));

    await mouseDrag(tester, caretPoint(tester, _k(_a), 2), caretPoint(tester, _k(_a), 6));
    expect(controller.text, 'pha ');
    expect(participantRange(tester, _k(_a)), const TextRange(start: 2, end: 6));
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), 'pha ');

    await mouseDrag(tester, caretPoint(tester, _k(_a), 2), caretPoint(tester, _k(_c), 4));
    expect(controller.text, 'pha one\nbravo two\nchar');
    expect(participantRange(tester, _k(_b)), const TextRange(start: 0, end: 9));
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), 'pha one\nbravo two\nchar');

    await mouseDrag(tester, caretPoint(tester, _k(_c), 4), caretPoint(tester, _k(_a), 2));
    expect(controller.text, 'pha one\nbravo two\nchar', reason: '反向拖选得到同一段文本');
    expect(participantRange(tester, _k(_a)), const TextRange(start: 2, end: 9));
    expect(participantRange(tester, _k(_c)), const TextRange(start: 0, end: 4));
    await controller.copy();
    expect(clipboard(), 'pha one\nbravo two\nchar');
  });

  testWidgets('双击选词：英文单词、连续中日韩字符整段、标点单独成词；双击后拖动按词正反向扩展', (tester) async {
    const latin = Key('latin');
    const han = Key('han');
    const words = Key('words');
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: controller,
          child: _column([_text(latin, 'hello world, foo'), _text(han, '我们喜欢编程'), _text(words, 'one two three four')]),
        ),
      ),
    );

    await mouseClick(tester, glyphCenter(tester, _k(latin), 7), count: 2);
    expect(controller.text, 'world');
    await mouseClick(tester, glyphCenter(tester, _k(latin), 11), count: 2);
    expect(controller.text, ',', reason: '标点单独成词');
    await mouseClick(tester, glyphCenter(tester, _k(han), 2), count: 2);
    expect(controller.text, '我们喜欢编程', reason: '文本内核把连续的中日韩字符合并为一个词单元');

    // 第二次按下后不松开直接拖动：按词扩展，越过起点后反向仍包含原词。
    final origin = glyphCenter(tester, _k(words), 5);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.down(origin);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 40));
    await gesture.down(origin);
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, 'two');
    await gesture.moveTo(glyphCenter(tester, _k(words), 15));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, 'two three four');
    await gesture.moveTo(glyphCenter(tester, _k(words), 1));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, 'one two');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.removePointer();
    await tester.pump(kSelectionClickGap);
    expect(controller.text, 'one two');
  });

  testWidgets('三击选段；三击后拖动按段正反向扩展', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_paragraphs(controller)));

    await mouseClick(tester, glyphCenter(tester, _k(_b), 3), count: 3);
    expect(controller.text, 'bravo two');

    final origin = glyphCenter(tester, _k(_b), 3);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    for (var i = 0; i < 2; i++) {
      await gesture.down(origin);
      await tester.pump(const Duration(milliseconds: 16));
      await gesture.up();
      await tester.pump(const Duration(milliseconds: 40));
    }
    await gesture.down(origin);
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, 'bravo two');
    await gesture.moveTo(glyphCenter(tester, _k(_c), 4));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, 'bravo two\ncharlie three');
    await gesture.moveTo(glyphCenter(tester, _k(_a), 4));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, 'alpha one\nbravo two');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.removePointer();
    await tester.pump(kSelectionClickGap);
    expect(controller.text, 'alpha one\nbravo two');
  });

  testWidgets('Shift+点击从上次单击位置延长；已有选区时从 anchor 延长', (tester) async {
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(_app(_paragraphs(controller)));

    await mouseClick(tester, caretPoint(tester, _k(_a), 2));
    expect(controller.hasSelection, isFalse);
    await mouseClick(tester, caretPoint(tester, _k(_b), 4), shift: true);
    expect(controller.text, 'pha one\nbrav');
    await mouseClick(tester, caretPoint(tester, _k(_c), 3), shift: true);
    expect(controller.text, 'pha one\nbravo two\ncha', reason: 'anchor 仍是最初单击的位置');
    await mouseClick(tester, caretPoint(tester, _k(_a), 0), shift: true);
    expect(controller.text, 'al', reason: '越过 anchor 反向延长');

    await mouseDrag(tester, caretPoint(tester, _k(_b), 1), caretPoint(tester, _k(_b), 5));
    expect(controller.text, 'ravo');
    await mouseClick(tester, caretPoint(tester, _k(_c), 3), shift: true);
    expect(controller.text, 'ravo two\ncha', reason: '从拖选的 anchor 延长');
  });

  testWidgets('Ctrl+C 复制、Esc 清除、单击文档内空白清除', (tester) async {
    final clipboard = mockClipboard(tester);
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: controller,
          child: SizedBox(
            width: 400,
            height: 300,
            child: Align(
              alignment: Alignment.topLeft,
              child: _column([_text(_a, 'alpha one'), _text(_b, 'bravo two'), _text(_c, 'charlie three')]),
            ),
          ),
        ),
      ),
    );

    await mouseDrag(tester, textStart(tester, _k(_a)), textEnd(tester, _k(_b)));
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), 'alpha one\nbravo two');

    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(controller.hasSelection, isFalse);
    expect(participantRange(tester, _k(_a)), isNull);

    await mouseDrag(tester, textStart(tester, _k(_a)), textEnd(tester, _k(_b)));
    expect(controller.hasSelection, isTrue);
    await mouseClick(tester, const Offset(320, 260));
    expect(controller.hasSelection, isFalse, reason: '单击文档内的空白清除选区');
    expect(participantRange(tester, _k(_b)), isNull);
  });

  testWidgets('userSelect none 内容：拖过不高亮、不计入复制；在其上起手不开始选区，点击照常触发', (tester) async {
    const button = Key('button');
    final clipboard = mockClipboard(tester);
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    var taps = 0;
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: controller,
          child: _column([
            _text(_a, 'alpha one'),
            ElView(
              key: button,
              style: const ElStyle(fontSize: 20, lineHeight: 1, userSelect: ElUserSelect.none),
              event: ElEvent(onTap: (_) => taps++),
              child: 'press me',
            ),
            _text(_c, 'charlie three'),
          ]),
        ),
      ),
    );

    await mouseDrag(tester, textStart(tester, _k(_a)), textEnd(tester, _k(_c)));
    expect(controller.text, 'alpha one\ncharlie three');
    expect(participantRange(tester, _k(button)), isNull);
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), 'alpha one\ncharlie three');

    controller.clear();
    await tester.pump();
    await mouseDrag(tester, glyphCenter(tester, _k(button), 2), textEnd(tester, _k(_c)));
    expect(controller.hasSelection, isFalse, reason: '在 userSelect none 上起手不开始选区');

    final before = taps;
    await mouseClick(tester, tester.getCenter(_k(button)));
    expect(taps, before + 1);
    expect(controller.hasSelection, isFalse);

    // 文档根自身包在 userSelect none 里时，不继承根外的禁选声明。
    const own = Key('own');
    final scoped = ElSelectionController();
    addTearDown(scoped.dispose);
    await tester.pumpWidget(
      _app(
        ElView(
          style: const ElStyle(userSelect: ElUserSelect.none),
          child: ElDocsSelection(controller: scoped, child: _text(own, 'own text')),
        ),
      ),
    );
    scoped.selectAll();
    await tester.pump();
    expect(scoped.text, 'own text');
  });

  testWidgets('userSelect all：鼠标拖选保持字符级精度，双击 / 长按命中选中整个作用域，单击只清空，第三击无操作', (tester) async {
    // 作用域含两行：整体选中（两行）与按段选中（一行）可以区分。
    const scope = Key('scope');
    const atom = Key('atom');
    const tail = Key('tail');
    const whole = 'atomic token\nsecond part';
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: controller,
          child: _column([
            _text(_a, 'alpha one'),
            ElView(
              key: scope,
              style: const ElStyle(userSelect: ElUserSelect.all),
              child: _column([_text(atom, 'atomic token'), _text(tail, 'second part')]),
            ),
            _text(_c, 'charlie three'),
          ]),
        ),
      ),
    );

    // 1. 普通鼠标拖选部分落入：保持字符级精度，只选到落点，不扩成整个作用域。
    await mouseDrag(tester, textStart(tester, _k(_a)), caretPoint(tester, _k(atom), 3));
    expect(controller.text, 'alpha one\nato');
    expect(participantRange(tester, _k(atom)), const TextRange(start: 0, end: 3));
    expect(participantRange(tester, _k(tail)), isNull);

    await mouseDrag(tester, textEnd(tester, _k(_c)), caretPoint(tester, _k(tail), 7));
    expect(controller.text, 'part\ncharlie three');
    expect(participantRange(tester, _k(atom)), isNull);

    await mouseDrag(tester, caretPoint(tester, _k(atom), 2), caretPoint(tester, _k(atom), 6));
    expect(controller.text, 'omic', reason: '在作用域内部拖选同样按字符');

    // 2. 桌面双击命中：选中整个作用域，而不是所在的词。
    await mouseClick(tester, glyphCenter(tester, _k(atom), 8), count: 2);
    expect(controller.text, whole);
    await mouseClick(tester, glyphCenter(tester, _k(tail), 9), count: 2);
    expect(controller.text, whole, reason: '命中作用域内任一后代都选中整个作用域');

    // 3. 双击之后的第三击无操作：保持整个作用域，不退成按段选中的单行。
    await mouseClick(tester, glyphCenter(tester, _k(atom), 8), count: 3);
    expect(controller.text, whole);

    // 4. 桌面单击只清空现有选区，不产生新的选区。
    controller.selectAll();
    await tester.pump();
    expect(controller.hasSelection, isTrue);
    await mouseClick(tester, glyphCenter(tester, _k(atom), 3));
    expect(controller.hasSelection, isFalse);
    await mouseClick(tester, glyphCenter(tester, _k(tail), 3));
    expect(controller.hasSelection, isFalse);

    // 5. 移动端长按命中：选中整个作用域。
    final hold = await tester.startGesture(glyphCenter(tester, _k(atom), 8));
    await tester.pump(const Duration(milliseconds: 500));
    expect(controller.text, whole);
    await hold.up();
    for (var i = 0; i < 3; i++) {
      await tester.pump(const Duration(milliseconds: 300));
    }
    expect(controller.text, whole);
  });

  testWidgets('图片：替代文本优先，其次源地址；都为空时文本为空串但 hasSelection 为 true', (tester) async {
    const image = Key('image');
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    final changes = <String?>[];
    var notifications = 0;
    controller.addListener(() => notifications++);
    var alt = 'picture';
    String? src = 'pic.png';
    var withText = true;
    late StateSetter rebuild;
    await tester.pumpWidget(
      _app(
        StatefulBuilder(
          builder: (context, setState) {
            rebuild = setState;
            final picture = ElImageView.memory(
              _imageBytes,
              key: image,
              alt: alt.isEmpty ? null : alt,
              src: src,
              width: 24,
              height: 24,
            );
            return ElDocsSelection(
              controller: controller,
              onSelectionChanged: changes.add,
              child: withText ? _column([_text(_a, 'alpha one'), picture, _text(_c, 'charlie three')]) : picture,
            );
          },
        ),
      ),
    );
    await tester.pump();

    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'alpha one\npicture\ncharlie three');
    await mouseDrag(tester, textStart(tester, _k(_a)), textEnd(tester, _k(_c)));
    expect(controller.text, 'alpha one\npicture\ncharlie three', reason: '拖选经过图片同样取替代文本');
    expect(participantRange(tester, _k(image)), isNotNull);

    rebuild(() => withText = false);
    await tester.pump();
    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'picture');

    // 已选图片同尺寸更新替代文本：主动通知控制器与回调，不依赖读取 text。
    notifications = 0;
    rebuild(() => alt = 'after');
    await tester.pump();
    expect(changes.last, 'after');
    expect(notifications, 1);
    expect(controller.text, 'after');

    rebuild(() => alt = '');
    await tester.pump();
    expect(changes.last, 'pic.png');
    expect(controller.text, 'pic.png', reason: '没有替代文本时取源地址');

    rebuild(() => src = 'updated.png');
    await tester.pump();
    expect(changes.last, 'updated.png', reason: '选中的图片缺少替代文本时，源地址变化也会通知');

    rebuild(() => alt = 'caption');
    await tester.pump();
    expect(changes.last, 'caption');
    final beforeSourceChange = changes.length;
    final notificationsBeforeSourceChange = notifications;
    rebuild(() => src = null);
    await tester.pump();
    expect(changes.length, beforeSourceChange);
    expect(notifications, notificationsBeforeSourceChange);

    rebuild(() => alt = '');
    await tester.pump();
    expect(changes.last, '');
    expect(controller.hasSelection, isTrue);
    expect(controller.text, '');
  });

  testWidgets('拖选成立后滚轮滚动：继续从原 anchor 伸缩', (tester) async {
    final controller = ElSelectionController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    Finder row(int i) => find.byKey(ValueKey('row-$i'));
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 400,
          height: 200,
          child: ElDocsSelection(
            controller: controller,
            child: ElScroll(
              controller: scroll,
              children: [for (var i = 0; i < 40; i++) _text(ValueKey('row-$i'), 'row-$i')],
            ),
          ),
        ),
      ),
    );

    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.down(caretPoint(tester, row(1), 2));
    await tester.pump(const Duration(milliseconds: 16));
    final hover = caretPoint(tester, row(3), 3);
    await gesture.moveTo(hover);
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.text, 'w-1\nrow-2\nrow');

    final wheel = TestPointer(77, PointerDeviceKind.mouse);
    await tester.sendEventToBinding(wheel.hover(hover));
    await tester.sendEventToBinding(wheel.scroll(const Offset(0, 100)));
    await tester.pumpAndSettle();
    expect(scroll.offset, greaterThan(0));

    // 指针仍在原屏幕位置，下面换成了另一行；轻微移动后 focus 跟随，anchor 不变。
    await gesture.moveTo(hover + const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 16));
    // 视口顶端在 y=0，每行 20px。
    final under = ((hover.dy + scroll.offset) / 20).floor();
    expect(under, greaterThan(3));
    final expected = ['w-1', for (var i = 2; i < under; i++) 'row-$i', 'row'].join('\n');
    expect(controller.text, expected);
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.removePointer();
    await tester.pump(kSelectionClickGap);
    expect(controller.text, expected);
    expect(
      participantRange(tester, find.byKey(const ValueKey('row-1'), skipOffstage: false)),
      const TextRange(start: 2, end: 5),
    );
  });

  testWidgets('按下未拖动时滚动使原坐标落到另一字符：本次移动只更新折叠位置', (tester) async {
    final controller = ElSelectionController();
    final scroll = ScrollController();
    addTearDown(controller.dispose);
    addTearDown(scroll.dispose);
    Finder row(int i) => find.byKey(ValueKey('row-$i'));
    await tester.pumpWidget(
      _app(
        SizedBox(
          width: 400,
          height: 200,
          child: ElDocsSelection(
            controller: controller,
            child: ElScroll(
              controller: scroll,
              children: [for (var i = 0; i < 40; i++) _text(ValueKey('row-$i'), 'row-$i')],
            ),
          ),
        ),
      ),
    );

    final origin = caretPoint(tester, row(1), 2);
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.down(origin);
    await tester.pump(const Duration(milliseconds: 16));
    scroll.jumpTo(40);
    await tester.pump();
    await gesture.moveTo(origin + const Offset(60, 60));
    await tester.pump(const Duration(milliseconds: 16));
    expect(controller.hasSelection, isFalse, reason: '滚动后的第一次移动只把折叠位置换到原坐标下的新字符');
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.removePointer();
    await tester.pump(kSelectionClickGap);
    expect(controller.hasSelection, isFalse);

    // 下一次拖选照常工作。
    await mouseDrag(tester, caretPoint(tester, row(5), 0), caretPoint(tester, row(5), 5, after: true));
    expect(controller.text, 'row-5');
  });

  testWidgets('Flutter 原生 RichText 在 ElDocsSelection 内不可选，全选与拖选都不包含它', (tester) async {
    final clipboard = mockClipboard(tester);
    final controller = ElSelectionController();
    addTearDown(controller.dispose);
    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: controller,
          child: _column([
            _text(_a, 'alpha one'),
            RichText(
              text: const TextSpan(text: 'rich text', style: TextStyle(fontSize: 20)),
            ),
            _text(_c, 'charlie three'),
          ]),
        ),
      ),
    );

    controller.selectAll();
    await tester.pump();
    expect(controller.text, 'alpha one\ncharlie three');

    await mouseDrag(tester, textStart(tester, _k(_a)), textEnd(tester, _k(_c)));
    expect(controller.text, 'alpha one\ncharlie three');
    await pressCommand(tester, LogicalKeyboardKey.keyC);
    expect(clipboard(), 'alpha one\ncharlie three');
  });

  group('迁移自已删除的官方协议测试', () {
    testWidgets('原地替换内容后复制取新内容，缩短后裁剪范围；替换成员后只包含当前挂载内容', (tester) async {
      final controller = ElSelectionController();
      addTearDown(controller.dispose);
      Widget same(String text) =>
          _app(ElDocsSelection(controller: controller, child: _text(const ValueKey('same-node'), text)));
      await tester.pumpWidget(same('alpha'));
      controller.selectAll();
      await tester.pump();
      expect(controller.text, 'alpha');
      await tester.pumpWidget(same('bravo'));
      await tester.pump();
      expect(controller.text, 'bravo');
      await tester.pumpWidget(same('new'));
      await tester.pump();
      expect(controller.text, 'new');
      expect(controller.hasSelection, isTrue);

      Widget members(bool replace) => _app(
        ElDocsSelection(
          controller: controller,
          child: _column([
            _text(ValueKey(replace ? 'new' : 'old'), replace ? 'new' : 'old'),
            _text(const ValueKey('survivor'), 'survivor'),
          ]),
        ),
      );
      await tester.pumpWidget(members(false));
      controller.selectAll();
      await tester.pump();
      expect(controller.text, 'old\nsurvivor');
      await tester.pumpWidget(members(true));
      await tester.pump();
      expect(controller.text ?? '', isNot(contains('old')), reason: '卸载的成员不进入复制结果');
      controller.selectAll();
      await tester.pump();
      expect(controller.text, 'new\nsurvivor');
    });

    testWidgets('跨节点选区在重排与滚动后保持原 Unicode 位置', (tester) async {
      const first = 'A👩🏽‍💻éZ';
      const firstKey = Key('first');
      const secondKey = Key('second');
      final controller = ElSelectionController();
      final scroll = ScrollController();
      final inset = ValueNotifier(0.0);
      addTearDown(controller.dispose);
      addTearDown(scroll.dispose);
      addTearDown(inset.dispose);
      await tester.pumpWidget(
        _app(
          SizedBox(
            width: 400,
            height: 200,
            child: ElDocsSelection(
              controller: controller,
              child: ElScroll(
                controller: scroll,
                children: [
                  ValueListenableBuilder<double>(
                    valueListenable: inset,
                    builder: (context, top, child) => Padding(
                      padding: EdgeInsets.only(top: top),
                      child: child,
                    ),
                    child: _column([
                      _text(firstKey, first),
                      const SizedBox(height: 60),
                      _text(secondKey, 'second document node'),
                      const SizedBox(height: 500),
                    ]),
                  ),
                ],
              ),
            ),
          ),
        ),
      );
      await mouseDrag(tester, textStart(tester, _k(firstKey)), caretPoint(tester, _k(secondKey), 5));
      expect(controller.text, '$first\nsecon');

      inset.value = 48;
      await tester.pump();
      scroll.jumpTo(24);
      await tester.pump();
      expect(controller.text, '$first\nsecon', reason: '端点按内容偏移保存，重排和滚动不改变选中内容');
      expect(participantRange(tester, _k(secondKey)), const TextRange(start: 0, end: 5));
    });

    testWidgets('内容移到另一个文档时撤下旧选区，新文档不带入旧范围', (tester) async {
      final left = ElSelectionController();
      final right = ElSelectionController();
      addTearDown(left.dispose);
      addTearDown(right.dispose);
      final textKey = GlobalKey();
      var moveRight = false;
      late StateSetter rebuild;
      Widget text() => _text(textKey, 'moving text');
      await tester.pumpWidget(
        _app(
          StatefulBuilder(
            builder: (context, setState) {
              rebuild = setState;
              return _column([
                SizedBox(
                  width: 320,
                  height: 80,
                  child: ElDocsSelection(controller: left, child: moveRight ? const SizedBox() : text()),
                ),
                SizedBox(
                  width: 320,
                  height: 80,
                  child: ElDocsSelection(controller: right, child: moveRight ? text() : const SizedBox()),
                ),
              ]);
            },
          ),
        ),
      );
      left.selectAll();
      await tester.pump();
      expect(left.text, 'moving text');

      rebuild(() => moveRight = true);
      await tester.pump();
      expect(left.text, isNull);
      expect(right.text, isNull, reason: '同一正文换到另一文档不得带入旧范围');
      expect(participantRange(tester, find.byKey(textKey)), isNull);

      right.selectAll();
      await tester.pump();
      expect(right.text, 'moving text');
      await tester.pumpWidget(const SizedBox());
      expect(right.text, isNull);
      await tester.pump();
      expect(tester.takeException(), isNull);
    });
  });
}
