import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/foundation.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const style = Style(width: 100, height: 50, onFocus: Style(bgColor: Color(0xffffffff)));

  Widget host(Widget child) => WidgetsApp(
    color: const Color(0xffffffff),
    builder: (_, _) => Stack(alignment: Alignment.center, children: [child]),
  );

  testWidgets('按下聚焦使用同一命中点，百分比宽度不再参与坐标计算', (tester) async {
    final key = GlobalKey();
    final local = <Offset>[];
    await tester.pumpWidget(
      host(
        Div(
          style: const .new(width: 220, height: 100, padding: .all(10), alignment: .topLeft),
          event: .new(onFocus: (e) => local.add(e.localPosition)),
          child: Div(
            key: key,
            style: const .new(
              width: '50%',
              height: 60,
              padding: .all(5),
              onFocus: .new(bgColor: .new(0xff112233)),
            ),
            event: .new(onFocus: (e) => local.add(e.localPosition)),
          ),
        ),
      ),
    );
    final child = find.byKey(key);
    expect(tester.getSize(child).width, 100);
    await tester.tapAt(tester.getTopLeft(child) + const Offset(17, 24));
    await tester.pump();
    expect(local, [const Offset(12, 19), const Offset(17, 24)]);
  });

  testWidgets('指针进入可请求内部焦点并保留落点，离开时释放焦点', (tester) async {
    late PointerEventDetails enter;
    late FocusEventDetails focus;
    await tester.pumpWidget(
      host(
        Div(
          style: style,
          event: Event(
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
    final divFinder = find.byType(Div);
    const local = Offset(12, 17);
    final point = tester.getTopLeft(divFinder) + local;
    await mouse.moveTo(point);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context, tester.element(divFinder));
    expect(focus.focusReason, FocusReason.pointer);
    expect(focus.globalPosition, point);
    expect(focus.localPosition, local);
    expect(enter.hasFocus, isFalse);
    enter.unfocus();
    await tester.pump();
    expect(FocusManager.instance.primaryFocus?.context, tester.element(divFinder));
    await mouse.moveTo(Offset.zero);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context, isNot(tester.element(divFinder)));
  });

  testWidgets('按键冒泡时读写当前接收者的焦点', (tester) async {
    final outer = FocusNode();
    addTearDown(outer.dispose);
    final states = <(bool, bool)>[];
    await tester.pumpWidget(
      host(
        Div(
          focusNode: outer,
          event: Event(
            onKeyDown: (e) {
              states.add((e.hasFocus, e.hasPrimaryFocus));
              e.requestFocus();
            },
          ),
          child: Div(
            autofocus: true,
            style: style,
            event: Event(onKeyDown: (e) => states.add((e.hasFocus, e.hasPrimaryFocus))),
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
    final event = Event(
      onKeyDown: (e) {
        e.preventDefault();
        moved.add(e.logicalKey == LogicalKeyboardKey.arrowDown ? e.nextFocus() : e.previousFocus());
      },
    );
    await tester.pumpWidget(
      host(
        Column(
          children: [
            Div(style: style, event: event, autofocus: true),
            Div(style: style, event: event, disabled: true),
            Div(style: style, event: event),
          ],
        ),
      ),
    );
    await tester.pumpAndSettle();
    final divFinder = find.byType(Div);
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context, tester.element(divFinder.last));
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowUp);
    await tester.pumpAndSettle();
    expect(FocusManager.instance.primaryFocus?.context, tester.element(divFinder.first));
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
          child: Div(
            style: const Style(width: 100, height: 50),
            event: Event(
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
    await tester.tap(find.byType(Div));
    await tester.pumpAndSettle();
    expect(called, isTrue);
    expect(parent.hasPrimaryFocus, isTrue);
  });
}
