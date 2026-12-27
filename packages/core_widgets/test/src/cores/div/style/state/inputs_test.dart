import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:flutter/rendering.dart';
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import '../../support/div_test_api.dart';

void main() {
  const red = Color(0xffff0000), green = Color(0xff00ff00), blue = Color(0xff0000ff);
  const plain = Style(width: 80, height: 20);
  const feedback = Style(
    width: 80,
    height: 20,
    onTap: .new(bgColor: green),
    onHover: .new(bgColor: red),
  );
  tearDown(BenchmarkProbe.reset);

  test('手工声明盒挂载前多次写入只求一次，换父和离树清除旧传播边', () {
    final owners = List.generate(3, (_) => PipelineOwner());
    final first = RenderDiv(style: const .new(color: red));
    final second = RenderDiv(style: const .new(color: blue));
    owners[0].rootNode = first;
    owners[1].rootNode = second;
    BenchmarkProbe.reset();
    final child = RenderDiv()
      ..style = plain
      ..style = const .new(width: 120)
      ..setDark(true)
      ..setStyleParent(first);
    expect(BenchmarkProbe.cascadeTickCount, 0);
    for (var i = 0; i < 20; i++) {
      BenchmarkProbe.reset();
      owners[2].rootNode = child;
      expect(BenchmarkProbe.cascadeTickCount, 1);
      expect(child.committedResolvedStyle.textStyle.color, red);
      expect(first.resourcesForTest.logicalChildren, 1);
      child.setStyleParent(second);
      expect(first.resourcesForTest.logicalChildren, 0);
      expect(second.resourcesForTest.logicalChildren, 1);
      expect(child.committedResolvedStyle.textStyle.color, blue);
      first.style = const .new(color: green);
      expect(child.committedResolvedStyle.textStyle.color, blue);
      expect(BenchmarkProbe.cascadeTickCount, 3);
      owners[2].rootNode = null;
      expect(second.resourcesForTest.logicalChildren, 0);
      second.style = const .new(color: green);
      second.style = const .new(color: blue);
      first.style = const .new(color: red);
      expect(BenchmarkProbe.cascadeTickCount, 6);
      child.setStyleParent(first);
    }
    for (final owner in owners) {
      owner.rootNode = null;
      owner.dispose();
    }
    child.dispose();
    first.dispose();
    second.dispose();
  });

  testWidgets('只通知状态读者，不执行无关级联；禁用清按压，不恢复旧悬停', (tester) async {
    await tester.pumpWidget(const Div(style: plain));
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    final calls = <bool>[];
    box.stateSource.addListener(() => calls.add(box.internalStateHas(.pressed)), states: const {.pressed});
    BenchmarkProbe.reset();
    box.setHover(true);
    box.setFocus(true, focusVisible: true);
    box.setTap(true);
    box.disabled = true;
    box.setHover(true);
    box.setTap(true);
    box.disabled = false;
    box.setFocus(false);
    expect(calls, [true, false]);
    expect(box.internalStateHas(.hovered), isFalse);
    expect(box.internalStateHas(.pressed), isFalse);
    expect(box.internalStateHas(.focusWithin), isFalse);
    expect(BenchmarkProbe.cascadeTickCount, 0);
    expect(BenchmarkProbe.animDriverInstantiateCount, 0);
  });

  testWidgets('同一时间戳的两次 build 按新读取面收缩，重新读取后恢复', (tester) async {
    Widget tree(bool tap) => Div(
      child: Builder(
        builder: (context) {
          final state = Div.of(context);
          tap ? state.hasTap : state.isSelected;
          return const SizedBox.expand();
        },
      ),
    );
    await tester.pumpWidget(tree(true));
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    expect(box.eventInput, isNotNull);
    await tester.pumpWidget(tree(false));
    expect(box.eventInput, isNull);
    await tester.pumpWidget(tree(true));
    expect(box.eventInput, isNotNull);
  });

  testWidgets('父级、声明、明暗与受控位一批提交；无效声明不动旧输入', (tester) async {
    await tester.pumpWidget(
      const Row(
        textDirection: .ltr,
        children: [
          Div(style: Style(color: red)),
          Div(style: plain),
        ],
      ),
    );
    final parent = tester.renderObject<RenderDiv>(find.byType(Div).first);
    final box = tester.renderObject<RenderDiv>(find.byType(Div).last);
    final results = <Color?>[];
    box.stateSource.addListener(() => results.add(box.committedResolvedStyle.box.bgColor), states: const {.selected});
    void update(Style next, {bool enabled = false}) {
      box.updateWidgetConfiguration(
        styleParent: enabled ? null : parent,
        style: next,
        event: null,
        semantics: null,
        disabled: !enabled,
        selected: !enabled,
        environmentStates: enabled ? 0 : 1 << DivState.dark.index,
        themeSwitch: null,
      );
    }

    BenchmarkProbe.reset();
    const declaration = Style(
      onSelected: .new(
        onDark: .new(onDisabled: .new(bgColor: green)),
      ),
    );
    update(declaration);
    expect(BenchmarkProbe.cascadeTickCount, 1);
    expect(box.committedResolvedStyle.textStyle.color, red);
    expect(results, [green]);
    expect(box.eventInput, isNull);
    const invalid = Style(onTap: .new(options: .new(pixelSnap: true)));
    expect(() => update(invalid, enabled: true), throwsArgumentError);
    expect(() => box.style = invalid, throwsArgumentError);
    expect(box.internalStyleParent, same(parent));
    expect(box.style, same(declaration));
    expect(box.disabled, isTrue);
    expect(box.eventInput, isNull);
    expect(BenchmarkProbe.cascadeTickCount, 1);
    update(plain, enabled: true);
    expect(results, [green, null]);
    expect(BenchmarkProbe.cascadeTickCount, 2);
  });

  testWidgets('先提交再通知；监听者重入只提交最后一份声明，不递归发布', (tester) async {
    await tester.pumpWidget(const Div(style: feedback));
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    final observed = <Color?>[];
    var notifying = false;
    box.stateSource.addListener(() {
      expect(notifying, isFalse);
      notifying = true;
      observed.add(box.committedResolvedStyle.box.bgColor);
      if (box.internalStateHas(.hovered)) {
        box.style = const .new(bgColor: blue);
        box.style = const .new(bgColor: green);
        box.setHover(false);
      }
      notifying = false;
    }, states: const {.hovered});
    BenchmarkProbe.reset();
    box.setHover(true);
    expect(observed, [red, green]);
    expect(BenchmarkProbe.cascadeTickCount, 2);
  });

  testWidgets('焦点位同步：自身取得主焦点包含 within，焦点转给子级时仅保留 within', (tester) async {
    await tester.pumpWidget(
      const Div(
        style: Style(
          onFocusWithin: .new(bgColor: red),
          onFocus: .new(bgColor: green),
          onFocusVisible: .new(bgColor: blue),
        ),
      ),
    );
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    BenchmarkProbe.reset();
    box.setFocus(true, focusVisible: true);
    box.setFocusWithin(false);
    expect(box.internalStateHas(.focusWithin), isTrue);
    expect(box.committedResolvedStyle.box.bgColor, blue);
    box.setFocus(false, focusVisible: true, focusWithin: true);
    expect(box.internalStateHas(.focusVisible), isFalse);
    expect(box.committedResolvedStyle.box.bgColor, red);
    box.setFocusWithin(false);
    expect(box.committedResolvedStyle.box.bgColor, isNull);
    expect(BenchmarkProbe.cascadeTickCount, 3);
  });

  testWidgets('撤销反馈不取消业务指针；重新接线只恢复仍可见的真实按压，闭包采用最新值', (tester) async {
    var taps = 0;
    Widget tree(Style style, int count) => Div(
      style: style,
      event: .new(onTap: (_) => taps += count),
    );
    await tester.pumpWidget(tree(feedback, 1));
    final box = tester.renderObject<RenderDiv>(find.byType(Div));
    final entry = box.eventInput;
    final gesture = await tester.startGesture(const .new(20, 10), kind: .mouse);
    expect(box.internalStateHas(.pressed), isTrue);
    await tester.pumpWidget(tree(plain, 2));
    expect(box.eventInput, same(entry));
    expect(box.internalStateHas(.pressed), isFalse);
    expect(entry!.pressVisible, isTrue);
    await tester.pumpWidget(tree(feedback, 3));
    expect(box.internalStateHas(.pressed), isTrue);
    expect(box.committedResolvedStyle.box.bgColor, green);
    await gesture.up();
    expect(box.internalStateHas(.pressed), isFalse);
    expect(taps, 3);
  });

  testWidgets('禁用由旧事件取消，取消回调的更新胜过被打断的外层配置', (tester) async {
    final calls = <String>[];
    late RenderDiv box;
    void configure(Style style, Event? event, {bool disabled = false}) {
      box.updateWidgetConfiguration(
        styleParent: null,
        style: style,
        event: event,
        disabled: disabled,
        selected: true,
        semantics: null,
        environmentStates: 0,
        themeSwitch: null,
      );
    }

    final replacement = Event(onTap: (_) => calls.add('replacement'));
    await tester.pumpWidget(
      Div(
        style: feedback,
        event: .new(
          onTap: (_) => calls.add('stale'),
          onTapCancel: (_) {
            calls.add('cancel');
            configure(const .new(bgColor: blue), replacement);
          },
        ),
      ),
    );
    box = tester.renderObject<RenderDiv>(find.byType(Div));
    final gesture = await tester.startGesture(const .new(20, 10), kind: .mouse);
    BenchmarkProbe.reset();
    configure(plain, .new(onTapCancel: (_) => calls.add('wrong')), disabled: true);
    await gesture.up();
    expect(calls, ['cancel']);
    expect(box.event, same(replacement));
    expect(box.disabled, isFalse);
    expect(box.internalStateHas(.selected), isTrue);
    expect(box.committedResolvedStyle.box.bgColor, blue);
    expect(BenchmarkProbe.cascadeTickCount, 1);
    await tester.tapAt(const .new(20, 10));
    expect(calls, ['cancel', 'replacement']);
  });
}
