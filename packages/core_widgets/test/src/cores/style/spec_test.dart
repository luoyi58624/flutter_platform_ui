import 'package:core_widgets/cores.dart' show StyleEngin;
import 'package:core_widgets/src/cores/style/inherited_vars.dart';
import 'package:core_widgets/src/cores/style/spec.dart';
import 'package:core_widgets/src/foundation/benchmark_probe.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/painting.dart' show Color, TextStyle;
import 'package:flutter_test/flutter_test.dart';

void main() {
  const ink = Color(0xff123456);
  const other = Color(0xff654321);
  setUp(BenchmarkProbe.reset);
  tearDown(BenchmarkProbe.reset);

  ResolvedStyle resolve(Style? style, {ResolvedStyle? parent, bool active = false}) => StyleEngin.resolveWith(
    style,
    brightness: active ? .dark : .light,
    breakpointWidth: active ? 1200 : 320,
    hovered: active,
    parent: parent,
  );

  test('同一静态声明挂载 100 次，只构建一次。等值不同身份不全局驻留', () {
    Style fresh() => Style(width: 48, height: 8, bgColor: ink, options: const .new(pixelSnap: true));
    final style = fresh();
    final first = resolve(style);
    expect(first.box.width, const Dimension.pixels(48));
    expect(first.box.bgColor, ink);
    expect(first.options?.pixelSnap, isTrue);
    for (var i = 1; i < 100; i++) {
      expect(resolve(style, active: i.isEven), same(first));
    }
    expect(BenchmarkProbe.cascadeTickCount, 100);
    expect(BenchmarkProbe.builderBuildCount, 1);
    final second = resolve(fresh());
    expect(second, first);
    expect(second, isNot(same(first)));
    expect(BenchmarkProbe.builderBuildCount, 2);
    expect(resolve(null, parent: first), same(ResolvedStyle.initial));
    expect(resolve(style, parent: first), same(first));
    expect(BenchmarkProbe.builderBuildCount, 2);
  });

  test('同一个声明穿过不同父文字、对齐、图标和变量，不捕获父快照', () {
    final style = Style(width: '50%');
    const a = ResolvedStyle(textStyle: TextStyle(color: other));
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
    const vars = InheritedVars({#x: 1});
    final child = resolve(style, parent: const .new(inheritedVars: vars));
    expect(child.inheritedVars, same(vars));
    expect(child.box.width, const Dimension.percent(50));
    expect(resolve(style).inheritedVars, same(InheritedVars.empty));
    expect(resolve(style), same(root));

    // 等值旧变量表允许就地稳定化，但不能借此跨树保留旧引用。
    final previous = InheritedVars();
    final update = StyleSpec.resolve(style: style, parent: null, state: 0, previousVars: previous);
    expect(update.inheritedVars, same(previous));
    expect(resolve(style).inheritedVars, isNot(same(previous)));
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
    expect(resolve(vars).inheritedVars.map[#x], 3);
    expect(resolve(vars).inheritedVars.map[#x], 3);
    expect(BenchmarkProbe.builderBuildCount, 5);
  });
}
