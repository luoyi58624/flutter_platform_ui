import 'package:base_ui/base_ui.dart';
import 'package:flutter/gestures.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../div/support/el_finders.dart' show ElTextFinders;
import '../support/el_test_app.dart';

Widget _app(Widget child) => ElTestApp(
  home: ElView(
    style: ElStyle(alignment: Alignment.topLeft),
    child: child,
  ),
);

Future<void> _mouseClick(WidgetTester tester, Finder target) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.down(tester.getCenter(target));
  await tester.pump(const Duration(milliseconds: 16));
  await mouse.up();
  await mouse.removePointer();
  await tester.pumpAndSettle();
}

Future<void> _mouseDrag(WidgetTester tester, Offset from, Offset to) async {
  final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
  await mouse.down(from);
  await tester.pump(const Duration(milliseconds: 16));
  await mouse.moveTo(to);
  await tester.pump(const Duration(milliseconds: 16));
  await mouse.up();
  await mouse.removePointer();
  await tester.pumpAndSettle();
}

Future<void> _pressCtrl(WidgetTester tester, LogicalKeyboardKey key) async {
  await tester.sendKeyDownEvent(LogicalKeyboardKey.controlLeft);
  await tester.sendKeyEvent(key);
  await tester.sendKeyUpEvent(LogicalKeyboardKey.controlLeft);
  await tester.pump();
}

