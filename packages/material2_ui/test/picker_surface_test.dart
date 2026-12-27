import 'dart:ui' as ui;

import 'package:flutter/rendering.dart' show RenderRepaintBoundary;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:material2_ui/material2_ui.dart';
import 'package:material_ui/material_ui.dart' as material show CalendarDatePicker;

import 'support/host.dart';

void main() {
  double contrast(Color ink, Color surface) {
    final a = Color.alphaBlend(ink, surface).computeLuminance() + .05;
    final b = surface.computeLuminance() + .05;
    return a > b ? a / b : b / a;
  }

  Widget host(GlobalKey frame, Widget child, Brightness brightness, Color primary) {
    final vars = <Object, Object>{ThemeType.primary: primary};
    return RepaintBoundary(
      key: frame,
      child: M2TestHost.build(
        ComponentProvider(
          components: const M2Components(),
          style: Style(
            vars: vars,
            onDark: Style(vars: vars),
          ),
          child: child,
        ),
        brightness: brightness,
        direction: .rtl,
      ),
    );
  }

  /// 从最终合成的画面取色，不能把半透明主色当成不透明色，也不能漏掉画布上相交的笔画。
  Future<List<Color>> sample(WidgetTester tester, GlobalKey key, List<Offset> points) async {
    final node = key.currentContext!.findRenderObject()! as RenderRepaintBoundary;
    final pixels = <Color>[];
    await tester.runAsync(() async {
      final image = await node.toImage();
      try {
        final bytes = (await image.toByteData(format: ui.ImageByteFormat.rawRgba))!;
        for (final point in points) {
          final index = 4 * (point.dy.floor() * image.width + point.dx.floor());
          pixels.add(Color.fromARGB(255, bytes.getUint8(index), bytes.getUint8(index + 1), bytes.getUint8(index + 2)));
        }
      } finally {
        image.dispose();
      }
    });
    return pixels;
  }

  final dial = find.byKey(const ValueKey('time-dial'));
  final plus = find.byKey(const ValueKey('time-increase'));
  Finder part(int index) => find.byKey(ValueKey('time-part-$index'));
  Finder header(int height) => find.byWidgetPredicate((w) => w is Div && w.style?.minHeight == height);

  testWidgets('指针、轴心、圆点同色且与表盘可辨，标题和选中数字按实际合成色保持可读', (tester) async {
    for (final (mode, primary) in const [
      (Brightness.light, Color(0xff6200ee)),
      (Brightness.dark, Color(0xff9c27b0)),
      (Brightness.light, Color(0x646200ee)),
      (Brightness.light, Color(0xffffd600)),
      (Brightness.dark, Color(0xff302c43)),
    ]) {
      final frame = GlobalKey();
      final key = GlobalKey<TimePickerState>();
      await tester.pumpWidget(host(frame, M2TimePicker(key: key, value: const Duration(hours: 9)), mode, primary));
      final pending = key.currentState!.open();
      await tester.pumpAndSettle();
      final clock = tester.getRect(dial);
      final center = clock.center;
      final radius = clock.width / 2;
      final title = header(96);
      expect(Div.of(tester.element(title)).primary, primary);
      final pixels = await sample(tester, frame, [
        tester.getTopLeft(title) + const Offset(12, 12),
        center + Offset(0, .2 * radius),
        center - Offset(.16 * radius, 0),
        center,
        center + Offset(-.82 * radius, .12 * radius),
      ]);
      final [bg, face, hand, hub, dot] = pixels;
      expect(contrast(hand, face), greaterThanOrEqualTo(3), reason: '$mode $primary $hand on $face');
      expect(hub, hand);
      expect(dot, hand);
      if (primary == const Color(0xff6200ee)) expect(hand, primary);
      for (final i in [0, 1]) {
        final style = tester.widget<Div>(part(i)).style!;
        expect(contrast(style.color!, bg), greaterThanOrEqualTo(4.5), reason: '$mode $primary part $i');
      }
      final selected = find.descendant(of: dial, matching: find.byWidgetPredicate((w) => w is Div && w.child == '09'));
      expect(contrast(tester.widget<Div>(selected).style!.color!, dot), greaterThanOrEqualTo(4.5));
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(await pending, isNull);
    }
  });

  testWidgets('标题加减键有圆形悬停和按压反馈，释放只更新一次并在边界禁用', (tester) async {
    final key = GlobalKey<TimePickerState>();
    final frame = GlobalKey();
    await tester.pumpWidget(
      host(
        frame,
        M2TimePicker(key: key, value: const Duration(hours: 9), max: const Duration(hours: 10)),
        .light,
        const Color(0x646200ee),
      ),
    );
    final pending = key.currentState!.open();
    await tester.pumpAndSettle();
    final center = tester.getCenter(plus);
    Future<List<Color>> read() => sample(tester, frame, [center + const Offset(13, 12), center + const Offset(22, 22)]);
    final idle = await read();
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(center);
    await tester.pumpAndSettle();
    final hover = await read();
    await mouse.down(center);
    await tester.pump(const Duration(milliseconds: 160));
    final pressed = await read();
    expect(hover.first, isNot(idle.first));
    expect(pressed.first, isNot(hover.first));
    expect(pressed.last, idle.last);
    expect(tester.widget<Div>(part(0)).semantics!.properties.value, '09');
    await mouse.up();
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(plus).disabled, isTrue);
    expect(tester.widget<Div>(part(0)).semantics!.properties.value, '10');
    expect(await read(), idle);
    await mouse.removePointer();
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(await pending, isNull);
  });

  testWidgets('双圈预览只命中可选值：悬停不改草稿，按下可取消，释放才切到分钟', (tester) async {
    final key = GlobalKey<TimePickerState>();
    final frame = GlobalKey();
    await tester.pumpWidget(
      host(
        frame,
        M2TimePicker(
          key: key,
          value: const Duration(hours: 9),
          min: const Duration(hours: 8),
          max: const Duration(hours: 18),
        ),
        .dark,
        const Color(0xffb9a5ff),
      ),
    );
    final pending = key.currentState!.open();
    await tester.pumpAndSettle();
    final clock = tester.getRect(dial);
    final radius = clock.width / 2;
    final inner = clock.center + Offset(radius * .5, 0); // 15 点
    final outer = clock.center + Offset(radius * .82, 0); // 3 点，不可用
    Future<List<Color>> read() =>
        sample(tester, frame, [inner + Offset(0, radius * .1), outer + Offset(0, radius * .1)]);
    final idle = await read();
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(inner);
    await tester.pump();
    final hover = await read();
    expect(hover.first, isNot(idle.first));
    expect(hover.last, idle.last);
    await mouse.moveTo(outer);
    await tester.pump();
    expect(await read(), idle);
    await mouse.removePointer();

    final touch = await tester.startGesture(inner);
    await tester.pump();
    final pressed = await read();
    expect(pressed.first, isNot(anyOf(hover.first, idle.first)));
    expect(pressed.last, idle.last);
    await touch.cancel();
    await tester.pumpAndSettle();
    expect(await read(), idle);
    expect(tester.widget<Div>(part(0)).semantics!.properties.value, '09');
    await tester.tapAt(inner);
    await tester.pumpAndSettle();
    expect(tester.widget<Div>(part(0)).semantics!.properties.value, '15');
    expect(tester.widget<Div>(part(1)).selected, isTrue);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(await pending, isNull);
  });

  testWidgets('RTL 双倍字号：两位日期不贴圆边，年份首屏区分选中、可选和补位年份', (tester) async {
    tester.view.devicePixelRatio = 1;
    tester.view.physicalSize = const Size(280, 760);
    tester.platformDispatcher.textScaleFactorTestValue = 2;
    addTearDown(tester.view.reset);
    addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
    final frame = GlobalKey();
    final key = GlobalKey<DatePickerState>();
    await tester.pumpWidget(
      host(
        frame,
        M2DatePicker(key: key, value: DateTime(2028, 2, 26), min: DateTime(2027), max: DateTime(2029, 12, 31)),
        .light,
        const Color(0x646200ee),
      ),
    );
    final pending = key.currentState!.open();
    await tester.pumpAndSettle();
    final title = header(100);
    final calendar = tester.getRect(find.byType(material.CalendarDatePicker));
    final day = find.text('26').last;
    final selected = tester.getRect(day);
    final cell = (tester.getCenter(find.text('25').last) - selected.center).dx;
    expect(cell, greaterThan(32));
    expect(selected.width, lessThanOrEqualTo(cell - 3));
    expect(selected.height, lessThan(cell));
    final [bg, surface, accent] = await sample(tester, frame, [
      tester.getTopLeft(title) + const Offset(8, 8),
      calendar.topLeft + const Offset(4, 4),
      selected.center + const Offset(0, 13),
    ]);
    expect(contrast(tester.widget<Div>(title).style!.color!, bg), greaterThanOrEqualTo(4.5));
    expect(contrast(accent, surface), greaterThanOrEqualTo(3));
    expect(contrast(tester.widget<Text>(day).style!.color!, accent), greaterThanOrEqualTo(4.5));
    final mouse = await tester.createGesture(kind: ui.PointerDeviceKind.mouse);
    await mouse.addPointer(location: Offset.zero);
    await mouse.moveTo(selected.center);
    await tester.pumpAndSettle();
    for (final press in [false, true]) {
      if (press) {
        await mouse.down(selected.center);
        await tester.pump();
        await tester.pump(const Duration(milliseconds: 180));
      }
      final active = (await sample(tester, frame, [selected.center + const Offset(0, 13)])).single;
      expect(active, isNot(accent));
      expect(contrast(active, surface), greaterThanOrEqualTo(3));
      expect(contrast(tester.widget<Text>(day).style!.color!, active), greaterThanOrEqualTo(4.5));
    }
    await mouse.up();
    await mouse.removePointer();
    await tester.pumpAndSettle();
    await tester.tap(find.text('2028-02'));
    await tester.pumpAndSettle();
    final year = find.text('2028');
    final legal = find.text('2027');
    final disabled = find.text('2024');
    expect(year.hitTestable(), findsOneWidget);
    final yearBox = tester.getRect(year);
    expect(yearBox.height, lessThan(40));
    final yearFill = (await sample(tester, frame, [yearBox.center + const Offset(0, 17)])).single;
    expect(yearFill, accent);
    expect(tester.widget<Text>(disabled).style!.color!.a, lessThan(tester.widget<Text>(legal).style!.color!.a));
    await tester.tap(legal);
    await tester.pumpAndSettle();
    expect(find.text('2027-02'), findsOneWidget);
    await tester.sendKeyEvent(LogicalKeyboardKey.escape);
    await tester.pumpAndSettle();
    expect(await pending, isNull);
  });
}
