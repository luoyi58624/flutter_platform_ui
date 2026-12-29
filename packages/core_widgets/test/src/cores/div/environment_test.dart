// 测试需要读取作用域的依赖登记。
// ignore_for_file: invalid_use_of_protected_member

import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/src/cores/div/element/element.dart' show DivElementTestAccess;
import 'package:core_widgets/style.dart';
import 'package:flutter/foundation.dart' show DiagnosticPropertiesBuilder;
import 'package:flutter_test/flutter_test.dart';

import '../../../support/layout.dart';
import 'breakpoint.dart' as breakpoint;
import 'theme_mode.dart' as theme_mode;

const _light = Color(0xFFFFFFFF);
const _dark = Color(0xFF000000);
const _darkStyle = Style(
  width: 40,
  height: 20,
  bgColor: _light,
  onDark: Style(bgColor: _dark),
);

Widget _host(Widget child) => Directionality(textDirection: .ltr, child: child);

Color? _background(WidgetTester tester, Key key) =>
    tester.renderObject<RenderDiv>(find.byKey(key)).committedResolvedStyle.box.bgColor;

InheritedElement _scopeAbove(WidgetTester tester, Key key, String scopeType) {
  InheritedElement? scope;
  tester.element(find.byKey(key)).visitAncestorElements((ancestor) {
    if (ancestor is InheritedElement && ancestor.widget.runtimeType.toString() == scopeType) {
      scope = ancestor;
      return false;
    }
    return true;
  });
  return scope!;
}

// Element 的诊断属性列出已登记的继承依赖，普通 InheritedElement 不保存 aspect。
Set<InheritedElement> _dependenciesOf(WidgetTester tester, Key key) {
  final builder = DiagnosticPropertiesBuilder();
  tester.element(find.byKey(key)).debugFillProperties(builder);
  for (final property in builder.properties) {
    if (property.name == 'dependencies') return property.value! as Set<InheritedElement>;
  }
  return const {};
}

