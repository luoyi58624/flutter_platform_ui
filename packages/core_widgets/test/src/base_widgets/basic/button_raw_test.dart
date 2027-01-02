import 'package:core_widgets/base_widgets.dart';
import 'package:core_widgets/cores.dart';
import 'package:core_widgets/flutter_widgets.dart';
import 'package:core_widgets/style.dart';
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';

void main() {
  final button = find.byType(Button);
  final surface = find.descendant(of: button, matching: find.byType(Div));

  testWidgets('Button.raw 不需要 App，直接按内容和父约束确定热区', (tester) async {
    const content = SizedBox(width: 19, height: 13);
    await tester.pumpWidget(const Center(child: Button.raw(child: content)));
    expect(tester.getSize(surface), const Size(19, 13));
    expect(tester.widget<Div>(surface).style, isNull);
    expect(tester.widget<Div>(surface).semantics!.properties.onTap, isNull);

    var calls = 0;
    await tester.pumpWidget(
      Center(
        child: SizedBox(
          width: 90,
          height: 50,
          child: Button.raw(onTap: (_) => calls++, child: content),
        ),
      ),
    );
    expect(tester.getSize(surface), const Size(90, 50));
    await tester.tapAt(tester.getBottomRight(surface) - const Offset(2, 2));
    expect(calls, 1);
  });

  testWidgets('Button.raw 不读取按钮预设，继承正文并保留调用方的选中和禁用样式', (tester) async {
    const ink = Color(0xff112233);
    const style = Style(
      padding: .all(3),
      onSelected: .new(bgColor: .new(0xff224488)),
      onDisabled: .new(opacity: .3),
    );
    await tester.pumpWidget(
      const Center(
        child: Div(
          style: .new(
            color: ink,
            vars: {Tokens.button: ButtonThemeData(minWidth: 120, padding: .all(30))},
          ),
          child: Button.raw(style: style, selected: true, disabled: true, child: SizedBox.square(dimension: 14)),
        ),
      ),
    );
    final view = tester.widget<Div>(surface);
    final box = tester.renderObject<RenderDiv>(surface);
    expect(view.style, same(style));
    expect(box.size, const Size.square(20));
    expect(box.committedResolvedStyle.textStyle.color, ink);
    expect(box.committedResolvedStyle.box.bgColor, style.onSelected!.bgColor);
    expect(box.committedResolvedStyle.box.opacity, .3);
    expect(view.semantics!.properties.selected, isTrue);
    expect(view.semantics!.properties.enabled, isFalse);
  });

  testWidgets('Button.raw 共用点击、键盘和读屏激活，旧读屏动作遵守当前声明', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final calls = <String>[];
    Widget page(String label, {bool disabled = false}) => Directionality(
      textDirection: .ltr,
      child: Center(
        child: Button.raw(
          autofocus: true,
          focusNode: focus,
          disabled: disabled,
          semanticLabel: label,
          event: .new(onTap: (_) => calls.add(label)),
          onTap: (_) => fail('应优先使用 event.onTap'),
          child: const SizedBox.square(dimension: 32),
        ),
      ),
    );
    await tester.pumpWidget(page('保存'));
    await tester.pump();
    expect(focus.hasPrimaryFocus, isTrue);
    final props = tester.widget<Div>(surface).semantics!.properties;
    expect(props.button, isTrue);
    expect(props.label, '保存');
    final activate = props.onTap!;
    await tester.tap(surface);
    await tester.sendKeyEvent(LogicalKeyboardKey.enter);
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    activate();
    expect(calls, List.filled(4, '保存'));
    await tester.pumpWidget(page('取消', disabled: true));
    expect(tester.widget<Div>(surface).semantics!.properties.onTap, isNull);
    await tester.tap(surface, warnIfMissed: false);
    activate();
    expect(calls, hasLength(4));
    await tester.pumpWidget(page('关闭'));
    activate();
    await tester.pumpWidget(const SizedBox.shrink());
    activate();
    expect(calls, ['保存', '保存', '保存', '保存', '关闭']);
  });
}
