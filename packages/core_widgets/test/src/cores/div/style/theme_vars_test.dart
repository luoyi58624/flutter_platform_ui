import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/element/element.dart' show DivInput;
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

void main() {
  const palette = Style(
    vars: {
      #tone: 1,
      #same: 8,
      #text: Style(fontSize: 16, color: .new(0xff112233)),
    },
    onDark: .new(
      vars: {
        #tone: 2,
        #night: true,
        #text: Style(color: .new(0xffddeeff)),
      },
    ),
  );

  Widget page(Brightness brightness, Widget child) => Directionality(
    textDirection: .ltr,
    child: ThemeModeProvider(
      data: .new(brightness: brightness),
      child: child,
    ),
  );

  testWidgets('同一读者同时读取当前、指定、反向和暗表独有的变量', (tester) async {
    final calls = <(Brightness, int?, int?, int?, int?)>[];
    final tree = Div(
      style: palette,
      child: Div(
        style: const .new(vars: {#text: Style(fontSize: 20)}),
        child: Builder(
          builder: (context) {
            final div = Div.of(context);
            calls.add((
              div.brightness,
              div.getVar<int>(#tone),
              div.getVar<int>(#tone, brightness: .light),
              div.getVar<int>(#tone, brightness: .dark),
              div.getVar<int>(#tone, reverse: true),
            ));
            expect(div.getVar<bool>(#night, brightness: .light), isNull);
            expect(div.getVar<bool>(#night, brightness: .dark), isTrue);
            expect(div.getVar<double>(#tone, brightness: .dark), 2.0);
            expect(div.getVar<Style>(#text, brightness: .light)?.color, const Color(0xff112233));
            final dark = div.getVar<Style>(#text, brightness: .dark)!;
            expect(dark.color, const Color(0xffddeeff));
            expect(dark.fontSize, 20);
            expect(() => div.getVar<int>(#tone, brightness: .light, reverse: true), throwsAssertionError);
            return const SizedBox();
          },
        ),
      ),
    );
    await tester.pumpWidget(page(.light, tree));
    await tester.pumpWidget(page(.dark, tree));
    expect(calls, [(Brightness.light, 1, 1, 2, 2), (Brightness.dark, 2, 1, 2, 1)]);
  });

  testWidgets('Div.of 指定明暗后，getter 与反向读取都以选定的表为准，不跟随页面切换', (tester) async {
    var builds = 0;
    final tree = Div(
      style: palette,
      child: Builder(
        builder: (context) {
          builds++;
          final dark = Div.of(context, brightness: .dark);
          expect(dark.isDark, isTrue);
          expect(dark.getStyle(#text)?.color, const Color(0xffddeeff));
          expect(dark.getVar<int>(#tone, reverse: true), 1);
          expect(dark.getVar<int>(#tone, brightness: .light), 1);
          expect(dark.getVar<int>(#tone), 2);
          return const SizedBox.shrink();
        },
      ),
    );
    await tester.pumpWidget(page(.light, tree));
    await tester.pumpWidget(page(.dark, tree));
    expect(builds, 1);
  });

  testWidgets('未选中的表也向后代传播，只通知选表后值改变的读者', (tester) async {
    final light = <int?>[], dark = <int?>[], current = <int?>[], opposite = <int?>[], stable = <int?>[];
    Widget reader(List<int?> log, {Brightness? brightness, bool reverse = false, Object key = #tone}) => Builder(
      builder: (context) {
        log.add(Div.of(context).getVar<int>(key, brightness: brightness, reverse: reverse));
        return const SizedBox();
      },
    );
    final children = Div(
      child: Div(
        style: const .new(vars: {#same: 4}),
        child: Column(
          children: [
            reader(light, brightness: .light),
            reader(dark, brightness: .dark),
            reader(current),
            reader(opposite, reverse: true),
            reader(stable, key: #same, reverse: true),
          ],
        ),
      ),
    );
    Widget build(Brightness mode, int day, int night) => page(
      mode,
      Div(
        style: .new(
          vars: {#tone: day},
          onDark: .new(vars: {#tone: night}),
        ),
        child: children,
      ),
    );
    await tester.pumpWidget(build(.light, 1, 2));
    await tester.pumpWidget(build(.light, 1, 3));
    expect(light, [1]);
    expect(dark, [2, 3]);
    expect(current, [1]);
    expect(opposite, [2, 3]);
    await tester.pumpWidget(build(.dark, 1, 3));
    await tester.pumpWidget(build(.dark, 4, 3));
    expect(light, [1, 4]);
    expect(dark, [2, 3]);
    expect(current, [1, 3]);
    expect(opposite, [2, 3, 1, 4]);
    expect(stable, [4]);
  });

  for (final nested in [false, true]) {
    testWidgets('局部主题从祖先双表选值，局部有 Div：$nested', (tester) async {
      final seen = <(int?, int?)>[];
      final reader = Builder(
        builder: (context) {
          final div = Div.of(context);
          seen.add((div.getVar<int>(#tone), div.getVar<int>(#tone, reverse: true)));
          return const SizedBox();
        },
      );
      final child = nested ? Div(child: reader) : reader;
      for (final mode in [Brightness.dark, Brightness.light, Brightness.dark]) {
        await tester.pumpWidget(
          page(
            .light,
            Div(
              style: palette,
              child: ThemeModeProvider(
                data: .new(brightness: mode),
                child: child,
              ),
            ),
          ),
        );
      }
      expect(seen, [(2, 1), (1, 2), (2, 1)]);
    });
  }

  testWidgets('亮色下只有暗表的嵌套变体发生变化，普通样式不跟着变', (tester) async {
    final seen = <int?>[];
    await tester.pumpWidget(
      page(
        .light,
        Div(
          style: const .new(
            vars: {#tone: 1},
            onDark: .new(
              vars: {#tone: 2},
              onHover: .new(vars: {#tone: 3}, width: 77),
            ),
          ),
          child: Builder(
            builder: (context) {
              final div = Div.of(context);
              seen.add(div.getVar<int>(#tone, brightness: .dark));
              expect(div.getVar<int>(#tone), 1);
              expect(div.element.currentStyle.box.width, isNull);
              return const SizedBox();
            },
          ),
        ),
      ),
    );
    final host = tester.element<DivElement>(find.byType(Div));
    host.setHover(true);
    await tester.pump();
    host.setHover(false);
    await tester.pump();
    expect(seen, [2, 3, 2]);
  });

  test('独立引擎换主题继承父快照，保留嵌套路径和禁用优先级', () {
    const style = Style(
      vars: {#tone: 1},
      onHover: .new(onDark: .new(vars: {#tone: 3})),
      onDark: .new(vars: {#tone: 2}),
      onDisabled: .new(vars: {#tone: 4}),
    );
    ResolvedStyle parent({bool disabled = false}) =>
        StyleEngin.resolveWith(style, brightness: .light, breakpointWidth: 600, hovered: true, disabled: disabled);
    ResolvedStyle child(ResolvedStyle parent, Brightness brightness) =>
        StyleEngin.resolveWith(null, brightness: brightness, breakpointWidth: 600, parent: parent);
    final day = parent();
    expect(day.vars[#tone], 1);
    final night = child(day.copyWith(textAlign: TextAlign.center), .dark);
    expect(night.vars[#tone], 3);
    expect(child(night, .light).vars[#tone], 1);
    expect(child(parent(disabled: true), .dark).vars[#tone], 4);
    expect(child(day.copyWith(vars: {#tone: 9}), .dark).vars[#tone], 9);
  });

  testWidgets('独立引擎继承父级选表，局部主题可以重选；只有暗表改变也会发布新快照', (tester) async {
    final day = StyleEngin.resolveWith(palette, brightness: .light, breakpointWidth: 600);
    final night = StyleEngin.resolveWith(palette, brightness: .dark, breakpointWidth: 600);
    await tester.pumpWidget(const SizedBox());
    final context = tester.element(find.byType(SizedBox));
    final engine = StyleEngin(context, null, parent: night);
    expect(engine.value.vars[#tone], 2);
    engine.parent = day;
    expect(engine.value.vars[#tone], 1);
    final outputs = <ResolvedStyle>[];
    engine.onChanged = outputs.add;
    engine.parent = StyleEngin.resolveWith(
      palette.copyWith(
        onDark: const Style(
          vars: {
            #tone: 5,
            #night: true,
            #text: Style(color: .new(0xffddeeff)),
          },
        ),
      ),
      brightness: .light,
      breakpointWidth: 600,
    );
    expect(outputs.single.vars[#tone], 1);
    await tester.pumpWidget(
      page(
        .dark,
        Builder(
          builder: (context) {
            expect(StyleEngin.resolve(context, null, parent: outputs.first).vars[#tone], 5);
            engine.update(context, null, parent: day);
            expect(engine.value.vars[#tone], 2);
            return const SizedBox();
          },
        ),
      ),
    );
  });
}
