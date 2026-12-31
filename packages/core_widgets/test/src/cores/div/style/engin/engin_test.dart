import 'package:core_widgets/cores.dart' show BreakpointData, BreakpointProvider, StyleEngin, ThemeModeProvider;
import 'package:core_widgets/style.dart' show Dimension, ResolvedStyle, Style;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';

import 'bit_mask.dart' as bit_mask;
import 'inherited_vars.dart' as inherited_vars;
import 'instance.dart' as instance;
import 'slider.dart' as slider;
import 'spec.dart' as spec;

void main() {
  group('bit_mask', bit_mask.main);
  group('inherited_vars', inherited_vars.main);
  group('instance', instance.main);
  group('slider', slider.main);
  group('spec', spec.main);

  const red = Color(0xffff0000), green = Color(0xff00ff00), blue = Color(0xff0000ff);
  const width = 600.0;

  test('显式入口不需要 Widget，也不把断点宽度当成布局尺寸', () {
    const declaration = Style(
      width: 100,
      height: '50%',
      onHover: .new(width: 'auto'),
      onSelected: .new(height: Dimension.calc(3, 25)),
    );
    ResolvedStyle resolve({bool hover = false, bool selected = false}) => StyleEngin.resolveWith(
      declaration,
      brightness: .light,
      breakpointWidth: width,
      hovered: hover,
      selected: selected,
    );
    expect(resolve().box.width, const Dimension.pixels(100));
    expect(resolve().box.height, const Dimension.percent(50));
    expect(resolve(hover: true).box.width, isNull);
    expect(resolve(selected: true).box.height, const Dimension.calc(3, 25));
    expect(resolve(selected: true).box.width, const Dimension.pixels(100));
    for (final invalid in [-1.0, double.nan, double.infinity]) {
      expect(
        () => StyleEngin.resolveWith(declaration, brightness: .light, breakpointWidth: invalid),
        throwsArgumentError,
      );
    }
  });

  test('根、父快照和同一份声明相互独立；局部项不自动下传', () {
    const declaration = Style(
      width: 200,
      color: red,
      bgColor: green,
      vars: {#x: 42},
      textOptions: .new(locale: .new('zh')),
    );
    final parent = StyleEngin.resolveWith(declaration, brightness: .dark, breakpointWidth: width);
    const child = Style(
      onDark: .new(color: blue),
      onSelected: .new(vars: {#x: 43}),
    );
    ResolvedStyle resolve(ResolvedStyle? source, Brightness mode, {bool selected = false}) =>
        StyleEngin.resolveWith(child, brightness: mode, breakpointWidth: width, parent: source, selected: selected);
    final empty = StyleEngin.resolveWith(null, brightness: .light, breakpointWidth: width, parent: parent);
    expect(empty.textStyle, same(parent.textStyle));
    expect(empty.vars, same(parent.vars));
    expect(empty.local, isNull);
    expect(empty.box.width, isNull);
    expect(empty.box.bgColor, isNull);
    expect(resolve(parent, .light).currentColor, red);
    expect(resolve(null, .light).currentColor, ResolvedStyle.initial.currentColor);
    expect(resolve(parent, .dark).currentColor, blue);
    expect(resolve(parent, .light, selected: true).vars[#x], 43);
    expect(resolve(parent, .light).vars[#x], 42);
  });

  test('冲突的按压、悬停与焦点先归一；多层路径按层覆盖，重复声明按路径求值', () {
    const common = Style(color: red);
    const rule = Style(
      onHover: .new(vars: {#hover: true}, onTap: common),
      onTap: .new(vars: {#press: true}),
      onFocusWithin: .new(vars: {#within: true}),
      onFocus: .new(vars: {#focus: true}),
      onFocusVisible: .new(vars: {#visible: true}),
      onSelected: .new(
        color: green,
        onHover: .new(color: green),
      ),
      onDark: .new(color: blue, onTap: common),
      onDisabled: .new(
        color: green,
        onSelected: .new(color: blue),
      ),
    );
    final active = StyleEngin.resolveWith(
      rule,
      brightness: .dark,
      breakpointWidth: width,
      hovered: true,
      pressed: true,
      selected: true,
      focused: true,
      focusVisible: true,
    );
    expect(active.vars, {#hover: true, #press: true, #within: true, #focus: true, #visible: true});
    expect(active.currentColor, red);
    final disabled = StyleEngin.resolveWith(
      rule,
      brightness: .dark,
      breakpointWidth: width,
      hovered: true,
      pressed: true,
      disabled: true,
      selected: true,
      focusWithin: true,
      focusVisible: true,
    );
    expect(disabled.currentColor, blue);
    expect(disabled.vars, {#within: true});
    expect(Style.hasFocusStyle(rule), isTrue);
    expect(Style.hasFocusStyle(const .new(onFocusWithin: .new(color: red))), isFalse);
  });

  test('校验未命中的分支、共享节点和深度上界', () {
    ResolvedStyle resolve(Style style) => StyleEngin.resolveWith(style, brightness: .light, breakpointWidth: width);
    const local = Style(textOptions: .new(locale: .new('zh')));
    resolve(local);
    expect(() => resolve(const .new(onDark: .new(onSelection: local))), throwsArgumentError);
    Style value = const .new(color: green);
    for (var i = 1; i < 8; i++) {
      value = .new(onHover: value);
    }
    expect(resolve(value).currentColor, ResolvedStyle.initial.currentColor);
    expect(() => resolve(.new(onSelected: value)), throwsArgumentError);
  });

  testWidgets('context 仅读取声明过的环境；无需求时无需 MediaQuery，缺少所需环境明确报错', (tester) async {
    final box = Builder(
      builder: (context) {
        expect(StyleEngin.resolve(context, const .new(color: green)).currentColor, green);
        expect(() => StyleEngin.resolve(context, const .new(onDark: .new(color: red))), throwsFlutterError);
        expect(() => StyleEngin.resolve(context, const .new(sm: .new(color: red))), throwsFlutterError);
        return View(view: tester.view, child: const SizedBox());
      },
    );
    await tester.pumpWidget(box, wrapWithView: false);
  });

  testWidgets('同一声明在容器断点和主题切换时按需重算；显式与 context 结果一致', (tester) async {
    const thresholds = BreakpointData(xs: 200, sm: 400, md: 600, lg: 800, xl: 1000);
    const rule = Style(
      sm: .new(vars: {#sm: true}),
      md: .new(vars: {#md: true}),
      onSelected: .new(onDark: .new(color: blue)),
    );
    final values = <ResolvedStyle>[];
    StyleEngin? engine;
    final notifications = <ResolvedStyle>[];
    var idle = 0;
    final reader = Column(
      children: [
        Builder(
          builder: (context) {
            values.add(StyleEngin.resolve(context, rule, selected: true));
            if (engine == null) {
              engine = .new(context, rule, selected: true)..onChanged = notifications.add;
            } else {
              engine!.update(context, rule);
            }
            expect(engine!.value, values.last);
            expect(
              rule.resolveEnvironment(context, selected: true).color,
              values.last.currentColor == blue ? blue : null,
            );
            return const SizedBox();
          },
        ),
        Builder(
          builder: (context) {
            idle++;
            StyleEngin.resolve(context, const .new(color: green));
            return const SizedBox();
          },
        ),
      ],
    );
    Widget tree(double w, Brightness mode) => Directionality(
      textDirection: .ltr,
      child: ThemeModeProvider(
        data: .new(brightness: mode),
        child: Align(
          child: SizedBox(
            width: w,
            child: BreakpointProvider.container(data: thresholds, child: reader),
          ),
        ),
      ),
    );
    for (final (w, brightness, count) in [
      (400.0, Brightness.light, 1),
      (350.0, Brightness.light, 1),
      (500.0, Brightness.light, 2),
      (500.0, Brightness.dark, 3),
      (610.0, Brightness.dark, 4),
    ]) {
      await tester.pumpWidget(tree(w, brightness));
      expect(values, hasLength(count));
      expect(notifications, values.skip(1));
      expect(
        values.last,
        StyleEngin.resolveWith(
          rule,
          brightness: brightness,
          breakpointWidth: w,
          breakpoints: thresholds,
          selected: true,
        ),
      );
      expect(idle, 1);
    }
  });
}
