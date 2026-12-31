import 'package:core_widgets/cores.dart';
import 'package:core_widgets/event.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:example/main.dart';
import 'package:example/src/pages/platform_button/index.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final surface = find.byType(Div);
  Widget host(Button button) => Directionality(
    textDirection: .ltr,
    child: Center(child: button),
  );

  testWidgets('首页按钮多态切换真实的 State，离开示例恢复原来的平台实例', (tester) async {
    final previous = PlatformComponents.instance;
    addTearDown(() => PlatformComponents.instance = previous);
    await tester.pumpWidget(const MainApp());
    await tester.pumpAndSettle();
    final entry = find.byWidgetPredicate((widget) => widget is Div && widget.child == '按钮多态');
    await Scroll.reveal(tester.element(entry));
    await tester.tap(entry);
    await tester.pumpAndSettle();

    final button = find.byType(Button);
    final desktop = tester.state<ButtonState>(button);
    final desktopHeight = tester.getSize(button).height;
    expect(PlatformComponents.instance, isA<DesktopComponents>());
    expect(desktop, isA<DesktopButtonState>());

    await tester.tap(button);
    await tester.pumpAndSettle();
    final mobile = tester.state<ButtonState>(button);
    expect(desktop.mounted, isFalse);
    expect(PlatformComponents.instance, isA<MobileComponents>());
    expect(mobile, isA<MobileButtonState>());
    expect(tester.getSize(button).height, greaterThan(desktopHeight));

    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.pumpAndSettle();
    expect(mobile.mounted, isFalse);
    expect(tester.state<ButtonState>(button), isA<DesktopButtonState>());

    await tester.tap(find.byKey(const ValueKey('back')));
    await tester.pumpAndSettle();
    expect(PlatformComponents.instance, same(previous));
  });

  testWidgets('无预设外观，指针、回车、空格和读屏共用点击回调', (tester) async {
    var taps = 0;
    await tester.pumpWidget(
      host(
        .new(
          autofocus: true,
          event: .new(config: .new(ignoreDoubleTapDelay: true), onTap: (_) => taps++),
          child: '保存',
        ),
      ),
    );
    await tester.pump();

    final div = tester.widget<Div>(surface);
    expect(div.style, isNull);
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
