import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';
import 'support/div_test_api.dart';

void main() {
  testWidgets('纯禁用样式直接使用视图状态，不创建事件派发器', (tester) async {
    const key = ValueKey('disabled-style-only');
    Widget tree(bool disabled) => Directionality(
      textDirection: TextDirection.ltr,
      child: Div(
        key: key,
        disabled: disabled,
        selected: true,
        style: const Style(
          width: 100,
          height: 40,
          onSelected: Style(bgColor: Color(0xFF000000)),
          onDisabled: Style(bgColor: Color(0xFFFFFFFF)),
        ),
      ),
    );

    await tester.pumpWidget(tree(true));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    expect(render.committedResolvedStyle.box.bgColor, const Color(0xFFFFFFFF));
    expect(DivElement.from(render)!.selected, isTrue);
    expect(EventEngin.of(render), isNull);

    await tester.pumpWidget(tree(false));
    expect(tester.renderObject(find.byKey(key)), same(render));
    expect(render.committedResolvedStyle.box.bgColor, const Color(0xFF000000));
    expect(DivElement.from(render)!.selected, isTrue);
    expect(EventEngin.of(render), isNull);
  });

  testWidgets('移除事件配置不会解除视图禁用或退出禁用样式', (tester) async {
    const key = ValueKey('disabled-div');
    await tester.pumpWidget(
      const Directionality(
        textDirection: TextDirection.ltr,
        child: Div(
          key: key,
          disabled: true,
          event: Event(),
          style: Style(
            width: 100,
            height: 40,
            bgColor: Color(0xFF000000),
            onDisabled: Style(bgColor: Color(0xFFFFFFFF)),
          ),
        ),
      ),
    );
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    expect(DivElement.from(render)!.disabled, isTrue);
    expect(render.committedResolvedStyle.box.bgColor, const Color(0xFFFFFFFF));

    // 监听配置的生命周期不应改变调用方声明的视图状态。
    DivElement.from(render)!.setEventForTest(null);
    await tester.pump();
    expect(DivElement.from(render)!.disabled, isTrue);
    expect(render.committedResolvedStyle.box.bgColor, const Color(0xFFFFFFFF));
    expect(EventEngin.of(render), isNull);
  });

  testWidgets('复用同一事件对象切换禁用，取消旧按压且重新启用后可点击', (tester) async {
    const key = ValueKey('disabled-shared-event');
    var taps = 0, cancels = 0, longPresses = 0;
    final event = Event(onTap: (_) => taps++, onTapCancel: (_) => cancels++, onLongPress: (_) => longPresses++);
    Widget tree(bool disabled) => Directionality(
      textDirection: TextDirection.ltr,
      child: TestFrame(
        alignment: Alignment.topLeft,
        child: Div(key: key, disabled: disabled, event: event, style: const Style(width: 100, height: 40)),
      ),
    );

    await tester.pumpWidget(tree(false));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    final dispatcher = EventEngin.of(render)!;
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
    await tester.pumpWidget(tree(true));
    expect(dispatcher.event, same(event));
    expect(dispatcher.disabled, isTrue);
    expect(cancels, 1);

    // 再次启用不能让上一次按住的指针完成点击或迟到的长按。
    await tester.pumpWidget(tree(false));
    await tester.pump(const Duration(seconds: 1));
    await gesture.up();
    expect((taps, longPresses), (0, 0));
    await tester.tap(find.byKey(key));
    expect(taps, 1);
    expect(EventEngin.of(render), same(dispatcher));
  });

  testWidgets('同时禁用并替换事件时，由旧事件结清取消通知', (tester) async {
    const key = ValueKey('disabled-replace-event');
    var oldCancels = 0, newCancels = 0;
    final oldEvent = Event(onTap: (_) {}, onTapCancel: (_) => oldCancels++);
    final newEvent = Event(onTap: (_) {}, onTapCancel: (_) => newCancels++);
    Widget tree(bool disabled, Event event) => Directionality(
      textDirection: TextDirection.ltr,
      child: TestFrame(
        alignment: Alignment.topLeft,
        child: Div(key: key, disabled: disabled, event: event, style: const Style(width: 100, height: 40)),
      ),
    );

    await tester.pumpWidget(tree(false, oldEvent));
    final gesture = await tester.startGesture(tester.getCenter(find.byKey(key)));
    await tester.pumpWidget(tree(true, newEvent));
    await gesture.up();
    expect((oldCancels, newCancels), (1, 0));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    expect(EventEngin.of(render)?.event, same(newEvent));
    expect(EventEngin.of(render)!.disabled, isTrue);
  });
}
