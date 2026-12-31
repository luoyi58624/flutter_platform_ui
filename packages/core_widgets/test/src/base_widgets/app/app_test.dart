import 'package:core_widgets/base_widgets.dart'
    show App, Button, ButtonState, ButtonThemeData, Components, TokenExt, Tokens;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart' show Event;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestComponents extends Components {
  const _TestComponents();

  @override
  Style get style => super.style.merge(
    const .new(
      vars: {Tokens.button: ButtonThemeData(minHeight: 42), #spacing: 8},
      onDark: .new(vars: {#spacing: 12}),
    ),
  );

  @override
  _FeedbackState createButtonState() => .new();
}

/// 补充平台默认颜色和按下观察，其余布局和激活逻辑由公共状态处理。
class _FeedbackState extends ButtonState {
  bool sawPress = false;

  @override
  Style buildDefaultStyle() => super.buildDefaultStyle().merge(const .new(color: .new(0xff224466), fontSize: 16));

  @override
  Event? buildEvent() => super.buildEvent()?.copyWith(
    onTapDown: (details) {
      sawPress = true;
      widget.event?.onTapDown?.call(details);
    },
  );
}

void main() {
  Components.instance = const _TestComponents();

  test('组件实现由应用入口直接指定', () {
    expect(Components.instance, same(const _TestComponents()));
  });

  testWidgets('App 明暗层分别合并根变量，按钮继承预设而不依赖 Provider', (tester) async {
    const ink = Color(0xff345678);
    const darkIcon = Color(0xff456789);
    const app = App(
      style: .new(
        vars: {Tokens.textColor: ink},
        onDark: .new(vars: {Tokens.iconColor: darkIcon}),
      ),
      child: Center(child: Button(child: SizedBox.square(dimension: 12))),
    );
    for (final brightness in Brightness.values) {
      await tester.pumpWidget(
        ThemeModeProvider(
          data: .new(brightness: brightness),
          child: app,
        ),
      );
      final context = tester.element(find.byType(Button));
      expect(tester.getSize(find.byType(Button)).height, 42);
      final dark = brightness == Brightness.dark;
      expect(Div.of(context).getVar<int>(#spacing), dark ? 12 : 8);
      final root = tester.renderObject<RenderDiv>(find.byWidget(app)).committedResolvedStyle;
      expect(root.textStyle.color, dark ? TokenExt.darkColors[Tokens.textColor] : ink);
      expect(root.inheritedBox.iconColor, dark ? darkIcon : TokenExt.lightColors[Tokens.iconColor]);
    }
  });

  testWidgets('平台继承公共布局，更新实例样式后 State 和 Div 使用同一份最终样式', (tester) async {
    Widget page({bool block = false, Style? style}) => Center(
      child: SizedBox(
        width: 160,
        child: Button(block: block, style: style, child: const SizedBox(width: 32, height: 14)),
      ),
    );

    await tester.pumpWidget(page());
    final button = find.byType(Button);
    final state = tester.state<_FeedbackState>(button);
    final face = find.descendant(of: button, matching: find.byType(Div));
    expect(tester.widget<Div>(face).style, same(state.style));
    expect(tester.getSize(face), const Size(32, 14));
    expect(state.style.alignment, Alignment.center);
    expect(state.style.color, const Color(0xff224466));

    await tester.pumpWidget(
      page(
        block: true,
        style: const .new(color: .new(0xff772233), alignment: .centerLeft),
      ),
    );
    expect(tester.state(button), same(state));
    expect(tester.widget<Div>(face).style, same(state.style));
    expect(tester.getSize(face), const Size(160, 14));
    expect(state.style.alignment, Alignment.centerLeft);
    expect(state.style.color, const Color(0xff772233));
    expect(state.style.fontSize, 16);
  });

  testWidgets('同一实现的每个挂载位置获得独立状态，最终节点为 Div', (tester) async {
    expect(Components.instance.createButtonState(), isA<_FeedbackState>());
    await tester.pumpWidget(const Column(children: [Button(), Button()]));
    final buttons = find.byType(Button);
    final first = tester.state<_FeedbackState>(buttons.first);
    expect(first, isNot(same(tester.state<_FeedbackState>(buttons.last))));
    expect(tester.renderObject(find.descendant(of: buttons.first, matching: find.byType(Div))), isA<RenderDiv>());
  });

  testWidgets('App 即使没有外层 App，也不能插入局部布局', (tester) async {
    const app = App(child: SizedBox.shrink());
    for (final local in const [Center(child: app), App(child: app)]) {
      await tester.pumpWidget(local);
      expect(tester.takeException(), isA<FlutterError>().having((e) => e.message, 'message', contains('视图根部')));
    }
  });

  testWidgets('Button 无需 App 或 context 就能选择行为，更新声明时保留原节点和点击逻辑', (tester) async {
    var taps = 0;
    final button = Button(onTap: (_) => taps++, child: const SizedBox.square(dimension: 20));
    await tester.pumpWidget(Center(child: button));
    final target = find.byType(Button);
    final element = tester.state<_FeedbackState>(target);
    expect(element.widget, same(button));
    final press = await tester.startGesture(tester.getCenter(target));
    await tester.pump();
    expect(element.sawPress, isTrue);
    expect(taps, 0);
    await press.up();
    expect(taps, 1);

    await tester.pumpWidget(
      Center(
        child: Button(onTap: (_) => taps += 2, child: button.child),
      ),
    );
    expect(tester.state(target), same(element));
    await tester.tap(target);
    expect(taps, 3);
    await tester.pumpWidget(const SizedBox.shrink());
    expect(element.mounted, isFalse);
  });
}
