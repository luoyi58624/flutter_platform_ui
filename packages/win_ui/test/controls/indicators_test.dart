import 'package:core_widgets/cores.dart' show Div, RenderDiv;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/pixels.dart';
import '../support/stage.dart';

void main() {
  testWidgets('开关刷新标题时不重建轨道，值、主题、禁用和减少动画分别失效', (t) async {
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    Widget scene(String title, {bool disabled = false, bool dark = false, bool animations = true}) => WinStage.build(
      Switch(label: title, modelValue: model, disabled: disabled),
      dark: dark,
      animations: animations,
    );
    final track = find.byWidgetPredicate((w) => w is Div && w.style?.width == 40);
    final thumb = find.byWidgetPredicate((w) => w is Div && w.style?.width == 14);
    Div indicator() => t.widget<Div>(track);
    await t.pumpWidget(scene('关闭'));
    await t.pumpAndSettle();
    final original = indicator();
    expect(original.style!.bgColor!.a, 0);
    expect(t.getCenter(thumb).dx, lessThan(t.getCenter(track).dx));
    await t.pumpWidget(scene('位置'));
    expect(indicator(), same(original));
    expect(find.byWidgetPredicate((w) => w is Div && w.child == '位置'), findsOneWidget);
    model.value = true;
    await t.pumpAndSettle();
    final active = indicator();
    expect(active.style!.bgColor, const Color(0xff0078d4));
    expect(t.getCenter(thumb).dx, greaterThan(t.getCenter(track).dx));
    await t.pumpWidget(scene('位置', disabled: true));
    await t.pumpAndSettle();
    expect(indicator().style!.bgColor, isNot(active.style!.bgColor));
    await t.tap(track);
    await t.pumpAndSettle();
    expect(model.value, isTrue);
    await t.pumpWidget(scene('位置', dark: true, animations: false));
    await t.pumpAndSettle();
    expect(indicator().style!.bgColor, const Color(0xff60cdff));
    expect(indicator().style!.transition, isNull);
    expect(find.descendant(of: track, matching: find.byType(AnimatedAlign)), findsNothing);
    model.value = false;
    await t.pump();
    expect(t.getCenter(thumb).dx, lessThan(t.getCenter(track).dx));
  });

  for (final (dpr, side, inset, gap) in const [
    (1.0, 13, 3, 3),
    (1.25, 13, 3, 4),
    (1.5, 20, 5, 5),
    (1.75, 20, 5, 6),
    (2.0, 20, 5, 7),
  ]) {
    testWidgets('Win10 经典选择标记 ${dpr}x：方形半选、圆点和边框使用原生物理尺寸', (t) async {
      t.view.devicePixelRatio = dpr;
      t.view.physicalSize = const Size(360, 200) * dpr;
      addTearDown(t.view.reset);
      final key = GlobalKey();
      await t.pumpWidget(
        WinStage.build(
          Align(
            alignment: .topLeft,
            child: RepaintBoundary(
              key: key,
              child: const Column(
                mainAxisSize: .min,
                crossAxisAlignment: .start,
                children: [
                  Checkbox.toggle(value: true, label: '选中'),
                  Checkbox.toggle(indeterminate: true, label: '半选'),
                  Radio.toggle(toggleable: false, value: true, label: '单选'),
                  Checkbox.toggle(value: false, disabled: true, label: '禁用'),
                ],
              ),
            ),
          ),
          width: 360,
        ),
      );
      await t.pumpAndSettle();
      final image = await Pixels.read(t, key);
      final check = find.byType(Checkbox);
      final origin = t.getTopLeft(find.byKey(key));
      int y(Finder f) => ((t.getCenter(f).dy - origin.dy) * dpr).floor();
      final selected = y(check.first), mixed = y(check.at(1)), dot = y(find.byType(Radio));
      image.check(0, selected, 0x333333);
      image.check(side - 1, selected, 0x333333);
      image.check(side - 2, selected, 0xffffff);
      image.check(1, mixed, 0xffffff);
      image.check(inset - 1, mixed, 0xffffff);
      image.check(inset, mixed, 0x333333);
      image.check(side - 1 - inset, mixed, 0x333333);
      image.check(side - inset, mixed, 0xffffff);
      image.check(side ~/ 2, dot, 0x333333);
      image.check(0, y(check.last), 0xcccccc);
      final disabled = t.renderObject<RenderDiv>(check.last);
      expect(disabled.committedResolvedStyle.textStyle.color, const Color(0xff6d6d6d));
      final mark = find.descendant(of: check.first, matching: find.byType(Row));
      final box = t.widget<Row>(mark).children.first;
      expect(t.getSize(find.byWidget(box)).width * dpr, closeTo(side, .01));
      final text = find.byWidgetPredicate((w) => w is Div && w.child == '选中');
      final spacing = t.getTopLeft(text).dx - t.getTopRight(find.byWidget(box)).dx;
      expect(spacing * dpr, closeTo(gap, .01));
    });
  }

  testWidgets('移动到标签时标记一起变蓝，按下呈浅蓝底；取消不改变值或替换业务标签', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(300, 120);
    addTearDown(t.view.reset);
    final key = GlobalKey();
    final value = ValueNotifier(false);
    addTearDown(value.dispose);
    final label = GlobalKey();
    await t.pumpWidget(
      WinStage.build(
        Align(
          alignment: .topLeft,
          child: RepaintBoundary(
            key: key,
            child: Checkbox.toggle(
              modelValue: value,
              label: SizedBox(key: label, width: 100, height: 20),
            ),
          ),
        ),
        width: 300,
      ),
    );
    await t.pumpAndSettle();
    final mouse = await t.createGesture(kind: .mouse);
    await mouse.addPointer(location: const .new(265, 109));
    addTearDown(mouse.removePointer);
    final target = t.getCenter(find.byKey(label));
    final node = t.renderObject(find.byKey(label));
    Future<void> sample(int edge, int paper) async {
      await t.pumpAndSettle();
      final image = await Pixels.read(t, key);
      image.check(0, 12, edge);
      image.check(6, 12, paper);
      expect(t.renderObject(find.byKey(label)), same(node));
    }

    await sample(0x333333, 0xffffff);
    await mouse.moveTo(target);
    await sample(0x0078d7, 0xffffff);
    await mouse.down(target);
    await sample(0x005499, 0xcce4f7);
    await mouse.cancel();
    expect(value.value, isFalse);
    await sample(0x333333, 0xffffff);
    await mouse.moveTo(const .new(265, 109));
    await t.pump();
    await mouse.moveTo(target);
    await sample(0x0078d7, 0xffffff);
  });
}
