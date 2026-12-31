import 'package:core_widgets/base_widgets.dart' show Button, ButtonElement, ButtonFactory, ButtonThemeData;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter_test/flutter_test.dart';

class _TestComponents extends Components implements ButtonFactory {
  const _TestComponents();

  @override
  Style get style => super.style.merge(
    const .new(
      vars: {Tokens.button: ButtonThemeData(height: 42), #spacing: 8},
      onDark: .new(vars: {#spacing: 12}),
    ),
  );

  @override
  ButtonElement createButtonElement(Button button) => _FeedbackElement(button);
}

/// 用按下反馈模拟平台行为，不替换按钮事件、样式或子树。
class _FeedbackElement extends ButtonElement {
  _FeedbackElement(super.button);

  bool sawPress = false;

  void _trackPress() {
    if (pressed) sawPress = true;
  }

  @override
  void mount(Element? parent, Object? newSlot) {
    super.mount(parent, newSlot);
    addInteractionListener(_trackPress);
  }

  @override
  void unmount() {
    removeInteractionListener(_trackPress);
    super.unmount();
  }
}

void main() {
  Components.instance = const _TestComponents();

  test('运行中不能更换已选定的实现', () {
    expect(() => Components.instance = const .new(), throwsStateError);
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
      expect(ComponentProvider.maybeOf(context), isNull);
      expect(tester.getSize(find.byType(Button)).height, 42);
      final dark = brightness == Brightness.dark;
      expect(Div.of(context).getVar<int>(#spacing), dark ? 12 : 8);
      final root = tester.renderObject<RenderDiv>(find.byWidget(app)).committedResolvedStyle;
      expect(root.textStyle.color, dark ? TokenExt.darkColors[Tokens.textColor] : ink);
      expect(root.inheritedBox.iconColor, dark ? darkIcon : TokenExt.lightColors[Tokens.iconColor]);
    }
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
    final element = tester.element<_FeedbackElement>(target);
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
    expect(tester.element(target), same(element));
    await tester.tap(target);
    expect(taps, 3);
  });
}