void main() {
  group('breakpoint', breakpoint.main);
  group('theme_mode', theme_mode.main);

  testWidgets('只有声明 dark 或响应式变体的视图订阅对应作用域', (tester) async {
    const plainKey = ValueKey('plain');
    const darkKey = ValueKey('dark');
    const smKey = ValueKey('sm');
    await tester.pumpWidget(
      _host(
        ThemeModeProvider(
          data: ThemeModeData(brightness: .light),
          child: BreakpointProvider(
            child: Column(
              children: [
                Div(
                  key: plainKey,
                  style: Style(width: 10, height: 10, color: _dark),
                ),
                Div(
                  key: darkKey,
                  style: Style(
                    onHover: Style(onDark: Style(bgColor: _dark)),
                  ),
                ),
                Div(
                  key: smKey,
                  style: Style(sm: Style(bgColor: _dark)),
                ),
              ],
            ),
          ),
        ),
      ),
    );
    final theme = _scopeAbove(tester, plainKey, '_ThemeModeScope');
    final breakpoint = _scopeAbove(tester, plainKey, '_BreakpointScope');
    bool depends(Key key, InheritedElement scope) => _dependenciesOf(tester, key).contains(scope);

    expect((depends(plainKey, theme), depends(plainKey, breakpoint)), (false, false));
    expect(
      (depends(darkKey, theme), depends(darkKey, breakpoint)),
      (true, false),
      reason: '嵌套在 onHover 内的 dark 也要订阅明暗。',
    );
    expect((depends(smKey, theme), depends(smKey, breakpoint)), (false, true));
    expect(breakpoint.getDependencies(tester.element(find.byKey(smKey))), {
      BreakpointProvider.smBit,
    }, reason: '只登记样式声明的档位。');
  });

  testWidgets('零时长主题切换当帧提交颜色，后代不叠加局部过渡', (tester) async {
    const parent = ValueKey('parent');
    const child = ValueKey('child');
    const transition = [TransitionStyle.all(.new(seconds: 1))];
    const tree = Div(
      key: parent,
      style: Style(
        color: _light,
        onDark: Style(color: _dark),
        transition: transition,
      ),
      child: Div(
        key: child,
        style: Style(transition: transition),
      ),
    );
    for (final brightness in [Brightness.light, Brightness.dark]) {
      await tester.pumpWidget(
        ThemeModeProvider(
          data: ThemeModeData(brightness: brightness),
          child: tree,
        ),
      );
      for (final key in [parent, child]) {
        final resolved = tester.renderObject<RenderDiv>(find.byKey(key)).committedResolvedStyle;
        expect(resolved.textStyle.color, brightness == .dark ? _dark : _light, reason: '$key');
      }
    }
  });

  testWidgets('声明 dark 的视图按作用域时长和曲线过渡', (tester) async {
    const key = ValueKey('div');
    var brightness = Brightness.light;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return ThemeModeProvider(
              data: ThemeModeData(brightness: brightness, duration: const Duration(milliseconds: 200)),
              child: const Div(key: key, style: _darkStyle),
            );
          },
        ),
      ),
    );
    final element = tester.element<DivElement>(find.byKey(key));
    expect(element.resourcesForTest.timeline, isFalse);
    expect(_background(tester, key), _light, reason: '首次挂载不过渡。');

    for (final next in [Brightness.dark, Brightness.light]) {
      update(() => brightness = next);
      await tester.pump();
      expect(element.resourcesForTest.ticker, isTrue);
      await tester.pump(const .new(milliseconds: 100));
      expect(_background(tester, key), isNot(anyOf(_light, _dark)));
      await tester.pump(const .new(milliseconds: 100));
      expect(_background(tester, key), next == .dark ? _dark : _light);
      expect(element.resourcesForTest.ticker, isFalse);
      expect(element.resourcesForTest.timeline, isFalse, reason: '没有局部过渡声明时，主题采样结束即释放临时时间线');
      expect(element.currentStyle, same(element.targetStyle));
    }
  });

  testWidgets('切换当帧按明暗派生样式重建的视图沿用作用域过渡，帧后恢复普通更新', (tester) async {
    const key = ValueKey('derived');
    var brightness = Brightness.light;
    Color? override;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return ThemeModeProvider(
              data: ThemeModeData(brightness: brightness, duration: const Duration(milliseconds: 300)),
              child: Builder(
                builder: (context) => Div(
                  key: key,
                  // 视图本身不声明 dark，也没有 transition。
                  style: Style(
                    width: 40,
                    height: 20,
                    bgColor: override ?? (ThemeModeProvider.isDark(context) ? _dark : _light),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    expect(_background(tester, key), _light);

    update(() => brightness = .dark);
    await tester.pump();
    await tester.pump(const Duration(milliseconds: 150));
    expect(_background(tester, key), isNot(anyOf(_light, _dark)), reason: '派生颜色跟随主题统一过渡。');
    await tester.pump(const Duration(milliseconds: 150));
    expect(_background(tester, key), _dark);

    update(() => override = const Color(0xFF00FF00));
    await tester.pump();
    expect(_background(tester, key), const Color(0xFF00FF00), reason: '切换帧之后的普通样式更新不再强制过渡。');
  });

  testWidgets('没有主题作用域时 dark 跟随平台明暗', (tester) async {
    const key = ValueKey('platform');
    tester.platformDispatcher.platformBrightnessTestValue = .dark;
    addTearDown(tester.platformDispatcher.clearPlatformBrightnessTestValue);
    await tester.pumpWidget(_host(const Div(key: key, style: _darkStyle)));
    expect(_background(tester, key), _dark);

    tester.platformDispatcher.platformBrightnessTestValue = .light;
    await tester.pump();
    expect(_background(tester, key), _light);
  });

  testWidgets('浮层捕获打开位置的主题后，Div 按捕获的明暗解析', (tester) async {
    const key = ValueKey('captured');
    late Widget captured;
    await tester.pumpWidget(
      _host(
        ThemeModeProvider(
          data: ThemeModeData(brightness: .dark),
          child: Builder(
            builder: (context) {
              captured = InheritedTheme.captureAll(context, const Div(key: key, style: _darkStyle));
              return const TestBox(width: 0, height: 0);
            },
          ),
        ),
      ),
    );
    await tester.pumpWidget(
      _host(
        ThemeModeProvider(
          data: ThemeModeData(brightness: .light),
          child: captured,
        ),
      ),
    );
    expect(_background(tester, key), _dark);
  });

  testWidgets('GlobalKey 换到另一主题作用域后按新作用域取明暗', (tester) async {
    final key = GlobalKey();
    Widget build(bool moved) => _host(
      Row(
        children: [
          ThemeModeProvider(
            data: ThemeModeData(brightness: .light),
            child: moved ? const TestBox(width: 0, height: 0) : Div(key: key, style: _darkStyle),
          ),
          ThemeModeProvider(
            data: ThemeModeData(brightness: .dark),
            child: moved ? Div(key: key, style: _darkStyle) : const TestBox(width: 0, height: 0),
          ),
        ],
      ),
    );
    await tester.pumpWidget(build(false));
    final render = tester.renderObject<RenderDiv>(find.byKey(key));
    expect(_background(tester, key), _light);

    await tester.pumpWidget(build(true));
    expect(tester.renderObject<RenderDiv>(find.byKey(key)), same(render));
    expect(_background(tester, key), _dark);
  });

  testWidgets('样式移除响应式变体后不再受断点影响，重新声明时按当前宽度生效', (tester) async {
    const key = ValueKey('responsive');
    var declare = true;
    late StateSetter update;
    await tester.pumpWidget(
      _host(
        StatefulBuilder(
          builder: (_, setState) {
            update = setState;
            return TestFrame(
              child: TestBox(
                width: 500,
                child: BreakpointProvider.container(
                  data: const BreakpointData(),
                  child: Div(
                    key: key,
                    style: Style(
                      height: 20,
                      bgColor: _light,
                      sm: declare ? const Style(bgColor: _dark) : null,
                    ),
                  ),
                ),
              ),
            );
          },
        ),
      ),
    );
    expect(_background(tester, key), _dark);

    update(() => declare = false);
    await tester.pump();
    expect(_background(tester, key), _light);

    update(() => declare = true);
    await tester.pump();
    expect(_background(tester, key), _dark);
  });
}