void main() {
  testWidgets('滚出起点后依次展开两份源码，标题和源码仍按文档顺序选中', (tester) async {
    final page = ElSelectionController();
    final scroll = ScrollController();
    final first = ValueNotifier(false);
    final second = ValueNotifier(false);
    final firstCode = 'first code';
    final secondCode = 'second code';
    addTearDown(page.dispose);
    addTearDown(scroll.dispose);
    addTearDown(first.dispose);
    addTearDown(second.dispose);

    Widget section(String label, ValueNotifier<bool> expanded, String code) {
      return Column(
        crossAxisAlignment: CrossAxisAlignment.stretch,
        children: [
          ElView(key: ValueKey(label), child: label),
          ElView(
            key: ValueKey(expanded),
            event: ElEvent(onTap: (_) => expanded.value = !expanded.value),
            style: const ElStyle(height: 32, userSelect: .none),
            child: 'show source',
          ),
          ValueListenableBuilder(
            valueListenable: expanded,
            builder: (context, value, child) => ElView(
              style: ElStyle(clipBehavior: .hardEdge),
              child: TweenAnimationBuilder<double>(
                tween: Tween(end: value ? 1 : 0),
                duration: const Duration(milliseconds: 250),
                builder: (_, factor, child) => ElView(
                  style: ElStyle(alignment: .topLeft, heightFactor: factor),
                  child: child,
                ),
                child: value ? child : const ElView(),
              ),
            ),
            child: ElView(
              style: ElStyle(padding: const EdgeInsets.only(left: 45)),
              child: ElView(
                style: ElStyle(height: 128),
                child: ElDocsSelection(
                  child: ElView(key: ValueKey(code), child: code),
                ),
              ),
            ),
          ),
        ],
      );
    }

    await tester.pumpWidget(
      _app(
        ElView(
          style: ElStyle(width: 400, height: 200),
          child: ElDocsSelection(
            controller: page,
            child: ElScroll(
              controller: scroll,
              children: [
                section('first heading', first, firstCode),
                section('second heading', second, secondCode),
                const ElView(key: ValueKey('last heading'), child: 'last heading'),
                const ElView(style: ElStyle(height: 360)),
              ],
            ),
          ),
        ),
      ),
    );

    final start = find.byKey(const ValueKey('first heading'), skipOffstage: false);
    final from = tester.getTopLeft(start) + const Offset(1, 8);
    final to = tester.getTopLeft(find.byKey(const ValueKey('last heading'))) + const Offset(350, 8);
    await _mouseDrag(tester, from, to);
    expect(page.text, 'first heading\nsecond heading\nlast heading');

    await tester.tap(find.byKey(ValueKey(first)));
    await tester.pumpAndSettle();
    final firstExpanded = page.text;
    final nextToggle = find.byKey(ValueKey(second));
    scroll.jumpTo(tester.getCenter(nextToggle).dy - 140);
    await tester.pumpAndSettle();
    expect(nextToggle.hitTestable(), findsOneWidget);
    expect(tester.getBottomLeft(start).dy, lessThan(0));
    expect(page.text, firstExpanded);

    await tester.tap(nextToggle);
    await tester.pumpAndSettle();
    expect(second.value, isTrue);
    expect(firstExpanded, 'first heading\nfirst code\nsecond heading\nlast heading');
    expect(page.text, 'first heading\nfirst code\nsecond heading\nsecond code\nlast heading');
  });

  testWidgets('常驻文档展开和收起源码时保持拖选端点，滚动不改变选中的内容', (tester) async {
    const heading = ValueKey('first heading');
    const nextHeading = ValueKey('next heading');
    const toggle = ValueKey('toggle code');
    const code = 'readonly source\nline 2\nline 3';
    final page = ElSelectionController();
    final scroll = ScrollController();
    final expanded = ValueNotifier(false);
    final changes = <String?>[];
    var notifications = 0;
    page.addListener(() => notifications++);
    addTearDown(page.dispose);
    addTearDown(scroll.dispose);
    addTearDown(expanded.dispose);

    await tester.pumpWidget(
      _app(
        ElView(
          style: ElStyle(width: 400, height: 200),
          child: ElDocsSelection(
            controller: page,
            onSelectionChanged: changes.add,
            child: ElScroll(
              controller: scroll,
              children: [
                const ElView(key: heading, child: 'start text'),
                const ElView(style: ElStyle(height: 45)),
                ElView(
                  key: toggle,
                  event: ElEvent(onTap: (_) => expanded.value = !expanded.value),
                  style: const ElStyle(height: 32, userSelect: .none),
                  child: 'show source',
                ),
                ValueListenableBuilder(
                  valueListenable: expanded,
                  builder: (context, value, child) =>
                      value ? child! : const ElView(style: ElStyle(width: 0, height: 0)),
                  child: ElView(
                    style: ElStyle(height: 128),
                    child: ElDocsSelection(
                      child: ElView(key: ValueKey(code), child: code),
                    ),
                  ),
                ),
                const ElView(key: nextHeading, child: 'finish text'),
                const ElView(style: ElStyle(height: 360)),
                const ElView(child: 'outside text'),
              ],
            ),
          ),
        ),
      ),
    );

    final start = tester.getRect(find.byKey(heading));
    final end = tester.getRect(find.byKey(nextHeading));
    final origin = start.centerLeft + const Offset(1, 0);
    await _mouseDrag(tester, origin, end.centerRight - const Offset(1, 0));
    expect(page.text, 'start text\nfinish text');

    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    expect(expanded.value, isTrue);
    expect(page.text, 'start text\n$code\nfinish text');

    scroll.jumpTo(123);
    await tester.pumpAndSettle();
    expect(page.text, 'start text\n$code\nfinish text');

    scroll.jumpTo(0);
    await tester.pumpAndSettle();
    final beforeCollapse = changes.length;
    final notificationsBeforeCollapse = notifications;
    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    expect(expanded.value, isFalse);
    // 撤下的是选区中间的内容，两侧端点都没移动，也要主动通知订阅者。
    expect(changes.skip(beforeCollapse), ['start text\nfinish text']);
    expect(notifications, notificationsBeforeCollapse + 1);
    expect(page.text, 'start text\nfinish text');

    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    final source = tester.getTopLeft(find.byKey(const ValueKey(code)));
    await _mouseDrag(tester, origin, source + const Offset(65, 8));
    expect(page.text, startsWith('start text\nread'));
    expect(page.text, isNot(contains('finish text')));

    await tester.tap(find.byKey(toggle));
    await tester.pumpAndSettle();
    expect(expanded.value, isFalse);
    expect(page.text, 'start text', reason: '收起源码移除终点时，仅保留此前已选中的成员');
  });

  testWidgets('禁用未选中的嵌套根时保留外层已有选区', (tester) async {
    const pageKey = ValueKey('page text');
    final outer = ElSelectionController();
    final inner = ElSelectionController();
    final enabled = ValueNotifier(true);
    addTearDown(outer.dispose);
    addTearDown(inner.dispose);
    addTearDown(enabled.dispose);

    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: outer,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ElView(key: pageKey, child: 'page text'),
              ValueListenableBuilder(
                valueListenable: enabled,
                builder: (context, value, child) => ElDocsSelection(controller: inner, enabled: value, child: child!),
                child: const ElView(child: 'nested text'),
              ),
            ],
          ),
        ),
      ),
    );

    final box = tester.getRect(find.byKey(pageKey));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.down(box.centerLeft + const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await mouse.moveTo(box.centerRight - const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await mouse.up();
    await mouse.removePointer();
    await tester.pumpAndSettle();
    expect(outer.text, 'page text');
    expect(inner.text, isNull);

    enabled.value = false;
    await tester.pumpAndSettle();

    expect(outer.text, 'page text');
    expect(inner.text, isNull);
    expect(tester.takeException(), isNull);
  });

  testWidgets('嵌套文档的 El 文本参与拖选回调和各层 Ctrl+A，禁用时只撤下内层', (tester) async {
    final page = ElSelectionController();
    final section = ElSelectionController();
    final nested = ElSelectionController();
    final enabled = ValueNotifier(true);
    final changes = <String?>[];
    var notifications = 0;
    nested.addListener(() => notifications++);
    addTearDown(page.dispose);
    addTearDown(section.dispose);
    addTearDown(nested.dispose);
    addTearDown(enabled.dispose);

    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: page,
          child: Column(
            mainAxisSize: MainAxisSize.min,
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              const ElView(key: ValueKey('page text'), child: 'page text'),
              ElDocsSelection(
                controller: section,
                child: Column(
                  crossAxisAlignment: CrossAxisAlignment.start,
                  children: [
                    const ElView(key: ValueKey('section head'), child: 'section head'),
                    ValueListenableBuilder(
                      valueListenable: enabled,
                      builder: (context, value, child) => ElDocsSelection(
                        controller: nested,
                        enabled: value,
                        onSelectionChanged: changes.add,
                        child: child!,
                      ),
                      child: const Column(
                        crossAxisAlignment: CrossAxisAlignment.start,
                        children: [
                          ElView(key: ValueKey('inner first'), child: 'inner first'),
                          ElView(key: ValueKey('inner second'), child: 'inner second'),
                        ],
                      ),
                    ),
                    const ElView(child: 'section tail'),
                  ],
                ),
              ),
              const ElView(key: ValueKey('page tail'), child: 'page tail'),
            ],
          ),
        ),
      ),
    );

    final first = find.byKey(const ValueKey('inner first'));
    final second = find.byKey(const ValueKey('inner second'));
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    await mouse.down(tester.getRect(first).centerLeft + const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await mouse.moveTo(tester.getRect(second).centerRight - const Offset(1, 0));
    await tester.pump(const Duration(milliseconds: 16));
    await mouse.up();
    await mouse.removePointer();
    await tester.pumpAndSettle();

    const innerText = 'inner first\ninner second';
    expect(page.text, innerText);
    expect(changes, isNotEmpty);
    expect(changes.last, innerText);
    expect(nested.text, innerText);
    expect(section.text, innerText);

    await _mouseClick(tester, first);
    await _pressCtrl(tester, LogicalKeyboardKey.keyA);
    expect(page.text, innerText);
    expect(nested.text, innerText);

    await _mouseClick(tester, find.byKey(const ValueKey('section head')));
    await _pressCtrl(tester, LogicalKeyboardKey.keyA);
    const sectionText = 'section head\n$innerText\nsection tail';
    expect(page.text, sectionText);
    expect(section.text, sectionText);
    expect(nested.text, innerText);

    final beforeDisable = changes.length;
    final notificationsBeforeDisable = notifications;
    enabled.value = false;
    await tester.pumpAndSettle();
    // 先断言回调：通知必须主动发生，不能靠读取 controller.text 才补发。
    expect(changes.skip(beforeDisable), [null]);
    expect(notifications, notificationsBeforeDisable + 1);
    expect(nested.text, isNull);
    expect(section.text, 'section head\nsection tail');
    expect(page.text, 'section head\nsection tail');

    final beforeEnable = changes.length;
    final notificationsBeforeEnable = notifications;
    enabled.value = true;
    await tester.pumpAndSettle();
    expect(changes.skip(beforeEnable), [innerText]);
    expect(notifications, notificationsBeforeEnable + 1);
    expect(nested.text, innerText);
    expect(section.text, sectionText);
    expect(page.text, sectionText);
  });

  testWidgets('内层移到另一个文档后按新归属通知选中文本', (tester) async {
    final first = ElSelectionController();
    final second = ElSelectionController();
    final inner = ElSelectionController();
    final moved = ValueNotifier(false);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    addTearDown(inner.dispose);
    addTearDown(moved.dispose);
    final changes = <String?>[];
    final nested = ElDocsSelection(
      key: GlobalKey(),
      controller: inner,
      onSelectionChanged: changes.add,
      child: const ElView(child: 'moving text'),
    );

    Widget document(ElSelectionController controller, String label, {required bool containsInner}) => ElDocsSelection(
      controller: controller,
      child: Column(
        crossAxisAlignment: CrossAxisAlignment.start,
        children: [
          ElView(child: '$label head'),
          if (containsInner) nested,
          ElView(child: '$label tail'),
        ],
      ),
    );

    await tester.pumpWidget(
      _app(
        ValueListenableBuilder(
          valueListenable: moved,
          builder: (context, value, child) => Column(
            crossAxisAlignment: CrossAxisAlignment.start,
            children: [
              document(first, 'first', containsInner: !value),
              document(second, 'second', containsInner: value),
            ],
          ),
        ),
      ),
    );
    first.selectAll();
    await tester.pumpAndSettle();
    expect(changes, ['moving text']);

    moved.value = true;
    await tester.pumpAndSettle();
    expect(changes, ['moving text', null]);
    expect(first.text, 'first head\nfirst tail');
    expect(inner.text, isNull);

    second.selectAll();
    await tester.pumpAndSettle();
    expect(changes, ['moving text', null, 'moving text']);
    expect(second.text, 'second head\nmoving text\nsecond tail');
  });

  testWidgets('页面全选不纳入锚定浮层里未单独声明选区的 ElText', (tester) async {
    final page = ElSelectionController();
    final popup = GlobalKey<ElPopupState>();
    addTearDown(page.dispose);

    await tester.pumpWidget(
      _app(
        ElDocsSelection(
          controller: page,
          child: ElPopup(
            key: popup,
            child: const ElView(child: 'page text'),
            builder: (context) => const ElText('popup text'),
          ),
        ),
      ),
    );
    popup.currentState!.open();
    await tester.pumpAndSettle();
    expect(find.elText('popup text'), findsOneWidget);

    page.selectAll();
    await tester.pump();

    expect(page.text, 'page text');
  });
}
