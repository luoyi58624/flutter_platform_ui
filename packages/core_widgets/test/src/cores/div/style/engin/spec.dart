import 'package:core_widgets/cores.dart' show StyleEngin;
import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:core_widgets/src/styles/style/style.dart' show DivState;
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' show Color, TextAlign;
import 'package:flutter/widgets.dart' show SizedBox;
import 'package:flutter_test/flutter_test.dart';

/// 构造参数没有变体，但派生声明可以通过 getter 提供。
class _HoverStyle extends Style {
  const _HoverStyle();

  @override
  Style get onHover => const .new(width: 40);
}

void main() {
  const ink = Color(0xff123456);
  const other = Color(0xff654321);
  setUp(BenchmarkProbe.reset);
  tearDown(BenchmarkProbe.reset);

  testWidgets('实例跳过无关状态与父级局部变化，换声明合并已有事实并且只计算一次', (tester) async {
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    BenchmarkProbe.reset();
    final engine = StyleEngin(context, const .new(width: 10));
    final values = <ResolvedStyle>[];
    engine.onChanged = values.add;
    for (var i = 0; i < 100; i++) {
      engine.setStates(selected: i.isOdd, focused: i.isOdd, pressed: i.isOdd);
      engine.parent = .new(box: .new(width: .pixels(i.toDouble())));
    }
    expect(BenchmarkProbe.cascadeTickCount, 1);
    expect(values, isEmpty);
    expect(engine.selected, isTrue);
    const rule = Style(
      width: 10,
      onFocusWithin: .new(height: 8),
      onSelected: .new(onTap: .new(bgColor: ink)),
      onDisabled: .new(width: 12),
    );
    engine.update(context, rule);
    expect(BenchmarkProbe.cascadeTickCount, 2);
    expect(values.single.box.bgColor, ink);
    expect(values.single.box.height?.pxPart, 8);
    engine.update(context, rule);
    engine.setStates(selected: true, focusWithin: true);
    expect(BenchmarkProbe.cascadeTickCount, 2);
    engine.setStates(selected: false, focused: false, disabled: true);
    expect(BenchmarkProbe.cascadeTickCount, 3);
    expect(values, hasLength(2));
    expect(values.last.box.bgColor, isNull);
    expect(values.last.box.height?.pxPart, 8);
    expect(values.last.box.width?.pxPart, 12);
    final last = engine.value;
    engine.setStates(selected: true);
    expect(BenchmarkProbe.cascadeTickCount, 4);
    expect(engine.value, same(last));
    expect(values, hasLength(2));
  });

  ResolvedStyle resolve(Style? style, {ResolvedStyle? parent, bool active = false}) => StyleEngin.resolveWith(
    style,
    brightness: active ? .dark : .light,
    breakpointWidth: active ? 1200 : 320,
    hovered: active,
    parent: parent,
  );

  test('派生样式的动态变体不能走静态声明的直接求值路径', () {
    const style = _HoverStyle();
    expect(resolve(style).box.width, isNull);
    expect(resolve(style, active: true).box.width?.pxPart, 40);
    expect(resolve(style).box.width, isNull);
  });

  test('13 位原始输入的全部组合：同层按约定优先级覆盖，不按枚举索引排序', () {
    // 在宿主消解 disabled/press 等互斥条件之前，单独锁定级联本身的顺序。
    const priority = <DivState>[
      .xs,
      .sm,
      .md,
      .lg,
      .xl,
      .hovered,
      .pressed,
      .focusWithin,
      .focused,
      .focusVisible,
      .selected,
      .dark,
      .disabled,
    ];
    const rules = Style(
      width: 0,
      xs: .new(width: 1),
      sm: .new(width: 2),
      md: .new(width: 3),
      lg: .new(width: 4),
      xl: .new(width: 5),
      onHover: .new(width: 6),
      onTap: .new(width: 7),
      onFocusWithin: .new(width: 8),
      onFocus: .new(width: 9),
      onFocusVisible: .new(width: 10),
      onSelected: .new(width: 11),
      onDark: .new(width: 12),
      onDisabled: .new(width: 13),
    );
    expect(priority, unorderedEquals(DivState.values));
    for (var bits = 0; bits < 1 << priority.length; bits++) {
      var expected = 0;
      for (var i = 0; i < priority.length; i++) {
        if ((bits & (1 << priority[i].index)) != 0) expected = i + 1;
      }
      final result = StyleEngin.evaluate(style: rules, parent: null, state: bits);
      expect(result.box.width?.pxPart, expected, reason: 'bits=$bits');
    }
  });

  test('显式空样式和缺省样式共享初值，但继承与局部配置不会被当作空', () {
    final results = List.generate(100, (_) => resolve(.new()));
    expect(BenchmarkProbe.builderBuildCount, 0);
    expect(results, everyElement(same(ResolvedStyle.initial)));
    final empty = Style();
    expect(resolve(empty), same(ResolvedStyle.initial));
    expect(resolve(empty, parent: const .new(textAlign: .right)).textAlign, TextAlign.right);
    expect(
      resolve(
        empty,
        parent: const .new(box: .new(width: .pixels(48))),
      ),
      same(ResolvedStyle.initial),
    );
    expect(resolve(const .new(options: .new(pixelSnap: true))).options?.pixelSnap, isTrue);
    expect(resolve(const .new(textOptions: .new())).textOptions, const TextOptions());
    expect(resolve(const .new(userSelect: .none)).userSelect, UserSelect.none);
    expect(resolve(const .new(onSelection: .new(color: ink))).selectionColor, ink);
    expect(resolve(const .new(vars: {#x: 3})).vars, {#x: 3});
    expect(resolve(null), same(ResolvedStyle.initial));
  });

  test('100 份不同宽高和底色直接投影，其他盒属性、变体清空和相对长度仍按原规则', () {
    for (var i = 0; i < 100; i++) {
      final style = Style(width: i + 1, height: '50%', bgColor: i.isEven ? ink : null);
      final value = resolve(style);
      expect(value.box.width?.pxPart, i + 1);
      expect(value.box.height?.resolve(80), 40);
      expect(value.box.bgColor, style.bgColor);
      final next = resolve(style);
      expect(next, value);
      expect(next, isNot(same(value)));
      expect(next.box, isNot(same(value.box)));
    }
    final invalid = resolve(const .new(width: -10, height: '-5%', bgColor: ink));
    expect(invalid.box.width, isNull);
    expect(invalid.box.height, isNull);
    expect(invalid.box.bgColor, ink);
    expect(BenchmarkProbe.builderBuildCount, 0);
    expect(BenchmarkProbe.boxBufferCount, 0);
    expect(BenchmarkProbe.declarationListCount, 0);
    const mixed = Style(width: 24, height: 'auto', widthFactor: 2, bgColor: ink, opacity: .5);
    final box = resolve(mixed).box;
    expect(box.width?.pxPart, 24);
    expect(box.height, isNull);
    expect(box.widthFactor, 2);
    expect(box.bgColor, ink);
    expect(box.opacity, .5);
    expect(BenchmarkProbe.builderBuildCount, 1);
    expect(BenchmarkProbe.boxBufferCount, 1);
    const active = Style(height: 20, onHover: mixed);
    expect(resolve(active, active: true).box, box);
  });

  test('静态声明直接求值不建表，成为变体时才按声明身份保留字段', () {
    final styles = List<Style>.generate(
      100,
      (i) => .new(width: 48 + i, height: 8, bgColor: i.isOdd ? ink : other, maxLines: 1),
    );
    for (final (i, style) in styles.indexed) {
      final value = resolve(style);
      expect(value.box.width?.pxPart, 48 + i);
      expect(value.box.height?.pxPart, 8);
      expect(value.box.bgColor, i.isOdd ? ink : other);
      expect(value.maxLines, 1);
      expect(resolve(style), value);
    }
    expect(BenchmarkProbe.builderBuildCount, 200);
    expect(BenchmarkProbe.declarationListCount, 0);

    final rule = Style(width: 4, height: 9, opacity: 0.5, onHover: styles.first);
    expect(resolve(rule).box.width?.pxPart, 4);
    expect(BenchmarkProbe.declarationListCount, 1);
    final sample = resolve(rule, active: true);
    expect(sample.box.width?.pxPart, 48);
    expect(sample.box.opacity, 0.5);
    expect(sample.box.bgColor, other);
    expect(BenchmarkProbe.declarationListCount, 2);
    final child = resolve(styles.first, parent: const .new(textAlign: .center));
    expect(child.textAlign, TextAlign.center);
    expect(child.box, resolve(styles.first).box);
    expect(resolve(rule, active: true), sample);
    expect(BenchmarkProbe.declarationListCount, 2);
  });

  test('空声明先被当成变体或继承父值，再单独解析仍复用初始快照', () {
    final usedByParent = Style();
    final child = resolve(usedByParent, parent: const .new(textAlign: .right));
    expect(child.textAlign, TextAlign.right);
    final variant = Style();
    expect(resolve(Style(width: 3, onHover: variant), active: true).box.width?.pxPart, 3);
    final builds = BenchmarkProbe.builderBuildCount;
    expect(resolve(usedByParent), same(ResolvedStyle.initial));
    expect(resolve(variant), same(ResolvedStyle.initial));
    expect(BenchmarkProbe.builderBuildCount, builds);
  });

  test('带局部选项的同一声明只提取一次字段，每次独立求值都重新构建结果', () {
    const style = Style(width: 48, height: 8, bgColor: ink, options: .new(pixelSnap: true));
    final first = resolve(style);
    expect(first.box.width, const Dimension.pixels(48));
    expect(first.box.bgColor, ink);
    expect(first.options?.pixelSnap, isTrue);
    final second = resolve(style, active: true);
    expect(second, first);
    expect(second, isNot(same(first)));
    expect(second.box, isNot(same(first.box)));
    expect(BenchmarkProbe.declarationListCount, 1);
    expect(BenchmarkProbe.builderBuildCount, 2);
    expect(resolve(null, parent: first), same(ResolvedStyle.initial));
    expect(resolve(style, parent: first), first);
    expect(BenchmarkProbe.declarationListCount, 1);
    expect(BenchmarkProbe.builderBuildCount, 3);
  });

  test('同一个声明穿过不同父文字、对齐、图标和变量，不捕获父快照', () {
    final style = Style(width: '50%');
    const a = ResolvedStyle(textStyle: .new(color: other));
    final local = resolve(style, parent: a);
    expect(local.textStyle, same(a.textStyle));
    final root = resolve(style);
    expect(root.textStyle, same(ResolvedStyle.initialTextStyle));
    expect(resolve(style, parent: a).textStyle.color, other);
    expect(resolve(style, parent: const .new(textAlign: .right)).textAlign, isNotNull);
    expect(
      resolve(
        style,
        parent: const .new(inheritedBox: .new(iconColor: ink)),
      ).inheritedBox.iconColor,
      ink,
    );
    const parent = ResolvedStyle(vars: {#x: 1});
    final child = resolve(style, parent: parent);
    expect(child.vars, same(parent.vars));
    expect(child.box.width, const Dimension.percent(50));
    expect(resolve(style).vars, same(ResolvedStyle.initial.vars));
    expect(resolve(style), root);

    // 等值旧变量表允许就地稳定化，但不能借此跨树保留旧引用。
    final previous = ResolvedStyle(vars: {}).vars;
    final update = StyleEngin.evaluate(style: style, parent: null, state: 0, previousVars: previous);
    expect(update.vars, same(previous));
    expect(resolve(style).vars, isNot(same(previous)));
  });

  test('同一声明跨 100 个非默认父级只共享字段表，按各自父值构建结果和本地盒', () {
    final style = Style(width: '50%', height: 8, bgColor: ink, fontSize: 12, maxLines: 1);
    final boxes = Set<ResolvedBox>.identity();
    for (var i = 0; i < 100; i++) {
      final parent = ResolvedStyle(
        textStyle: .new(color: i.isEven ? ink : other),
        inheritedBox: .new(iconSize: i.toDouble()),
        vars: {#index: i},
      );
      final result = resolve(style, parent: parent);
      expect(result.currentColor, parent.currentColor);
      expect(result.textStyle.fontSize, 12);
      expect(result.maxLines, 1);
      expect(result.inheritedBox, same(parent.inheritedBox));
      expect(result.vars, same(parent.vars));
      boxes.add(result.box);
      expect(result.box.width?.resolve(80), 40);
      expect(result.box.height?.pxPart, 8);
    }
    expect(boxes, hasLength(100));
    expect(BenchmarkProbe.declarationListCount, 1);
    final root = resolve(style);
    expect(boxes.contains(root.box), isFalse);
    expect(root.box, boxes.first);
    expect(root.vars, same(ResolvedStyle.initial.vars));
    expect(root.box.width?.percentPart, 50);
    expect(resolve(style), root);
  });

  test('直接求值过的基础声明作为变体，只覆盖它声明的字段，auto 仍能撤销宽度', () {
    final hover = Style(width: 'auto', bgColor: ink);
    final base = Style(width: 25, height: 16, onHover: hover);
    expect(resolve(hover).box.width, isNull);
    final result = resolve(base, active: true);
    expect(result.box.width, isNull);
    expect(result.box.height?.pxPart, 16);
    expect(result.box.bgColor, ink);
    expect(resolve(base).box.width?.pxPart, 25);
    expect(resolve(hover).box.height, isNull);
  });

  test('有状态和局部变量不复用默认结果，选区跟着条件独立变化', () {
    const style = Style(
      height: 8,
      onSelection: .new(color: ink),
      onDark: .new(height: 12, onSelection: .new(color: other)),
    );
    final day = resolve(style);
    final dark = resolve(style, active: true);
    expect((day.box.height?.pxPart, day.selectionColor), (8, ink));
    expect((dark.box.height?.pxPart, dark.selectionColor), (12, other));
    expect(resolve(style), day);
    final vars = Style(vars: const {#x: 3});
    expect(resolve(vars).vars[#x], 3);
    expect(resolve(vars).vars[#x], 3);
    expect(BenchmarkProbe.builderBuildCount, 5);
  });
}
