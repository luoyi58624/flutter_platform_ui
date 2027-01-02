import 'dart:async';

import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/el_test_app.dart';

void main() {
  final control = find.byType(Switch);
  const style = Style(width: 42, height: 24, minHeight: 0);
  Widget scene({required Widget home}) => App(child: ElTestApp(home: home));

  testWidgets('默认开关在 RTL 下从右向左打开，显式自绘时不叠加轨道', (tester) async {
    Widget page(Switch item) => Directionality(
      textDirection: .rtl,
      child: Center(
        child: Div(style: const Components().style, child: item),
      ),
    );
    await tester.pumpWidget(page(const .new()));
    final thumb = find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == const Color(0xffffffff));
    final center = tester.getCenter(control).dx;
    expect(tester.getCenter(thumb).dx, greaterThan(center));
    await tester.tap(control);
    await tester.pumpAndSettle();
    expect(tester.getCenter(thumb).dx, lessThan(center));
    await tester.pumpWidget(page(.new(style: style, builder: (_, _) => const SizedBox.shrink())));
    expect(thumb, findsNothing);
    expect(tester.getSize(control), const Size(42, 24));
  });

  testWidgets('标签行统一切换，仅指示器承担横拖并按自身宽度测量；标题横滑留给父级', (tester) async {
    const marker = Key('handle');
    final calls = <bool>[];
    final measured = <Size>[];
    final previews = <double?>[];
    var pages = 0;
    await tester.pumpWidget(
      scene(
        home: Center(
          child: Div(
            event: Event(onHorizontalDragUpdate: (_) => pages++),
            child: Switch(
              style: const Style(width: 240),
              onChanged: calls.add,
              drag: (
                extent: (size) {
                  measured.add(size);
                  return size.width - 16;
                },
                preview: previews.add,
              ),
              builder: (_, _) => const SizedBox(key: marker, width: 48, height: 48),
              labelBuilder: (indicator) => Row(
                children: [
                  const Expanded(
                    child: Div(key: Key('label'), child: '通知'),
                  ),
                  indicator,
                ],
              ),
            ),
          ),
        ),
      ),
    );
    final text = find.byKey(const Key('label'));
    final handle = find.byKey(marker);
    await tester.tapAt(tester.getCenter(text));
    await tester.pump();
    expect(calls, [true]);
    await tester.dragFrom(tester.getCenter(text), const Offset(60, 0));
    await tester.pump();
    expect(pages, greaterThan(0));
    expect(measured, isEmpty);
    expect(calls, [true]);
    final fromLabel = pages;
    final drag = await tester.startGesture(tester.getCenter(handle));
    await drag.moveBy(const Offset(-22, 0));
    await tester.pump();
    expect(measured, [const Size(48, 48)]);
    expect(previews.last, closeTo(10 / 32, .001));
    await drag.moveBy(const Offset(-16, 0));
    await drag.up();
    await tester.pump();
    expect(pages, fromLabel);
    expect(previews.last, isNull);
    expect(calls, [true, false]);
    await tester.tapAt(tester.getCenter(handle));
    await tester.pump();
    expect(calls, [true, false, true]);
  });

  testWidgets('不传 onChanged：默认开关自行切换，固定 value 不变，modelValue 自动双向同步', (tester) async {
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    Future<void> show(Switch item) => tester.pumpWidget(scene(home: Center(child: item)));
    bool selected() => tester.state<SwitchState>(control).value;
    await show(const .new());
    expect(selected(), isFalse);
    await tester.tap(control);
    await tester.pumpAndSettle();
    expect(selected(), isTrue);

    await show(const .new(value: true));
    await tester.tap(control);
    await tester.pumpAndSettle();
    expect(selected(), isTrue);

    await show(.new(modelValue: model));
    expect(selected(), isFalse);
    await tester.tap(control);
    await tester.pumpAndSettle();
    expect(model.value, isTrue);
    expect(selected(), isTrue);
    model.value = false;
    await tester.pumpAndSettle();
    expect(selected(), isFalse);
  });

  testWidgets('受控开关只发请求，同步和异步操作都等待父级回传', (tester) async {
    final requests = <bool>[];
    final pending = Completer<void>();
    Widget page(bool value) => scene(
      home: Center(
        child: Switch(
          value: value,
          onChanged: (next) {
            requests.add(next);
            if (requests.length == 2) return pending.future;
          },
        ),
      ),
    );
    bool selected() => tester.state<SwitchState>(control).value;
    await tester.pumpWidget(page(false));
    await tester.tap(control);
    await tester.pump();
    expect(selected(), isFalse);
    await tester.tap(control);
    await tester.pump();
    expect(tester.state<SwitchState>(control).loading, isTrue);
    pending.complete();
    await tester.pumpAndSettle();
    expect(selected(), isFalse);
    expect(requests, [true, true]);
    await tester.pumpWidget(page(true));
    expect(selected(), isTrue);
    expect(requests, [true, true]);
    await tester.tap(control);
    expect(requests.last, isFalse);
    expect(selected(), isTrue);
  });

  testWidgets('异步切换保留焦点，只提交一次，等待时不响应重复点击和空格', (tester) async {
    final model = ValueNotifier(false);
    final focus = FocusNode();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    final pending = Completer<void>();
    final calls = <bool>[];
    late (bool, bool) state;
    RenderDiv decorated() => tester.renderObject<RenderDiv>(control);
    await tester.pumpWidget(
      scene(
        home: Center(
          child: Switch(
            modelValue: model,
            focusNode: focus,
            style: style,
            onChanged: (next) {
              calls.add(next);
              return pending.future;
            },
            builder: (context, loading) {
              state = (Div.of(context).isSelected, loading);
              return const SizedBox.shrink();
            },
          ),
        ),
      ),
    );
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(state, (false, true));
    expect(decorated().semantics!.properties.enabled, isFalse);
    expect(decorated().semantics!.properties.onTap, isNull);
    expect(model.value, isFalse);
    expect(focus.hasPrimaryFocus, isTrue);
    await tester.tap(control);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    expect(calls, [true]);
    pending.complete();
    await tester.pumpAndSettle();
    expect(model.value, isTrue);
    expect(state, (true, false));
    expect(decorated().semantics!.properties.enabled, isTrue);
    final oldTap = decorated().semantics!.properties.onTap!;
    await tester.pumpWidget(const SizedBox.shrink());
    oldTap();
    expect(calls, [true]);
  });

  testWidgets('请求失败保留原值，切换模型后丢弃旧请求', (tester) async {
    final first = ValueNotifier(false), second = ValueNotifier(false);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    var pending = Completer<void>();
    Widget host(ValueNotifier<bool> model) => scene(
      home: Center(
        child: Switch(style: style, modelValue: model, onChanged: (_) => pending.future),
      ),
    );
    await tester.pumpWidget(host(first));
    await tester.tap(control);
    pending.completeError(StateError('保存失败'));
    await tester.pump();
    expect(tester.takeException(), isA<StateError>());
    expect(first.value, isFalse);
    pending = Completer<void>();
    await tester.tap(control);
    await tester.pumpWidget(host(second));
    pending.complete();
    await tester.pumpAndSettle();
    expect([first.value, second.value], [false, false]);
  });

  testWidgets('表单接管开关，读屏切换写入字段，重置不触发回调', (tester) async {
    final model = <String, dynamic>{'sync': true};
    final calls = <bool>[];
    await tester.pumpWidget(
      scene(
        home: Form(
          model: model,
          child: FormItem(
            prop: 'sync',
            child: Switch(style: style, onChanged: calls.add),
          ),
        ),
      ),
    );
    final render = tester.renderObject<RenderDiv>(control);
    expect(render.semantics!.properties.toggled, isTrue);
    render.semantics!.properties.onTap!();
    await tester.pump();
    expect(model['sync'], isFalse);
    tester.state<FormState>(find.byType(Form)).reset();
    await tester.pump();
    expect(render.semantics!.properties.toggled, isTrue);
    expect(calls, [false]);
  });

  testWidgets('表单重置即使值没变也取消确认与拖动，旧请求不能覆盖新提交', (tester) async {
    final data = <String, dynamic>{'sync': false};
    final old = Completer<void>(), fresh = Completer<void>();
    var requests = 0;
    final positions = <double?>[];
    await tester.pumpWidget(
      scene(
        home: Form(
          model: data,
          child: FormItem(
            prop: 'sync',
            child: Center(
              child: Switch(
                style: style,
                drag: (extent: (_) => 32, preview: positions.add),
                onChanged: (_) => ++requests == 1 ? old.future : fresh.future,
              ),
            ),
          ),
        ),
      ),
    );
    final form = tester.state<FormState>(find.byType(Form));
    final item = tester.renderObject<RenderDiv>(control);
    await tester.tap(control);
    await tester.pump();
    expect(item.semantics!.properties.enabled, isFalse);
    form.reset();
    await tester.pump();
    expect(item.semantics!.properties.enabled, isTrue);
    final gesture = await tester.startGesture(tester.getCenter(control));
    await gesture.moveBy(const Offset(24, 0));
    await tester.pump();
    expect(positions.last, .75);
    form.reset();
    await tester.pump();
    expect(positions.last, isNull);
    await gesture.up();
    expect(requests, 1);
    await tester.tap(control);
    await tester.pump();
    expect(requests, 2);
    old.complete();
    await tester.pump();
    expect(data['sync'], isFalse);
    expect(item.semantics!.properties.enabled, isFalse);
    fresh.complete();
    await tester.pumpAndSettle();
    expect(data['sync'], isTrue);
  });

  testWidgets('换绑后不等待旧请求，旧请求完成也不能解除新请求的忙碌状态', (tester) async {
    final first = ValueNotifier(false), second = ValueNotifier(false);
    addTearDown(first.dispose);
    addTearDown(second.dispose);
    final old = Completer<void>(), fresh = Completer<void>();
    var calls = 0;
    Widget host(ValueNotifier<bool> model, Future<void> result) => scene(
      home: Center(
        child: Switch(
          style: style,
          modelValue: model,
          onChanged: (_) {
            calls++;
            return result;
          },
        ),
      ),
    );
    await tester.pumpWidget(host(first, old.future));
    await tester.tap(control);
    await tester.pump();
    await tester.pumpWidget(host(second, fresh.future));
    await tester.tap(control);
    await tester.pump();
    expect(calls, 2);
    old.complete();
    await tester.pump();
    expect(first.value, isFalse);
    expect(tester.renderObject<RenderDiv>(control).semantics!.properties.enabled, isFalse);
    await tester.tap(control);
    expect(calls, 2);
    fresh.complete();
    await tester.pumpAndSettle();
    expect(second.value, isTrue);
    expect(tester.renderObject<RenderDiv>(control).semantics!.properties.enabled, isTrue);
  });

  for (final rtl in [false, true]) {
    testWidgets('短行程触摸横拖在中点前即可预览，刚好一半不切换，越过才提交 rtl=$rtl', (tester) async {
      final changes = <bool>[];
      final positions = <double?>[];
      await tester.pumpWidget(
        scene(
          home: Directionality(
            textDirection: rtl ? .rtl : .ltr,
            child: Center(
              child: Switch(style: style, drag: (extent: (_) => 14, preview: positions.add), onChanged: changes.add),
            ),
          ),
        ),
      );
      final sign = rtl ? -1.0 : 1.0;
      for (final delta in [6.0, 7.0, 8.0]) {
        final gesture = await tester.startGesture(tester.getCenter(control));
        await gesture.moveBy(Offset(delta * sign, 0));
        expect(positions.last, closeTo(delta / 14, .001));
        expect(changes, isEmpty);
        await gesture.up();
        await tester.pump();
        expect(positions.last, isNull);
        expect(changes, delta > 7 ? [true] : <bool>[]);
      }
    });

    testWidgets('水平拖动仅预览，越过中点释放提交一次，取消不提交 rtl=$rtl', (tester) async {
      final model = ValueNotifier(false);
      addTearDown(model.dispose);
      final changes = <bool>[];
      final positions = <double?>[];
      var builds = 0;
      final measured = <Size>[];
      await tester.pumpWidget(
        scene(
          home: Directionality(
            textDirection: rtl ? .rtl : .ltr,
            child: Center(
              child: Switch(
                modelValue: model,
                style: style,
                drag: (
                  extent: (size) {
                    measured.add(size);
                    return 32;
                  },
                  preview: positions.add,
                ),
                onChanged: changes.add,
                builder: (_, _) {
                  builds++;
                  return const SizedBox.shrink();
                },
              ),
            ),
          ),
        ),
      );
      final origin = tester.getCenter(control);
      final sign = rtl ? -1.0 : 1.0;
      final first = await tester.startGesture(origin);
      await first.moveBy(Offset(sign * 21, 0));
      await tester.pump();
      expect(positions.last, closeTo(21 / 32, .001));
      final count = builds;
      await first.moveBy(Offset(sign * 5, 0));
      await tester.pump();
      expect(positions.last, closeTo(26 / 32, .001));
      expect(builds, count);
      expect(measured, [tester.getSize(control)]);
      expect(model.value, isFalse);
      expect(changes, isEmpty);
      await first.cancel();
      await tester.pump();
      expect(positions.last, isNull);
      expect(model.value, isFalse);
      final second = await tester.startGesture(origin);
      await second.moveBy(Offset(sign * 26, 0));
      await second.moveBy(Offset(sign * -15, 0));
      await second.up();
      await tester.pump();
      expect(changes, isEmpty);
      final third = await tester.startGesture(origin);
      await third.moveBy(Offset(sign * 32, 0));
      await third.up();
      await tester.pump();
      expect(changes, [true]);
      expect(model.value, isTrue);
      expect(positions.last, isNull);
    });
  }

  testWidgets('纵向滚动不归开关；切换为禁用时终止水平预览，迟到的释放不能写入', (tester) async {
    final positions = <double?>[];
    final calls = <bool>[];
    final scroll = GlobalKey<ScrollState>();
    Widget host(bool disabled) => scene(
      home: Scroll(
        key: scroll,
        children: [
          Center(
            child: Switch(
              disabled: disabled,
              style: style,
              drag: (extent: (_) => 32, preview: positions.add),
              onChanged: calls.add,
            ),
          ),
          const SizedBox(height: 1500),
        ],
      ),
    );
    await tester.pumpWidget(host(false));
    final pointer = await tester.startGesture(tester.getCenter(control));
    await pointer.moveBy(const Offset(24, 0));
    await tester.pump();
    expect(positions.last, .75);
    await tester.pumpWidget(host(true));
    expect(positions.last, isNull);
    await pointer.up();
    await tester.pumpWidget(host(false));
    positions.clear();
    await tester.drag(control, const Offset(0, -125));
    await tester.pumpAndSettle();
    expect(scroll.currentState!.offset, greaterThan(0));
    expect(positions, isEmpty);
    expect(calls, isEmpty);
  });

  testWidgets('拖动中第二指按下即撤回预览，任意松手顺序都不多次提交', (tester) async {
    for (final releaseFirst in [true, false]) {
      final preview = <double?>[];
      final changes = <bool>[];
      await tester.pumpWidget(
        scene(
          home: Center(
            child: Switch(
              key: ValueKey(releaseFirst),
              style: style,
              onChanged: changes.add,
              drag: (extent: (_) => 32, preview: preview.add),
            ),
          ),
        ),
      );
      final center = tester.getCenter(control);
      final first = await tester.startGesture(center);
      await first.moveBy(const Offset(22, 0));
      await tester.pump();
      expect(preview.last, greaterThan(.5));
      final second = await tester.startGesture(center);
      await tester.pump();
      expect(preview.last, isNull);
      await (releaseFirst ? first : second).up();
      await (releaseFirst ? second : first).up();
      await tester.pumpAndSettle();
      expect(changes, isEmpty);
      await tester.tap(control);
      await tester.pumpAndSettle();
      expect(changes, [true]);
    }
  });
}
