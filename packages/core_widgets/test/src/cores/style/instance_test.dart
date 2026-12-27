import 'package:core_widgets/cores.dart' show StyleEngin;
import 'package:core_widgets/style.dart' show ResolvedStyle, Style;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const red = Color(0xffff0000), green = Color(0xff00ff00), blue = Color(0xff0000ff);
  const rule = Style(
    width: 40,
    height: '50%',
    onSelected: .new(width: 'auto', bgColor: green),
    onDisabled: .new(bgColor: red),
    onHover: .new(vars: {#hover: true}),
    onTap: .new(vars: {#press: true}),
    onFocus: .new(vars: {#focus: true}),
    onFocusVisible: .new(vars: {#visible: true}),
    onFocusWithin: .new(vars: {#within: true}),
  );

  testWidgets('七项输入的 128 种组合：增量和一次求值一致，互斥状态按事实消解', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final engine = StyleEngin(context, rule);
    for (var i = 0; i < 128; i++) {
      final selected = i & 1 != 0, disabled = i & 2 != 0;
      final hover = i & 4 != 0, press = i & 8 != 0;
      final focus = i & 16 != 0, within = i & 32 != 0, visible = i & 64 != 0;
      engine.setStates(
        selected: selected,
        disabled: disabled,
        hovered: hover,
        pressed: press,
        focused: focus,
        focusWithin: within,
        focusVisible: visible,
      );
      final value = StyleEngin.resolveWith(
        rule,
        brightness: .light,
        breakpointWidth: 600,
        selected: selected,
        disabled: disabled,
        hovered: hover,
        pressed: press,
        focused: focus,
        focusWithin: within,
        focusVisible: visible,
      );
      expect(engine.value, value, reason: 'inputs=$i');
      expect(value.box.width == null, selected);
      expect(
        value.box.bgColor,
        disabled
            ? red
            : selected
            ? green
            : null,
      );
      expect(value.inheritedVars.map, {
        if (!disabled && hover) #hover: true,
        if (!disabled && press) #press: true,
        if (focus) #focus: true,
        if (focus && visible) #visible: true,
        if (focus || within) #within: true,
      });
    }
  });

  testWidgets('初值同步可读；批量提交不会发布中间值，解绑不影响计算', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final engine = StyleEngin(context, rule, selected: true, disabled: true);
    final initial = engine.value;
    expect(initial, StyleEngin.resolve(context, rule, selected: true, disabled: true));
    expect(initial.box.width, isNull);
    expect(initial.box.height?.percentPart, 50);
    expect(initial.box.bgColor, red);
    final changes = <ResolvedStyle>[];
    engine.onChanged = (value) {
      expect(engine.value, same(value));
      changes.add(value);
    };
    engine.selected = true;
    engine.setStates(hovered: true, pressed: true);
    expect(engine.value, same(initial));
    expect(changes, isEmpty);
    engine.disabled = false;
    expect(changes.single.box.bgColor, green);
    expect(engine.value.inheritedVars.map, isEmpty);
    engine.setStates(selected: false, hovered: true, pressed: true);
    expect(changes, hasLength(2));
    expect(engine.value.box.width?.pxPart, 40);
    expect(engine.value.inheritedVars.map, {#hover: true, #press: true});
    engine.setStates(selected: true, disabled: true, pressed: true, hovered: true);
    expect(changes, hasLength(3));
    expect(engine.value, initial);
    engine.onChanged = null;
    engine.disabled = false;
    expect(changes, hasLength(3));
    expect(engine.selected, isTrue);
    expect(engine.value, changes.first);
  });

  testWidgets('自身焦点和子树焦点独立；失焦再聚焦不复活焦点指示', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final engine = StyleEngin(tester.element(find.byType(SizedBox)), rule, focused: true, focusVisible: true);
    expect(engine.value.inheritedVars.map, {#focus: true, #visible: true, #within: true});
    engine.setStates(focused: false);
    expect(engine.value.inheritedVars.map, isEmpty);
    engine.setStates(focusVisible: true);
    engine.setStates(focused: true);
    expect(engine.value.inheritedVars.map, {#focus: true, #within: true});
    final before = engine.value;
    engine.setStates(focusWithin: true);
    expect(engine.value, same(before));
    engine.setStates(focused: false);
    expect(engine.value.inheritedVars.map, {#within: true});
    engine.setStates(focusWithin: false);
    expect(engine.value.inheritedVars.map, isEmpty);
  });

  testWidgets('父输出直接接入子实例。只继承可传递字段，可随时断开或替换', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final parent = StyleEngin(
      context,
      const .new(
        color: red,
        width: 90,
        onSelected: .new(color: blue),
      ),
    );
    final child = StyleEngin(context, null, parent: parent.value);
    final changes = <ResolvedStyle>[];
    parent.onChanged = (value) => child.parent = value;
    child.onChanged = changes.add;
    expect(child.value.currentColor, red);
    expect(child.value.box.width, isNull);
    parent.selected = true;
    expect(child.parent, same(parent.value));
    expect(changes.single.currentColor, blue);
    final previous = child.value;
    child.parent = .new(
      textStyle: parent.value.textStyle,
      box: const .new(width: .pixels(180)),
    );
    expect(child.parent!.box.width?.pxPart, 180);
    expect(child.value, same(previous));
    child.parent = null;
    expect(child.value, ResolvedStyle.initial);
    child.update(context, rule, parent: parent.value, selected: true);
    expect(child.value.currentColor, blue);
    expect(child.value.box.bgColor, green);
    child.update(context, null);
    expect(child.parent, isNull);
    expect(child.selected, isTrue);
    expect(child.value, ResolvedStyle.initial);
    expect(changes, hasLength(4));
    parent.onChanged = null;
    child.onChanged = null;
  });

  testWidgets('回调重入只提交最新一组声明、父级与反馈，等值回写终止', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    const parent = ResolvedStyle(textStyle: .new(color: blue));
    final engine = StyleEngin(context, rule, parent: parent);
    final values = <ResolvedStyle>[];
    var notifying = false;
    engine.onChanged = (value) {
      expect(notifying, isFalse);
      notifying = true;
      values.add(value);
      if (values.length == 1) {
        engine.update(context, const .new(width: 100, onHover: .new(height: 20)), parent: parent);
        engine.parent = null;
        engine.selected = false;
        engine.setStates(hovered: true);
        expect(engine.value, same(value));
      } else {
        engine.setStates(hovered: false);
        engine.setStates(hovered: true);
      }
      notifying = false;
    };
    engine.selected = true;
    expect(values, hasLength(2));
    expect(values.first.box.bgColor, green);
    expect(engine.value, same(values.last));
    expect(engine.value.box.width?.pxPart, 100);
    expect(engine.value.box.height?.pxPart, 20);
    expect(engine.value.currentColor, ResolvedStyle.initial.currentColor);
    expect(engine.selected, isFalse);
    expect(engine.parent, isNull);
  });

  testWidgets('无效更新原子回退；回调抛错保留已发布值、放弃未提交修改并解除通知锁', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final engine = StyleEngin(context, rule);
    final before = engine.value;
    expect(
      () => engine.update(
        context,
        const .new(onHover: .new(options: .new(pixelSnap: true))),
        parent: const .new(textAlign: .right),
        disabled: true,
      ),
      throwsArgumentError,
    );
    expect(engine.parent, isNull);
    expect(engine.disabled, isFalse);
    expect(engine.value, same(before));
    engine.onChanged = (value) {
      engine.disabled = true;
      throw StateError('stop');
    };
    expect(() => engine.selected = true, throwsStateError);
    expect(engine.selected, isTrue);
    expect(engine.disabled, isFalse);
    expect(engine.value.box.bgColor, green);
    final changes = <ResolvedStyle>[];
    engine.onChanged = changes.add;
    engine.disabled = true;
    expect(changes.single.box.bgColor, red);
  });

  testWidgets('脱离原 Element 后仍可用原环境接收交互，切换声明时以新 context 为准', (tester) async {
    await tester.pumpWidget(
      const MediaQuery(
        data: .new(size: .new(320, 480), platformBrightness: .dark),
        child: SizedBox(),
      ),
    );
    final context = tester.element(find.byType(SizedBox));
    const style = Style(
      onSelected: .new(
        onDark: .new(sm: .new(color: blue)),
      ),
    );
    final engine = StyleEngin(context, null);
    engine.selected = true;
    engine.update(context, style);
    expect(engine.value.currentColor, blue);
    await tester.pumpWidget(const SizedBox());
    expect(context.mounted, isFalse);
    engine.selected = false;
    expect(engine.value.currentColor, ResolvedStyle.initial.currentColor);
    engine.selected = true;
    expect(engine.value.currentColor, blue);
    final next = tester.element(find.byType(SizedBox));
    engine.update(next, style);
    expect(engine.value, StyleEngin.resolve(next, style, selected: true));
    expect(engine.value.currentColor, ResolvedStyle.initial.currentColor);
  });
}
