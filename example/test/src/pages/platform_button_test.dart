import 'package:core_widgets/base_widgets.dart' show App, ButtonGroup, Components;
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/src/pages/platform_button/index.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final surface = find.byType(Div);
  Widget host(Button button) => Directionality(
    textDirection: .ltr,
    child: Center(child: button),
  );

  testWidgets('平台切换只重挂按钮预览，保留路由、按钮组焦点与计数，按需播放波纹', (tester) async {
    Finder label(String text) => find.byWidgetPredicate((widget) => widget is Div && widget.child == text);
    final previous = Components.instance;
    addTearDown(() => Components.instance = previous);
    Components.instance = const DesktopComponents();
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const .new(320, 640);
    addTearDown(tester.view.reset);
    // 只挂被测路由和返回页，不编译整个示例目录。
    await tester.pumpWidget(
      App(
        child: WidgetsApp(
          color: const .new(0xffeeeeee),
          pageRouteBuilder: <T>(settings, builder) =>
              PageRouteBuilder<T>(settings: settings, pageBuilder: (context, _, _) => builder(context)),
          routes: {
            '/': (context) => const Div(child: 'Base UI'),
            '/button': (context) => const PlatfromCompoentExample(),
          },
        ),
      ),
    );
    await tester.pumpAndSettle();

    final group = find.byType(ButtonGroup<Components>);
    final button = find.byWidgetPredicate((w) => w is Button && w.child == '点击体验');
    final views = find.descendant(of: button, matching: surface);
    final waves = find.descendant(
      of: button,
      matching: find.byWidgetPredicate((w) => w is Div && w.style?.bgColor != null && w.style?.animation != null),
    );

    final navigator = tester.state<NavigatorState>(find.byType(Navigator));
    navigator.pushNamed('/button');
    await tester.pumpAndSettle();
    final page = tester.state(find.byType(PlatfromCompoentExample));
    var count = 0;

    Future<void> switchTo(String option, {bool keyboard = false}) async {
      final node = tester.widget<Div>(label(option)).focusNode!;
      if (keyboard) {
        node.requestFocus();
        await tester.pump();
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      } else {
        await tester.tap(label(option));
      }
      await tester.pumpAndSettle();
      expect(tester.state(find.byType(Navigator)), same(navigator));
      expect(tester.state(find.byType(PlatfromCompoentExample)), same(page));
      expect(tester.widget<Div>(label(option)).focusNode, same(node));
      if (keyboard) expect(node.hasFocus, isTrue);
      expect(tester.widget<Div>(label(option)).selected, isTrue);
      expect(tester.widget<Button>(button).key, isNull);
      expect(label('已点击 $count 次'), findsOneWidget);
    }

    Future<void> tapMobile({required bool ripple}) async {
      final face = tester.element<DivElement>(label('点击体验'));
      final mouse = await tester.startGesture(tester.getRect(button).centerRight.translate(-18, 0), kind: .mouse);
      await tester.pump();
      // 从右侧按下，波纹尚未扩散时不能让整个按钮先闪一下。
      expect(face.currentStyle.box.opacity ?? 1, ripple ? 1 : .7);
      expect(waves, ripple ? findsOneWidget : findsNothing);
      await mouse.up();
      await tester.pump();
      expect(face.currentStyle.box.opacity ?? 1, 1);
      count++;
      expect(label('已点击 $count 次'), findsOneWidget);
    }

    expect(label('已点击 0 次'), findsOneWidget);
    expect(tester.getBottomLeft(group).dy, lessThan(tester.getTopLeft(button).dy));
    final desktop = tester.state<ButtonState>(button);
    final desktopHeight = tester.getSize(button).height;
    expect(Components.instance, isA<DesktopComponents>());
    expect(desktop, isA<DesktopButtonState>());
    expect(views, findsOneWidget);

    await switchTo('移动端');
    final mobile = tester.state<MobileButtonState>(button);
    expect(desktop.mounted, isFalse);
    expect(Components.instance, const MobileComponents());
    expect(views, findsOneWidget);
    expect(tester.getSize(button).height, greaterThan(desktopHeight));
    await tapMobile(ripple: false);
    expect(tester.state<ButtonState>(button), same(mobile));
    expect(waves, findsNothing);

    await switchTo('移动端 + 波纹', keyboard: true);
    expect(mobile.mounted, isFalse);
    final ripple = tester.state<MobileButtonState>(button);
    expect(Components.instance, const MobileComponents(ripple: true));
    await tapMobile(ripple: true);
    expect(tester.state<ButtonState>(button), same(ripple));
    expect(waves, findsOneWidget);
    await tester.pumpAndSettle();
    expect(waves, findsNothing);

    await switchTo('桌面端');
    expect(ripple.mounted, isFalse);
    expect(tester.state<ButtonState>(button), isA<DesktopButtonState>());
    expect(views, findsOneWidget);

    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(label('Base UI'), findsOneWidget);
    expect(Components.instance, isA<DesktopComponents>());
  });

  testWidgets('显式空样式不引入预设外观，指针、回车、空格和读屏共用点击回调', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        .new(
          autofocus: true,
          style: const .new(),
          event: .new(config: .new(ignoreDoubleTapDelay: true), onTap: (_) => taps++),
          child: '保存',
        ),
      ),
    );
    await tester.pump();

    final div = tester.widget<Div>(surface);
    expect(div.style?.bgColor, isNull);
    expect(div.style?.padding, isNull);
    expect(div.event!.config!.ignoreDoubleTapDelay, isTrue);
    expect(div.semantics!.properties.button, isTrue);
    expect(div.semantics!.properties.selected, isNull);
    expect(tester.getSemantics(surface).getSemanticsData().label, '保存');

    await tester.sendKeyDownEvent(LogicalKeyboardKey.enter);
    expect(taps, 1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    expect(taps, 1);
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    expect(taps, 2);
    await tester.tap(surface);
    expect(taps, 3);
    div.semantics!.properties.onTap!();
    expect(taps, 4);
  });

  testWidgets('onTap 可单独使用，显式 event.onTap 优先且不重复触发', (tester) async {
    final calls = <String>[];
    Widget scene({Event? event}) =>
        host(.new(autofocus: true, event: event, onTap: (_) => calls.add('简写'), child: '保存'));

    await tester.pumpWidget(scene());
    await tester.pump();
    final activate = tester.widget<Div>(surface).semantics!.properties.onTap!;
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.tap(surface);
    activate();
    expect(calls, ['简写', '简写', '简写']);

    calls.clear();
    await tester.pumpWidget(scene(event: .new(onTap: (_) => calls.add('显式'))));
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.tap(surface);
    activate();
    expect(calls, ['显式', '显式', '显式']);

    calls.clear();
    await tester.pumpWidget(
      scene(
        event: const .new(config: .new(keyboardActivation: .none)),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    expect(calls, isEmpty);
    await tester.tap(surface);
    activate();
    expect(calls, ['简写', '简写']);
  });

  testWidgets('保留显式键盘策略，不为无点击的事件添加激活行为', (tester) async {
    final explicit = Event(
      config: const .new(keyboardActivation: .none),
      onTap: (_) {},
    );
    await tester.pumpWidget(host(.new(event: explicit)));
    expect(tester.widget<Div>(surface).event, same(explicit));

    const empty = Event();
    await tester.pumpWidget(host(.new(event: empty)));
    final div = tester.widget<Div>(surface);
    expect(div.event, same(empty));
    expect(div.semantics!.properties.onTap, isNull);
  });

  testWidgets('更新后使用最新回调，禁用或卸载后旧读屏操作失效', (tester) async {
    final calls = <int>[];
    Widget scene(int value, {bool disabled = false}) => host(
      .new(
        event: .new(onTap: (_) => calls.add(value)),
        selected: value == 2,
        disabled: disabled,
        child: '加粗',
      ),
    );

    await tester.pumpWidget(scene(1));
    final first = tester.widget<Div>(surface).semantics!.properties;
    expect(first.selected, isFalse);
    final activate = first.onTap!;
    await tester.pumpWidget(scene(2));
    final next = tester.widget<Div>(surface);
    expect(next.selected, isTrue);
    expect(next.semantics!.properties.selected, isTrue);
    activate();
    await tester.tap(surface);
    expect(calls, [2, 2]);

    await tester.pumpWidget(scene(2, disabled: true));
    final disabled = tester.widget<Div>(surface).semantics!.properties;
    expect(disabled.enabled, isFalse);
    expect(disabled.onTap, isNull);
    activate();
    await tester.tap(surface, warnIfMissed: false);
    await tester.pumpWidget(const SizedBox.shrink());
    activate();
    expect(calls, [2, 2]);
  });
}
