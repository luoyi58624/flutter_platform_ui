import 'package:core_widgets/base_widgets.dart' as base;
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';
import 'package:material2_ui/src/core.dart';

import 'support/host.dart';

void main() {
  testWidgets('基础与 M2 输入框共享上层配置，改色不重挂编辑器，实例样式优先', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final key = GlobalKey<InputState>();
    Widget page(Color fill) => M2TestHost.build(
      SizedBox(
        width: 280,
        child: Div(
          style: .new(
            vars: {Tokens.input: InputThemeData(style: .new(bgColor: fill))},
          ),
          child: Column(
            mainAxisSize: .min,
            children: [
              const base.Input(),
              M2Input(key: key, focusNode: focus, value: '草稿'),
              const M2Input(style: .new(bgColor: .new(0xff654321))),
            ],
          ),
        ),
      ),
      style: const .new(vars: {Tokens.input: InputThemeData(style: .new(fontSize: 17))}),
    );
    final frames = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.textField == true);
    const colors = [Color(0xffeeeeee), Color(0xffabcdef)];
    await tester.pumpWidget(page(colors.first));
    final editor = key.currentState!;
    focus.requestFocus();
    await tester.pumpAndSettle();
    for (final color in colors) {
      await tester.pumpWidget(page(color));
      await tester.pumpAndSettle();
      final fields = tester.widgetList<Div>(frames).map((w) => w.style!);
      expect(fields.map((s) => s.bgColor), [color, color, const Color(0xff654321)]);
      expect(fields.map((s) => s.fontSize), [17, 17, 17]);
      expect(key.currentState, same(editor));
      expect(focus.hasPrimaryFocus, isTrue);
      expect(editor.text, '草稿');
    }
  });

  testWidgets('基础滑块直接使用 M2 样式；只改高度时保留默认滑块与区间交互', (tester) async {
    final key = GlobalKey<SliderState<List<double>>>();
    await tester.pumpWidget(
      M2TestHost.build(
        Div(
          style: const .new(vars: {Tokens.slider: SliderThemeData(height: 58)}),
          child: base.Slider<List<double>>.range(key: key, value: [20, 75], themeData: const .new(trackHeight: 6)),
        ),
      ),
    );
    final state = key.currentState!;
    expect(tester.getSize(find.byKey(key)).height, 58);
    expect(state.theme.thumbSize, const Size.square(20));
    expect(state.theme.trackHeight, 6);
    expect(state.theme.builder, isNotNull);
    expect(state.value, [20, 75]);
  });

  testWidgets('分隔线的公共色只绘制在线上，行内样式不反向读取自己的变量', (tester) async {
    const ink = Color(0xff2468ab);
    const custom = Color(0xff135790);
    await tester.pumpWidget(
      M2TestHost.build(
        const Div(
          style: .new(vars: {Tokens.divider: Style(bgColor: ink)}),
          child: Column(
            mainAxisSize: .min,
            children: [
              base.Divider(),
              base.Divider(
                style: .new(vars: {Tokens.divider: Style(bgColor: custom)}),
              ),
              M2Divider(color: custom),
              base.Divider(child: '或'),
            ],
          ),
        ),
      ),
    );
    final lines = find.byType(base.Divider);
    Color? background(Finder f) => tester.renderObject<RenderDiv>(f).committedResolvedStyle.box.bgColor;
    expect(background(lines.first), ink);
    expect(background(lines.at(1)), isNull);
    expect(background(lines.at(2)), custom);
    expect(background(lines.last), isNull);
    final pieces = find.descendant(
      of: lines.last,
      matching: find.byWidgetPredicate((w) => w is Div && w.style?.bgColor == ink),
    );
    expect(pieces, findsNWidgets(2));
  });
}
