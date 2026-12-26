import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/widgets.dart' as flutter show Align;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  const home = SizedBox.expand(key: ValueKey('home'));

  Future<BuildContext> mount(WidgetTester tester, {VoidCallback? onTap, FocusNode? focusNode}) async {
    await tester.pumpWidget(
      ElTestApp(
        home: Directionality(
          textDirection: .rtl,
          child: Div(
            style: Style(vars: {#answer: 42}),
            event: Event(onTap: (_) => onTap?.call()),
            child: Focus(focusNode: focusNode, autofocus: true, child: home),
          ),
        ),
      ),
    );
    return tester.element(find.byWidget(home));
  }

  Widget panel(BuildContext context, NoticeController notice) => OverlayTransition(
    duration: Duration(milliseconds: 50),
    builder: (context, animation) => flutter.Align(
      child: FadeTransition(
        opacity: animation,
        child: Div(
          key: ValueKey(notice.group),
          style: Style(width: 100, height: 80, bgColor: Color(0xffffffff)),
        ),
      ),
    ),
  );

  testWidgets('捕获主题和 RTL，不抢焦点，面板外默认穿透，可完全忽略指针', (tester) async {
    var taps = 0;
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final context = await mount(tester, onTap: () => taps++, focusNode: focus);
    for (final pass in [false, true]) {
      final notice = Notice.show(context, duration: Duration.zero, ignorePointer: pass, builder: panel);
      await tester.pumpAndSettle();
      final marker = find.byKey(ValueKey<Object>(Notice));
      expect(focus.hasPrimaryFocus, isTrue);
      final child = tester.element(marker);
      expect(Div.of(child).getVar<int>(#answer), 42);
      expect(Directionality.of(child), TextDirection.rtl);
      await tester.tapAt(Offset(10, 10));
      expect(taps, pass ? 2 : 1);
      await tester.tapAt(tester.getCenter(marker));
      expect(taps, pass ? 3 : 1);
      final closing = notice.close();
      expect(notice.close(), same(closing));
      await tester.pumpAndSettle();
      await closing;
      expect(notice.isClosed, isTrue);
    }
  });

  testWidgets('计时从挂载开始，等待完整退场才完成 closed；零时长不自动关闭', (tester) async {
    final context = await mount(tester);
    final notice = Notice.show(context, duration: Duration(milliseconds: 100), builder: panel);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 99));
    expect(notice.isClosing, isFalse);
    await tester.pump(Duration(milliseconds: 1));
    expect(notice.isClosing, isTrue);
    expect(notice.isClosed, isFalse);
    await tester.pumpAndSettle();
    await notice.closed;
    expect(find.byKey(ValueKey<Object>(Notice)), findsNothing);
    final indefinite = Notice.show(context, duration: Duration.zero, builder: panel);
    await tester.pumpAndSettle();
    await tester.pump(Duration(days: 1));
    expect(indefinite.isClosed, isFalse);
    final closing = indefinite.close();
    await tester.pumpAndSettle();
    await closing;
  });

  testWidgets('只替换同分组，批量关闭尊重分组，挂载前关闭及重复关闭安全', (tester) async {
    final context = await mount(tester);
    final neverMounted = Notice.show(context, duration: Duration.zero, builder: panel);
    await neverMounted.close();
    final first = Notice.show(context, group: #a, duration: Duration.zero, builder: panel);
    final other = Notice.show(context, group: #b, duration: Duration.zero, builder: panel);
    await tester.pumpAndSettle();
    final next = Notice.show(context, group: #a, duration: Duration.zero, builder: panel);
    await tester.pumpAndSettle();
    expect(first.isClosed, isTrue);
    expect(other.isClosed, isFalse);
    expect(next.isClosed, isFalse);
    final a = Notice.closeAll(context, group: #a);
    await tester.pumpAndSettle();
    await a;
    expect(next.isClosed, isTrue);
    expect(other.isClosed, isFalse);
    final all = Notice.closeAll(context);
    await tester.pumpAndSettle();
    await all;
    expect(other.isClosed, isTrue);
    expect(tester.takeException(), isNull);
  });

  testWidgets('销毁整个 Overlay 自动取消长计时和动画，释放关闭等待', (tester) async {
    for (final exiting in [true, false]) {
      final context = await mount(tester);
      final notice = Notice.show(context, duration: Duration(days: 1), builder: panel);
      await tester.pump();
      final closing = exiting ? notice.close() : notice.closed;
      await tester.pumpWidget(SizedBox());
      await tester.pump();
      await closing;
      expect(notice.isClosed, isTrue);
      expect(tester.takeException(), isNull);
    }
  });

  testWidgets('退场中的旧通知立即暂停操作，不重复触发业务回调', (tester) async {
    final context = await mount(tester);
    var taps = 0;
    final notice = Notice.show(
      context,
      duration: Duration.zero,
      builder: (_, _) => OverlayTransition(
        duration: Duration(milliseconds: 100),
        builder: (_, animation) => Center(
          child: FadeTransition(
            opacity: animation,
            child: Button(style: Style(width: 100, height: 100), onTap: (_) => taps++, child: '操作'),
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final button = find.byType(Button);
    await tester.tap(button);
    expect(taps, 1);
    final closing = notice.close();
    await tester.pump();
    await tester.tapAt(tester.getCenter(button));
    expect(taps, 1);
    await tester.pumpAndSettle();
    await closing;
  });
}
