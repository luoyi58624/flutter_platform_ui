import 'package:core_widgets/base_widgets.dart' show ButtonState;
import 'package:ios_ui/src/components/basic/button/index.dart' show IosButtonState;
import 'package:ios_ui/src/components/basic/icon_button/index.dart' show IosIconButtonState;
import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:ios_ui/ios_ui.dart';

void main() {
  final buttons = find.descendant(
    of: find.byType(Button),
    matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
  );

  Widget host(
    Widget child, {
    IosVersion version = .ios18,
    Brightness brightness = .light,
    bool reduceMotion = false,
    bool highContrast = false,
    Style? style,
  }) {
    Components.instance = IosComponents(version: version);
    return MediaQuery(
      data: .new(platformBrightness: brightness, disableAnimations: reduceMotion, highContrast: highContrast),
      child: Directionality(
        textDirection: .ltr,
        child: App(
          style: style,
          child: Center(child: child),
        ),
      ),
    );
  }

  testWidgets('同一份按钮声明在挂载时选择实现，导入 iOS 库不改变默认实现', (tester) async {
    const button = Button(child: '取消');
    final previous = Components.instance;
    addTearDown(() => Components.instance = previous);
    Components.instance = const .new();
    await tester.pumpWidget(
      const Directionality(
        textDirection: .ltr,
        child: App(child: button),
      ),
    );
    expect(tester.state<ButtonState>(find.byWidget(button)), isNot(isA<IosButtonState>()));
    await tester.pumpWidget(host(button));
    expect(tester.state(find.byWidget(button)), isA<IosButtonState>());
  });

  testWidgets('同一按钮切到 Button.raw 时跳过玻璃透镜和光源跟踪，切回后恢复预设', (tester) async {
    const content = SizedBox.square(dimension: 16);
    const normal = Button(child: content);
    const raw = Button.raw(child: content);
    await tester.pumpWidget(host(normal, version: .ios26));
    final state = tester.state<IosButtonState>(find.byType(Button));
    expect(state.needsLens, isTrue);
    expect(state.style.backdropFilter, isNotNull);

    await tester.pumpWidget(host(raw, version: .ios26));
    expect(tester.state(find.byType(Button)), same(state));
    expect(state.needsLens, isFalse);
    expect(state.themeData, const ButtonThemeData());
    expect(state.style.backdropFilter, isNull);
    expect(tester.widget<Div>(buttons).event, isNull);
    expect(tester.getSize(buttons), const Size.square(16));

    await tester.pumpWidget(host(normal, version: .ios26));
    expect(tester.state(find.byType(Button)), same(state));
    expect(state.needsLens, isTrue);
    expect(state.style.backdropFilter, isNotNull);
    expect(tester.getSize(buttons).height, 44);
  });

  testWidgets('图标按钮共用 44 点热区，经典按压淡化，玻璃反馈跟随对比度和动态效果设置', (tester) async {
    var calls = 0;
    final icon = IconButton(icon: const IconData(0xe001), tooltip: '添加', onTap: (_) => calls++);
    final target = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true);
    await tester.pumpWidget(host(icon));
    final state = tester.state<IosIconButtonState>(find.byWidget(icon));
    Style style() => tester.widget<Div>(target).style!;
    expect(find.byType(Tooltip), findsOneWidget);
    expect(tester.getSize(target), const Size.square(44));
    expect(style().iconSize, 22);
    expect(style().onTap!.opacity, .4);
    expect(style().backdropFilter, isNull);
    await tester.tap(target);
    await tester.pumpAndSettle();
    expect(calls, 1);

    await tester.pumpWidget(host(icon, version: .ios26));
    expect(tester.state(find.byWidget(icon)), same(state));
    expect(style().backdropFilter, isNotNull);
    expect(style().onTap!.transform, isNotNull);
    await tester.pumpWidget(host(icon, version: .ios26, highContrast: true, reduceMotion: true));
    expect(style().backdropFilter, isNull);
    expect(style().onTap!.transform, isNull);
    expect(style().onTap!.bgColor, isNot(style().bgColor));
  });

  testWidgets('切换设计版本和明暗时复用原按钮，返回经典风格时撤下滤镜', (tester) async {
    const actions = Column(
      mainAxisSize: .min,
      children: [
        Button(child: '取消'),
        Button(variant: .flat, child: '确认'),
      ],
    );
    expect(const IosComponents().version, IosVersion.ios18);
    await tester.pumpWidget(host(actions));
    final [normal, filled] = tester.renderObjectList<RenderDiv>(buttons).toList();
    final classic = normal.committedResolvedStyle;
    expect(classic.textStyle.color, const Color(0xff007aff));
    expect(classic.box.bgColor?.a ?? 0, 0);
    expect(classic.box.border, isNull);
    expect(classic.box.backdropFilter, isNull);
    expect(filled.committedResolvedStyle.box.bgColor, classic.textStyle.color);
    expect(filled.committedResolvedStyle.box.border, isNull);
    expect(filled.committedResolvedStyle.box.borderRadius, BorderRadius.circular(12));
    expect(filled.size.height, 44);

    await tester.pumpWidget(host(actions, version: .ios26));
    expect(tester.renderObject(buttons.first), same(normal));
    expect(tester.renderObject(buttons.last), same(filled));
    for (final button in [normal, filled]) {
      final box = button.committedResolvedStyle.box;
      expect(box.borderRadius, BorderRadius.circular(999));
      expect(box.border, isNull);
      expect(box.boxShadow, isNotEmpty);
      expect(box.backdropFilter?.blur, greaterThan(0));
      expect(box.bgColor!.a, lessThan(1));
    }
    final light = normal.committedResolvedStyle;
    expect(light.textStyle.color, const Color(0xff000000));
    expect(light.box.bgColor!.a, lessThan(filled.committedResolvedStyle.box.bgColor!.a));
    await tester.pumpWidget(host(actions, version: .ios26, brightness: .dark));
    expect(normal.committedResolvedStyle.textStyle.color, const Color(0xffffffff));
    expect(normal.committedResolvedStyle.box.bgColor, isNot(light.box.bgColor));

    await tester.pumpWidget(host(actions, brightness: .dark));
    expect(normal.committedResolvedStyle.box.backdropFilter, isNull);
    expect(filled.committedResolvedStyle.box.bgColor, const Color(0xff0a84ff));
  });

  testWidgets('基础按钮合并主题尺寸，局部样式优先于预设', (tester) async {
    await tester.pumpWidget(
      host(
        const SizedBox(
          width: 220,
          child: Column(
            mainAxisSize: .min,
            children: [
              Button(variant: .flat, block: true, child: '继续'),
              Button(
                style: .new(width: 96, height: 36, color: .new(0xff224466)),
                child: '取消',
              ),
            ],
          ),
        ),
        style: const .new(
          vars: {
            ThemeType.primary: Color(0xff123456),
            Tokens.button: ButtonThemeData(
              blockMinHeight: 56,
              rounded: 8,
              borderWidth: 2,
              padding: .all(6),
              fontWeight: .w700,
            ),
          },
        ),
      ),
    );
    final [block, local] = tester.renderObjectList<RenderDiv>(buttons).toList();
    expect(block.size, const Size(220, 56));
    expect(block.committedResolvedStyle.box.bgColor, const Color(0xff123456));
    expect(block.committedResolvedStyle.box.borderRadius, BorderRadius.circular(8));
    expect(block.committedResolvedStyle.box.border, isNull);
    expect(block.committedResolvedStyle.textStyle.fontWeight, FontWeight.w700);
    expect(tester.widget<Div>(buttons.first).style!.padding, const EdgeInsets.all(6));
    expect(local.size, const Size(96, 36));
    expect(local.committedResolvedStyle.inheritedBox.iconColor, const Color(0xff224466));
    expect(local.committedResolvedStyle.textStyle.fontSize, 17);
  });

  testWidgets('按压和取消：经典淡化，玻璃缩放，减少动态效果时仍有颜色反馈', (tester) async {
    var calls = 0;
    final action = Button(onTap: (_) => calls++, child: '编辑');
    for (final version in IosVersion.values) {
      for (final reduced in [false, true]) {
        await tester.pumpWidget(host(action, version: version, reduceMotion: reduced));
        final button = tester.renderObject<RenderDiv>(buttons);
        final before = button.committedResolvedStyle.box;
        final press = await tester.startGesture(tester.getCenter(buttons));
        await tester.pumpAndSettle();
        final pressed = button.committedResolvedStyle.box;
        if (version == .ios18) {
          expect(pressed.opacity, closeTo(.4, .001));
        } else {
          expect(pressed.bgColor, isNot(before.bgColor));
          expect(pressed.transform, reduced ? isNull : isNotNull);
          expect(pressed.gradient, reduced ? isNull : isA<RadialGradient>());
        }
        await press.cancel();
        await tester.pumpAndSettle();
        final after = button.committedResolvedStyle.box;
        expect(after.bgColor, before.bgColor);
        expect(after.gradient, isNull);
        expect(after.opacity ?? 1, 1);
        expect(after.transform, isNull);
      }
    }
    expect(calls, 0);
    await tester.tap(buttons);
    await tester.pumpAndSettle();
    expect(calls, 1);
  });

  testWidgets('玻璃亮斑跟随触点，保留调用方的指针事件，取消后撤去', (tester) async {
    final calls = <String>[];
    await tester.pumpWidget(
      host(
        Button(
          variant: .flat,
          style: const .new(width: 180),
          event: .new(
            onPointerDown: (_) => calls.add('down'),
            onPointerMove: (_) => calls.add('move'),
            onTap: (_) => calls.add('tap'),
          ),
          child: '完成',
        ),
        version: .ios26,
      ),
    );
    final button = tester.renderObject<RenderDiv>(buttons);
    double lightX() {
      final gradient = button.committedResolvedStyle.box.gradient! as RadialGradient;
      return (gradient.center as Alignment).x;
    }

    final press = await tester.startGesture(tester.getCenter(buttons) - const Offset(42, 0));
    await tester.pumpAndSettle();
    final start = lightX();
    expect(start, lessThan(0));
    await press.moveBy(const .new(8, 0));
    await tester.pumpAndSettle();
    expect(lightX(), greaterThan(start));
    await press.cancel();
    await tester.pumpAndSettle();
    expect(button.committedResolvedStyle.box.gradient, isNull);
    expect(calls, ['down', 'move']);
  });

  testWidgets('高对比度使用实色；图标热区、焦点、键盘和读屏共用激活入口', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final calls = <String>[];
    Widget scene({bool disabled = false}) => host(
      Button(
        semanticLabel: '添加',
        autofocus: true,
        focusNode: focus,
        disabled: disabled,
        event: .new(onTap: (_) => calls.add('event')),
        onTap: (_) => calls.add('tap'),
        child: const IconData(0xe001),
      ),
      version: .ios26,
      highContrast: true,
    );
    await tester.pumpWidget(scene());
    await tester.pump();
    final button = tester.renderObject<RenderDiv>(buttons);
    expect(button.committedResolvedStyle.box.backdropFilter, isNull);
    expect(button.committedResolvedStyle.box.bgColor?.a, 1);
    expect(button.size, const Size.square(44));
    expect(focus.hasPrimaryFocus, isTrue);
    expect(button.semantics!.properties.label, '添加');
    await tester.tap(buttons);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    button.semantics!.properties.onTap!();
    expect(calls, List.filled(4, 'event'));

    await tester.pumpWidget(scene(disabled: true));
    await tester.pumpAndSettle();
    expect(button.semantics!.properties.enabled, isFalse);
    expect(button.semantics!.properties.onTap, isNull);
    expect(focus.hasPrimaryFocus, isFalse);
    await tester.tap(buttons, warnIfMissed: false);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, hasLength(4));
  });
}
