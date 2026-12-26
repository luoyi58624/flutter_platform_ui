import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show defaultTargetPlatform;
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart';
import '../support/el_test_app.dart';

/// 选区快捷键 = 焦点冒泡链（2026-08-03 裁决）语义锁：
///
/// - 指针落进选区内容 → 选区根隐式持焦（更深可聚焦目标优先）
/// - Ctrl+A/Esc 只在选区根位于焦点链上时响应；失焦后快捷键失效
/// - 嵌套根并入外层文档，Ctrl+A 只选中当前持焦根的子树；选区岛内的根保持独立

void main() {
  Widget app(Widget child) {
    return ElTestApp(
      home: Div(
        style: Style(alignment: .topLeft),
        child: Div(
          style: Style(width: 400, height: 300),
          child: Div(
            style: Style(alignment: .topLeft),
            child: child,
          ),
        ),
      ),
    );
  }

  /// 鼠标单击（触摸 tap 证明不了桌面行为）；结尾多 pump 一拍冲刷仲裁微任务。
  Future<void> mouseTapAt(WidgetTester tester, Offset position) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.down(position);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.removePointer();
    await tester.pumpAndSettle();
  }

  Future<void> pressCtrlA(WidgetTester tester) async {
    await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
    await tester.pump();
  }

  testWidgets('文档只响应平台主命令键，额外的 Shift 和非平台修饰键交还外层', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);
    const textKey = ValueKey('doc-keys');
    final apple = defaultTargetPlatform == TargetPlatform.macOS;
    final outer = <String>[];
    await tester.pumpWidget(
      app(
        CallbackShortcuts(
          bindings: {
            Shortcut(.keyA, control: apple, meta: !apple): () => outer.add('other'),
            const Shortcut(.keyA, primary: true, shift: true): () => outer.add('shift'),
            Shortcut.selectAll: () => outer.add('all'),
          },
          child: DocsSelection(
            controller: controller,
            child: const Div(key: textKey, child: 'select me'),
          ),
        ),
      ),
    );
    await mouseTapAt(tester, tester.getCenter(find.byKey(textKey)));
    final primary = apple ? LogicalKeyboardKey.metaLeft : LogicalKeyboardKey.controlLeft;
    final other = apple ? LogicalKeyboardKey.controlLeft : LogicalKeyboardKey.metaLeft;
    await tester.sendKeyDownEvent(other);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(other);
    expect(controller.text, isNull);
    await tester.sendKeyDownEvent(primary);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
    expect(controller.text, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.sendKeyUpEvent(primary);
    await tester.pump();
    expect(controller.text, 'select me');
    expect(outer, ['other', 'shift']);
  }, variant: const TargetPlatformVariant({TargetPlatform.windows, TargetPlatform.macOS}));

  testWidgets('选区根未持焦时 Ctrl+A 不响应', (tester) async {
    final controller = SelectionController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      app(
        DocsSelection(
          controller: controller,
          child: const Div(child: 'hello world'),
        ),
      ),
    );
    await pressCtrlA(tester);

    expect(controller.text, isNull, reason: '无焦点 → 快捷键无归属，不全选');
  });

  testWidgets('指针落点授予选区根焦点，Ctrl+A 全选；点击外部失焦后快捷键失效', (tester) async {
    const textKey = ValueKey('text');
    final controller = SelectionController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      app(
        DocsSelection(
          controller: controller,
          child: const Div(key: textKey, child: 'hello world'),
        ),
      ),
    );

    await mouseTapAt(tester, tester.getCenter(find.byKey(textKey)));
    await pressCtrlA(tester);
    expect(controller.text, 'hello world', reason: '落点授焦后 Ctrl+A 作用于持焦选区根');

    // 点击选区视图外空白（app 里无任何可聚焦目标/scope）→ 全局失焦。
    // 先显式清空再按 Ctrl+A：把"快捷键失效"与外点清选区口径（P3 收窄）解耦。
    await mouseTapAt(tester, const Offset(380, 280));
    controller.clear();
    await tester.pump();
    await pressCtrlA(tester);
    expect(controller.text, isNull, reason: '失焦后 Ctrl+A 不再作用于本选区根');
  });

  testWidgets('点击选区内可聚焦元素：元素持焦不被根抢占，Ctrl+A 沿链冒泡到选区根', (tester) async {
    const textKey = ValueKey('text');
    const buttonKey = ValueKey('button');
    final node = FocusNode(debugLabel: 'inner-button');
    addTearDown(node.dispose);
    final controller = SelectionController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      app(
        DocsSelection(
          controller: controller,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Div(key: textKey, child: 'hello world'),
              Div(
                key: buttonKey,
                style: const Style(width: 80, height: 36, userSelect: .none),
                focusNode: node,
                child: 'btn',
              ),
            ],
          ),
        ),
      ),
    );

    await mouseTapAt(tester, tester.getCenter(find.byKey(buttonKey)));
    expect(node.hasPrimaryFocus, isTrue, reason: '更深可聚焦目标认领本次 down，选区根让位');

    await pressCtrlA(tester);
    expect(controller.text, contains('hello world'), reason: '元素不吃 Ctrl+A → 沿链冒泡到选区根全选');
  });

  testWidgets('选区岛内的文档根独立处理 Ctrl+A，不修改外层文档', (tester) async {
    const innerKey = ValueKey('inner-text');
    final outer = SelectionController();
    final inner = SelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);

    await tester.pumpWidget(
      app(
        DocsSelection(
          controller: outer,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Div(child: 'outer text'),
              SelectionIsland(
                child: DocsSelection(
                  controller: inner,
                  child: const Div(key: innerKey, child: 'inner text'),
                ),
              ),
            ],
          ),
        ),
      ),
    );

    await mouseTapAt(tester, tester.getCenter(find.byKey(innerKey)));
    await pressCtrlA(tester);

    expect(outer.text, isNull, reason: '内层快捷键不修改外层文档');
    expect(inner.text, 'inner text');
  });

  /// 鼠标拖选（桌面档字符级拖选）。
  Future<void> mouseDrag(WidgetTester tester, Offset from, Offset to) async {
    final gesture = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await gesture.down(from);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.moveTo(to);
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.up();
    await tester.pump(const Duration(milliseconds: 16));
    await gesture.removePointer();
    await tester.pumpAndSettle();
  }

  testWidgets('嵌套文档：Ctrl+A 只选中当前持焦根的子树', (tester) async {
    const outerTextKey = ValueKey('outer-text');
    const innerTextKey = ValueKey('inner-text');
    final outer = SelectionController();
    final inner = SelectionController();
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);

    await tester.pumpWidget(
      app(
        DocsSelection(
          controller: outer,
          child: Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const Div(key: outerTextKey, child: 'outer text'),
              DocsSelection(
                controller: inner,
                child: const Div(key: innerTextKey, child: 'inner text'),
              ),
            ],
          ),
        ),
      ),
    );

    // 点击内层后全选只覆盖内层子树；内层并入外层文档，外层看到的也是这一段。
    await mouseTapAt(tester, tester.getCenter(find.byKey(innerTextKey)));
    await pressCtrlA(tester);
    expect(outer.text, 'inner text');
    expect(inner.text, 'inner text');

    // 点击外层后全选整个文档，包括嵌套的内层。
    await mouseTapAt(tester, tester.getCenter(find.byKey(outerTextKey)));
    await pressCtrlA(tester);
    expect(outer.text, 'outer text\ninner text');
    expect(inner.text, 'inner text');
  });

  testWidgets('失焦不清选区：拖选后点击选区根外空白，高亮保留、快捷键失效', (tester) async {
    const textKey = ValueKey('text');
    final controller = SelectionController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      app(
        DocsSelection(
          controller: controller,
          child: const Div(key: textKey, child: 'hello world'),
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(textKey));
    await mouseDrag(tester, rect.centerLeft + const Offset(1, 0), rect.centerRight - const Offset(1, 0));
    final selected = controller.text;
    expect(selected, isNotNull);
    expect(selected, isNotEmpty);

    // 点击选区根外空白 → 根失焦，但选区保留（2026-08-03 裁决：失焦不清除）
    await mouseTapAt(tester, const Offset(380, 280));
    expect(controller.text, selected, reason: '失焦不清选区');

    // 失焦后 Esc 无归属，选区依旧保留
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pump();
    expect(controller.text, selected, reason: '失焦后 Esc 不再作用于本根');
  });

  testWidgets('点击当前聚焦的选中区域内部才清除选区', (tester) async {
    const textKey = ValueKey('text');
    final controller = SelectionController();
    addTearDown(controller.dispose);

    await tester.pumpWidget(
      app(
        DocsSelection(
          controller: controller,
          child: const Div(key: textKey, child: 'hello world'),
        ),
      ),
    );

    final rect = tester.getRect(find.byKey(textKey));
    await mouseDrag(tester, rect.centerLeft + const Offset(1, 0), rect.centerRight - const Offset(1, 0));
    expect(controller.text, isNotNull);

    // 单击落在聚焦选区区域内部 → 清除
    await mouseTapAt(tester, rect.center);
    expect(controller.text, isNull, reason: '点击聚焦区域内部清除选区');
  });
}
