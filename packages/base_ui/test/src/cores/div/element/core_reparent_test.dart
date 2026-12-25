import 'package:core_widgets/core_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../../support/ui.dart' show Preview, PreviewController;
import '../support/reparent.dart';

Finder _text(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);

void main() {
  testWidgets('View 连续重挂到新级联祖先后颜色、点击和键盘焦点均更新', (tester) async {
    final move = GlobalKey<ReparentHarnessState>();
    final button = GlobalKey();
    final focus = FocusNode();
    var taps = 0;
    final semantics = tester.ensureSemantics();
    await tester.pumpWidget(
      lifecycleHost(
        ReparentHarness(
          key: move,
          wrap: (generation, child) => Div(
            style: Style(color: generation.isEven ? Color(0xff123456) : Color(0xffabcdef)),
            child: child,
          ),
          child: Div(
            key: button,
            focusNode: focus,
            event: Event(
              onTap: (_) => taps++,
              onKeyDown: (event) {
                if (event.logicalKey != LogicalKeyboardKey.enter) return;
                taps++;
                event.preventDefault();
              },
            ),
            semantics: Semantics(container: true, mergeDescendants: true, button: true, onTap: () => taps++),
            child: '搬迁按钮',
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final render = tester.renderObject<RenderDiv>(find.byKey(button));
    for (var i = 1; i <= 3; i++) {
      await reparent(tester, move);
      expect(tester.renderObject(find.byKey(button)), same(render));
      expect(render.committedResolvedStyle.inheritedText.color, i.isEven ? Color(0xff123456) : Color(0xffabcdef));
      await tester.tap(find.byKey(button));
      await tester.pump();
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pump();
      expect(taps, i * 2);
      expect(focus.hasFocus, isTrue);
      expect(tester.getSemantics(find.byKey(button)).label, '搬迁按钮');
    }
    await tester.pumpWidget(Div());
    focus.dispose();
    semantics.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('PageView 重挂保留页位置并继续响应程序切换和真实拖拽', (tester) async {
    final move = GlobalKey<ReparentHarnessState>();
    final controller = PageController(initialPage: 1);
    await tester.pumpWidget(
      lifecycleHost(
        ReparentHarness(
          key: move,
          child: PageView(
            controller: controller,
            children: [for (var i = 0; i < 3; i++) Div(child: 'page-$i')],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    final state = tester.state(find.byType(PageView));
    for (var i = 0; i < 3; i++) {
      await reparent(tester, move);
      expect(tester.state(find.byType(PageView)), same(state));
      expect(controller.page, 1);
      controller.jumpToPage(2);
      await tester.pumpAndSettle();
      expect(tester.getRect(_text('page-2')).center.dx, closeTo(400, .1));
      await tester.drag(find.byType(PageView), Offset(600, 0));
      await tester.pumpAndSettle();
      expect(controller.page, 1);
      expect(tester.getRect(_text('page-1')).center.dx, closeTo(400, .1));
    }
    await tester.pumpWidget(Div());
    controller.dispose();
    expect(tester.takeException(), isNull);
  });

  testWidgets('PageView 动画中重挂后 Future 能结束且仍可反向切页', (tester) async {
    final move = GlobalKey<ReparentHarnessState>();
    final controller = PageController();
    await tester.pumpWidget(
      lifecycleHost(
        ReparentHarness(
          key: move,
          child: PageView(
            controller: controller,
            children: [for (var i = 0; i < 3; i++) Div(child: 'page-$i')],
          ),
        ),
      ),
    );
    await tester.pumpAndSettle();
    var done = false;
    controller.animateToPage(2, duration: Duration(milliseconds: 300), curve: Curves.easeOut).then((_) => done = true);
    await tester.pump();
    await tester.pump(Duration(milliseconds: 40));
    await reparent(tester, move);
    await tester.pumpAndSettle();
    expect(done, isTrue);
    final back = controller.animateToPage(0, duration: Duration(milliseconds: 300), curve: Curves.easeOut);
    await tester.pumpAndSettle();
    await back;
    expect(controller.page, 0);
    expect(tester.getRect(_text('page-0')).center.dx, closeTo(400, .1));
    await tester.pumpWidget(Div());
    controller.dispose();
  });

  testWidgets('Preview 重挂保留缩放与平移，还原动画和点击命中继续使用相同 RenderObject', (tester) async {
    final move = GlobalKey<ReparentHarnessState>();
    final content = GlobalKey();
    final controller = PreviewController();
    var taps = 0;
    await tester.pumpWidget(
      lifecycleHost(
        ReparentHarness(
          key: move,
          child: Preview(
            controller: controller,
            itemCount: 1,
            doubleTapScale: 2,
            onPressed: () => taps++,
            itemBuilder: (_, _) => Div(key: content, child: 'preview'),
          ),
        ),
      ),
    );

    Future<void> zoomAndPan() async {
      final center = tester.getCenter(find.byType(Preview));
      await tester.tapAt(center);
      await tester.pump(Duration(milliseconds: 50));
      await tester.tapAt(center);
      await tester.pumpAndSettle();
      expect(controller.scale, 2);
      final gesture = await tester.startGesture(center);
      await gesture.moveBy(Offset(40, 20), timeStamp: Duration(milliseconds: 16));
      await gesture.moveBy(Offset(20, 20), timeStamp: Duration(milliseconds: 32));
      await gesture.moveBy(Offset.zero, timeStamp: Duration(milliseconds: 400));
      await gesture.up(timeStamp: Duration(milliseconds: 416));
      await tester.pumpAndSettle();
      expect(controller.translation, isNot(Offset.zero));
    }

    await zoomAndPan();
    final render = tester.renderObject<RenderBox>(find.byKey(content));
    for (var i = 0; i < 3; i++) {
      final translation = controller.translation;
      await reparent(tester, move);
      expect(controller.scale, 2);
      expect(controller.translation, translation);
      expect(tester.renderObject(find.byKey(content)), same(render));
      await tester.tapAt(Offset(400, 300));
      await tester.pump(Duration(milliseconds: 400));
      await tester.pumpAndSettle();
      expect(taps, i + 1);
      controller.resetTransform();
      await tester.pumpAndSettle();
      expect(controller.scale, 1);
      expect(controller.translation, Offset.zero);
      await zoomAndPan();
    }
    await tester.pumpWidget(Div());
    controller.dispose();
    expect(tester.takeException(), isNull);
  });
}
