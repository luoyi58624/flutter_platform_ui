import 'package:core_widgets/base_widgets.dart' as base;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';
import 'package:android_ui/src/core.dart';

import 'support/host.dart';

void main() {
  testWidgets('切换 AndroidVersion 同步更换按钮外观，保留交互节点和编辑草稿', (tester) async {
    final field = GlobalKey<InputState>();
    var taps = 0;
    final model = ValueNotifier('草稿');
    addTearDown(model.dispose);
    final page = SizedBox(
      width: 260,
      child: Column(
        mainAxisSize: .min,
        children: [
          Input(key: field, modelValue: model),
          Button(type: .primary, onTap: (_) => taps++, child: '确定'),
        ],
      ),
    );
    const initial = AndroidComponents();
    expect(initial.version, AndroidVersion.m2);
    await tester.pumpWidget(AndroidTestHost.build(page, components: initial));
    await tester.pumpAndSettle();
    final editor = field.currentState!;
    final target = find.byType(Button);
    final button = find.descendant(
      of: target,
      matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.button == true),
    );
    final element = tester.element(button);
    expect(tester.widget<Div>(button).style!.bgColor, const Color(0xff6200ee));
    editor.selectAll();
    editor.insertText('修改后的草稿');
    await tester.pump();
    for (final version in [AndroidVersion.m3, AndroidVersion.m2]) {
      await tester.pumpWidget(AndroidTestHost.build(page, components: AndroidComponents(version: version)));
      await tester.pumpAndSettle();
      expect((Components.instance as AndroidComponents).version, version);
      expect(tester.element(button), same(element));
      final surface = tester.widget<Div>(button).style!;
      expect(surface.bgColor, Color(version == .m3 ? 0xff6750a4 : 0xff6200ee));
      expect(surface.borderRadius, BorderRadius.circular(version == .m3 ? 20 : 6));
      expect(tester.getSize(target).height, version == .m3 ? 40 : 36);
      expect(field.currentState, same(editor));
      expect(editor.text, '修改后的草稿');
      await tester.tap(target);
      await tester.pumpAndSettle();
    }
    expect(taps, 2);
  });

  testWidgets('基础与 M2 输入框共享上层配置，改色不重挂编辑器，实例样式优先', (tester) async {
    final focus = FocusNode();
    addTearDown(focus.dispose);
    final key = GlobalKey<InputState>();
    Widget page(Color fill) => AndroidTestHost.build(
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
              Input(key: key, focusNode: focus, value: '草稿'),
              const Input(style: .new(bgColor: .new(0xff654321))),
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
    final model = ValueNotifier<List<double>>([20, 75]);
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        Div(
          style: const .new(vars: {Tokens.slider: SliderThemeData(height: 58)}),
          child: base.Slider<List<double>>.range(
            key: key,
            modelValue: model,
            style: const .new(vars: {Tokens.slider: SliderThemeData(trackHeight: 6)}),
          ),
        ),
      ),
    );
    final state = key.currentState!;
    expect(tester.getSize(find.byKey(key)).height, 58);
    expect(state.theme.thumbSize, const Size.square(20));
    expect(state.theme.trackHeight, 6);
    expect(state.value, [20, 75]);
    // M2 由平台状态绘制，尺寸覆盖不能让端点或轨道消失。
    final slider = find.byKey(key);
    final track = find.descendant(of: slider, matching: find.byWidgetPredicate((w) => w is SizedBox && w.height == 6));
    expect(tester.getSize(track).width, tester.getSize(slider).width - 20);
    for (final index in [0, 1]) {
      final thumb = find.byKey(ValueKey('slider-thumb-$index'));
      expect(tester.getSize(thumb), const Size.square(20));
      expect(find.descendant(of: thumb, matching: find.byType(Tooltip)), findsOneWidget);
    }
    final drag = await tester.startGesture(tester.getCenter(find.byKey(const ValueKey('slider-thumb-0'))));
    await drag.moveTo(tester.getCenter(slider));
    await drag.up();
    await tester.pumpAndSettle();
    expect(state.value, [50, 75]);
  });

  testWidgets('分隔线的公共色只绘制在线上，行内样式不反向读取自己的变量', (tester) async {
    const ink = Color(0xff2468ab);
    const custom = Color(0xff135790);
    await tester.pumpWidget(
      AndroidTestHost.build(
        const Div(
          style: .new(vars: {Tokens.divider: Style(bgColor: ink)}),
          child: Column(
            mainAxisSize: .min,
            children: [
              base.Divider(),
              base.Divider(
                style: .new(vars: {Tokens.divider: Style(bgColor: custom)}),
              ),
              Divider(color: custom),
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
