import 'package:core_widgets/cores.dart' show Div, Text;
import 'package:flutter/gestures.dart' show PointerDeviceKind;
import 'package:flutter/widgets.dart' hide Text;
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/text.dart';
import '../support/stage.dart';

void main() {
  testWidgets('组合按钮中的内核文字和图标跟随强调底色及禁用状态', (t) async {
    const content = Row(mainAxisSize: MainAxisSize.min, children: [WinIcon(.add), Text('新建事件')]);
    Future<Color?> color({bool dark = false, bool disabled = false}) async {
      await t.pumpWidget(
        WinStage.build(
          WinButton(primary: true, disabled: disabled, child: content),
          fluent: true,
          dark: dark,
        ),
      );
      await t.pumpAndSettle();
      final text = Div.of(t.element(find.winText('新建事件'))).textStyle;
      final icons = find.byType(WinIcon);
      expect(t.widget<WinIcon>(icons).effectiveColor(t.element(icons)), text.color);
      return text.color;
    }

    expect(await color(), const Color(0xffffffff));
    expect(await color(dark: true), const Color(0xff101010));
    expect(await color(disabled: true), isNot(const Color(0xffffffff)));
  });

  Finder indicator(double width, double height) =>
      find.byWidgetPredicate((w) => w is Div && w.style?.width == width && w.style?.height == height);

  testWidgets('现代作用域复现设置页控件尺寸；局部退出和嵌入经典窗口不改变外层密度', (t) async {
    const compact = Key('compact');
    await t.pumpWidget(
      WinStage.build(
        const Column(
          mainAxisSize: MainAxisSize.min,
          crossAxisAlignment: CrossAxisAlignment.start,
          children: [
            WinInput(placeholder: '查找设置'),
            WinButton(child: '确定'),
            WinCheckbox(label: '通知', value: true),
            WinRadio(label: '默认', value: true),
            WinSwitch(label: '开', value: true),
            WinFluent(
              enabled: false,
              child: WinButton(key: compact, child: '取消'),
            ),
          ],
        ),
        fluent: true,
        components: const .new(win7: true),
      ),
    );
    await t.pumpAndSettle();
    expect(t.getSize(find.byType(WinInput)).height, 32);
    expect(t.getSize(find.byType(WinButton).first).height, 32);
    expect(t.getSize(find.byKey(compact)).height, 24);
    expect(indicator(20, 20), findsNWidgets(2));
    expect(indicator(44, 20), findsOne);
    expect(indicator(10, 10), findsOne);
    final thumb = t.getRect(indicator(10, 10));
    final track = t.getRect(indicator(44, 20));
    expect(thumb.size, const Size.square(10));
    expect(thumb.center.dy, track.center.dy);
    expect(track.right - thumb.right, closeTo(5, .1));
    expect(track.height, 20);
  });

  for (final rtl in [false, true]) {
    testWidgets('开关仅轨道响应拖动，跟手预览、回拖、取消与单击在 RTL=$rtl 下方向正确', (t) async {
      final updates = <bool>[];
      final value = ValueNotifier(false);
      addTearDown(value.dispose);
      await t.pumpWidget(
        WinStage.build(
          Align(
            alignment: Alignment.centerLeft,
            child: WinSwitch(label: '夜间模式', modelValue: value, onChanged: updates.add),
          ),
          rtl: rtl,
          dark: rtl,
          fluent: true,
        ),
      );
      await t.pumpAndSettle();
      final track = t.getRect(indicator(44, 20));
      Offset thumb() => t.getCenter(indicator(10, 10));
      final sign = rtl ? -1.0 : 1.0;
      final start = thumb();
      expect((track.center.dx - start.dx) * sign, closeTo(12, .1));
      final gesture = await t.startGesture(start, kind: PointerDeviceKind.mouse);
      await gesture.moveBy(Offset(8 * sign, 0));
      await t.pumpAndSettle();
      expect((thumb().dx - start.dx) * sign, closeTo(8, .1));
      expect(value.value, isFalse);
      await gesture.moveBy(Offset(12 * sign, 0));
      await gesture.cancel();
      await t.pumpAndSettle();
      expect(thumb(), start);
      expect(updates, isEmpty);
      final slide = await t.startGesture(start, kind: PointerDeviceKind.mouse);
      await slide.moveBy(Offset(15 * sign, 0));
      await slide.moveBy(Offset(-10 * sign, 0));
      await slide.up();
      await t.pumpAndSettle();
      expect(value.value, isFalse);
      expect(thumb(), start);
      final finger = await t.startGesture(start);
      await finger.moveBy(Offset(16 * sign, 0));
      await finger.up();
      await t.pumpAndSettle();
      expect(updates, [true]);
      expect((thumb().dx - start.dx) * sign, closeTo(24, .1));
      final title = find.byWidgetPredicate((w) => w is Div && w.child == '夜间模式');
      await t.dragFrom(t.getCenter(title), Offset(70 * sign, 0));
      await t.pumpAndSettle();
      expect(updates, [true]);
      await t.tapAt(t.getCenter(title));
      await t.pumpAndSettle();
      expect(updates, [true, false]);
    });
  }

  testWidgets('文字放大后输入框与按钮随行高扩展，按下无动画时开关一次完成', (t) async {
    await t.pumpWidget(
      WinStage.build(
        const Column(
          mainAxisSize: .min,
          children: [
            WinInput(placeholder: '查找设置'),
            WinButton(child: '确认'),
            WinSwitch(),
          ],
        ),
        scale: 2,
        fluent: true,
        animations: false,
      ),
    );
    await t.pumpAndSettle();
    expect(t.getSize(find.byType(WinInput)).height, greaterThan(42));
    expect(t.getSize(find.byType(WinButton)).height, greaterThan(34));
    await t.tap(find.byType(WinSwitch));
    await t.pump();
    expect(t.getCenter(indicator(10, 10)).dx, greaterThan(t.getCenter(indicator(44, 20)).dx));
  });
}
