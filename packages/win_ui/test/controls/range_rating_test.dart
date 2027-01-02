import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../../../core_widgets/test/testing.dart' show RenderDivTestAccess;
import '../support/stage.dart';

void main() {
  testWidgets('单值滑块延迟提交：拖动取消不写回，松手只提交一次，键盘逐档提交', (t) async {
    final events = <double>[];
    final ends = <double>[];
    final model = ValueNotifier(50.0);
    addTearDown(model.dispose);
    await t.pumpWidget(
      WinStage.build(
        Slider<double>(modelValue: model, step: 5, commitOnEnd: true, onChanged: events.add, onChangeEnd: ends.add),
        fluent: true,
      ),
    );
    final center = t.getCenter(find.byType(Slider<double>));
    final cancelled = await t.startGesture(center, kind: .mouse);
    await cancelled.moveBy(const .new(-42, 0));
    await t.pump();
    await cancelled.cancel();
    await t.pumpAndSettle();
    expect(events, isEmpty);
    expect(ends, isEmpty);

    final drag = await t.startGesture(center, kind: .mouse);
    await drag.moveBy(const .new(32, 0));
    await t.pump();
    await drag.moveBy(const .new(30, 0));
    await t.pump();
    expect(events, isEmpty);
    await drag.up();
    await t.pumpAndSettle();
    final value = events.single;
    expect(value, greaterThan(50));
    expect(ends, [value]);
    await t.sendKeyEvent(.arrowLeft);
    await t.pumpAndSettle();
    expect(events, [value, value - 5]);
    expect(ends, events);
  });

  testWidgets('双游标独立方向键与 Tab，约束端点不穿越，切换 RTL 不丢焦点', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var values = <double>[20, 60];
    Widget frame({bool rtl = false}) => WinStage.build(
      StatefulBuilder(
        builder: (_, set) => Slider<List<double>>.range(
          disableSwap: true,
          focusNode: focus,
          value: values,
          step: 10,
          valueLabelDisplay: .off,
          onChanged: (v) => set(() => values = v),
        ),
      ),
      rtl: rtl,
    );
    await t.pumpWidget(frame());
    focus.requestFocus();
    await t.pumpAndSettle();
    await t.sendKeyEvent(.arrowRight);
    await t.pumpAndSettle();
    expect(values, [30, 60]);
    await t.pumpWidget(frame(rtl: true));
    expect(focus.hasPrimaryFocus, isTrue);
    await t.sendKeyEvent(.arrowLeft);
    await t.pumpAndSettle();
    expect(values, [40, 60]);
    await t.sendKeyEvent(.end);
    await t.pumpAndSettle();
    expect(values, [60, 60]);
    await t.sendKeyEvent(.tab);
    await t.pumpAndSettle();
    await t.sendKeyEvent(.arrowUp);
    await t.pumpAndSettle();
    expect(values, [60, 70]);
  });

  testWidgets('区间滑块延迟提交：移动只预览，松开才触发，禁用后无命令', (t) async {
    final events = <List<double>>[];
    final ends = <List<double>>[];
    Widget frame({bool disabled = false}) => WinStage.build(
      Slider<List<double>>.range(
        disableSwap: true,
        value: const [25, 75],
        commitOnEnd: true,
        step: 5,
        valueLabelDisplay: .off,
        disabled: disabled,
        onChanged: events.add,
        onChangeEnd: ends.add,
      ),
      fluent: true,
    );
    await t.pumpWidget(frame());
    final box = t.getRect(find.byType(Slider<List<double>>));
    final drag = await t.startGesture(box.centerLeft + Offset(box.width * .25 + 6, 0), kind: .mouse);
    await drag.moveBy(const .new(38, 0));
    await t.pump();
    expect(events, isEmpty);
    await drag.moveBy(const .new(17, 0));
    await t.pump();
    expect(events, isEmpty);
    await drag.up();
    await t.pumpAndSettle();
    expect(events.single.first, greaterThan(25));
    expect(events.single.last, 75);
    expect(ends, events);
    await t.pumpWidget(frame(disabled: true));
    await t.tapAt(box.centerRight - const Offset(3, 0));
    await t.pumpAndSettle();
    expect(events, hasLength(1));
  });

  testWidgets('半星预览只重绘，指针、键盘和辅助功能按同样步长提交，再次点击清空', (t) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    var value = 1.0;
    final calls = <double>[];
    await t.pumpWidget(
      WinStage.build(
        StatefulBuilder(
          builder: (_, set) => WinRatingControl(
            autofocus: true,
            focusNode: focus,
            allowHalf: true,
            value: value,
            onChanged: (v) => set(() {
              value = v;
              calls.add(v);
            }),
          ),
        ),
        width: 140,
      ),
    );
    await t.pumpAndSettle();
    final finder = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '评分');
    final node = t.renderObject<RenderDiv>(finder);
    final count = node.debugLayoutCount;
    final pointer = await t.createGesture(kind: .mouse);
    addTearDown(pointer.removePointer);
    await pointer.addPointer(location: .zero);
    final box = t.getRect(finder);
    final at = box.centerLeft + Offset(box.width * .44, 0);
    for (var i = 0; i < 5; i++) {
      await pointer.moveTo(at + Offset(i * 3, 0));
      await t.pump();
    }
    expect(node.debugLayoutCount, count);
    expect(calls, isEmpty);
    await t.tapAt(at);
    await t.pumpAndSettle();
    expect(value, 2.5);
    focus.requestFocus();
    await t.pumpAndSettle();
    await t.sendKeyEvent(.arrowRight);
    await t.pumpAndSettle();
    expect(value, 3);
    final sem = t.widget<Div>(finder).semantics!.properties;
    expect(sem.value, '3 星');
    expect(sem.decreasedValue, '2.5 星');
    sem.onDecrease!();
    await t.pumpAndSettle();
    await t.tapAt(at);
    await t.pumpAndSettle();
    expect(calls, [2.5, 3, 2.5, 0]);
  });

  testWidgets('旧读屏动作跟随新分数和步长，卸载后失效', (t) async {
    final calls = <double>[];
    Widget frame(double value) =>
        WinStage.build(WinRatingControl(value: value, allowHalf: value == 4, onChanged: calls.add));
    await t.pumpWidget(frame(1));
    final item = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.label == '评分');
    final increase = t.widget<Div>(item).semantics!.properties.onIncrease!;
    await t.pumpWidget(frame(4));
    increase();
    expect(calls, [4.5]);
    await t.pumpWidget(const SizedBox.shrink());
    increase();
    expect(calls, [4.5]);
  });

  testWidgets('压缩和镜像时末端命中按阅读方向，禁用后不提交', (t) async {
    final calls = <double>[];
    Widget frame(bool enabled) => WinStage.build(
      WinRatingControl(value: 3, onChanged: enabled ? calls.add : null, clearable: false),
      width: 67,
      rtl: true,
    );
    await t.pumpWidget(frame(true));
    final box = t.getRect(find.byType(WinRatingControl));
    await t.tapAt(box.centerRight - const Offset(1, 0));
    await t.tapAt(box.centerLeft + const Offset(1, 0));
    expect(calls, [1, 5]);
    await t.pumpWidget(frame(false));
    await t.tapAt(box.center);
    expect(calls, hasLength(2));
  });
}
