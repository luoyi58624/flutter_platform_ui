import 'package:base_ui/base_ui.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const style = ElStyle(width: 100, height: 50, onFocus: ElStyle(bgColor: Color(0xffffffff)));

  Widget host(Widget child) => WidgetsApp(
    color: const Color(0xffffffff),
    builder: (_, _) => Stack(alignment: Alignment.center, children: [child]),
  );

  testWidgets('指针进入可请求内部焦点并保留落点，离开时释放焦点', (tester) async {
    late ElPointerEventDetails enter;
    late ElFocusEventDetails focus;
    await tester.pumpWidget(
      host(
        ElView(
          style: style,
          event: ElEvent(
            onPointerEnter: (e) {
              enter = e;
              e.requestFocus();
            },
            onFocus: (e) {
              expect(e.hasFocus, isTrue);
              expect(e.hasPrimaryFocus, isTrue);
              focus = e;
            },
            onPointerExit: (e) => e.unfocus(),
          ),
        ),
      ),
    );
    final mouse = await tester.createGesture(kind: PointerDeviceKind.mouse);
    addTearDown(mouse.removePointer);
    await mouse.addPointer(location: Offset.zero);
    final view = find.byType(ElView);
    const local = Offset(12, 17);
    final point = tester.getTopLeft(view) + local;
    await mouse.moveTo(point);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context, tester.element(view));
    expect(focus.focusReason, ElFocusReason.pointer);
    expect(focus.globalPosition, point);
    expect(focus.localPosition, local);
    expect(enter.hasFocus, isFalse);
    enter.unfocus();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.context, tester.element(view));
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context, isNot(tester.element(view)));
  });

  testWidgets('按键冒泡时读写当前接收者的焦点', (tester) async {
    final outer = FocusNode();
    addTearDown(outer.dispose);
    final states = <(bool, bool)>[];
    await tester.pumpWidget(
      host(
        ElView(
          focusNode: outer,
          event: ElEvent(
            onKeyDown: (e) {
              states.add((e.hasFocus, e.hasPrimaryFocus));
              e.requestFocus();
            },
          ),
          child: ElView(
            autofocus: true,
            style: style,
            event: ElEvent(onKeyDown: (e) => states.add((e.hasFocus, e.hasPrimaryFocus))),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.keyA);
    await tester.pump();
    expect(states, [(true, true), (true, false)]);
    expect(outer.hasPrimaryFocus, isTrue);
  });

  testWidgets('回调按焦点顺序前后移动并跳过禁用项', (tester) async {
    final moved = <bool>[];
    final event = ElEvent(
      onKeyDown: (e) {
        e.preventDefault();
        moved.add(e.logicalKey == LogicalKeyboardKey.arrowDown ? e.nextFocus() : e.previousFocus());
      },
    );
    await tester.pumpWidget(
      host(
        Column(
          children: [
            ElView(style: style, event: event, autofocus: true),
            ElView(style: style, event: event, disabled: true),
            ElView(style: style, event: event),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final views = find.byType(ElView);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context, tester.element(views.last));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context, tester.element(views.first));
    expect(moved, [true, true]);
  });

  testWidgets('无焦点节点的回调不会创建焦点或操作祖先', (tester) async {
    final parent = FocusNode();
    addTearDown(parent.dispose);
    var called = false;
    await tester.pumpWidget(
      host(
        Focus(
          focusNode: parent,
          autofocus: true,
          child: ElView(
            style: const ElStyle(width: 100, height: 50),
            event: ElEvent(
              onTap: (e) {
                called = true;
                expect(e.hasFocus, isFalse);
                expect(e.hasPrimaryFocus, isFalse);
                expect(e.nextFocus(), isFalse);
                expect(e.previousFocus(), isFalse);
                e.requestFocus();
                e.unfocus();
              },
            ),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    await tester.tap(find.byType(ElView));
    await tester.pumpAndSettle();
    expect(called, isTrue);
    expect(parent.hasPrimaryFocus, isTrue);
  });
}
