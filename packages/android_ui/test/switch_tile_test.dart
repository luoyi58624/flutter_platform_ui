import 'dart:async';

import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';
import 'package:android_ui/src/core.dart';

import 'support/host.dart';

void main() {
  final tile = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.toggled != null);
  final thumb = find.byType(CompositedTransformTarget);
  Finder label(String value) => find.byWidgetPredicate((w) => w is Div && w.child == value);

  for (final rtl in [false, true]) {
    testWidgets('整行只有一个开关语义：标题、说明、滑块、拖动和空格各提交一次 rtl=$rtl', (tester) async {
      final calls = <bool>[];
      final focus = FocusNode();
      addTearDown(focus.dispose);
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox(
            width: 268,
            child: Switch(
              labelBuilder: (indicator) => AndroidListTile(title: '消息', subtitle: '保持同步', trailing: indicator),
              focusNode: focus,
              onChanged: calls.add,
            ),
          ),
          direction: rtl ? .rtl : .ltr,
        ),
      );
      final initial = tester.getCenter(thumb);
      final sign = rtl ? -1.0 : 1.0;
      final node = tester.getSemantics(tile);
      expect(node.getSemanticsData().label, contains('消息'));
      expect(node.getSemanticsData().label, contains('保持同步'));
      expect(node, isSemantics(isButton: false, hasToggledState: true, isToggled: false, hasTapAction: true));
      expect(node.rect.width, 268);
      await tester.tapAt(tester.getCenter(label('消息')));
      await tester.pumpAndSettle();
      expect(tester.getCenter(thumb).dx, initial.dx + sign * 24);
      await tester.tapAt(tester.getCenter(label('保持同步')));
      await tester.pumpAndSettle();
      expect(calls, [true, false]);
      await tester.tapAt(tester.getCenter(thumb));
      await tester.pumpAndSettle();
      expect(calls, [true, false, true]);
      await tester.dragFrom(tester.getCenter(thumb), Offset(-sign * 30, 0));
      await tester.pumpAndSettle();
      expect(tester.getCenter(thumb), initial);
      focus.requestFocus();
      await tester.pump();
      await tester.sendKeyEvent(LogicalKeyboardKey.space);
      await tester.pumpAndSettle();
      expect(tester.getSemantics(tile), isSemantics(isToggled: true, isFocused: true));
      expect(calls, [true, false, true, false, true]);
      // 在指示器内短拖也应识别为拖动，不能等整行点击在抬起时补切换。
      calls.clear();
      for (final distance in [8.0, 12.0, 13.0]) {
        final start = tester.getCenter(thumb);
        final touch = await tester.startGesture(start);
        final delta = Offset(-sign * distance, 0);
        await touch.moveBy(delta);
        await tester.pump();
        expect(tester.getCenter(thumb), start + delta);
        expect(calls, isEmpty);
        await touch.up();
        await tester.pumpAndSettle();
        expect(calls, distance <= 12 ? <bool>[] : [false]);
      }
      expect(tester.getCenter(thumb), initial);
    });
  }

  testWidgets('大字窄行等待确认时按文字或滑块都不重入，禁用后迟到的结果不写值', (tester) async {
    final pending = Completer<void>();
    final calls = <bool>[];
    final model = ValueNotifier(false);
    addTearDown(model.dispose);
    Widget page(bool disabled) => AndroidTestHost.build(
      MediaQuery(
        data: const MediaQueryData(textScaler: TextScaler.linear(1.8)),
        child: SizedBox(
          width: 200,
          child: Switch(
            labelBuilder: (indicator) =>
                AndroidListTile(title: '定时同步', subtitle: '仅在连接无线网络时', disabled: disabled, trailing: indicator),
            modelValue: model,
            disabled: disabled,
            onChanged: (next) {
              calls.add(next);
              return pending.future;
            },
          ),
        ),
      ),
    );
    await tester.pumpWidget(page(false));
    expect(tester.getSize(tile).height, greaterThan(72));
    final center = tester.getCenter(thumb);
    final point = tester.getCenter(label('定时同步'));
    await tester.tapAt(point);
    await tester.pump();
    await tester.tapAt(center);
    await tester.tapAt(point);
    await tester.pump();
    expect(calls, [true]);
    expect(tester.getCenter(thumb), center);
    expect(tester.getSemantics(tile), isSemantics(hasTapAction: false, isEnabled: false));
    await tester.pumpWidget(page(true));
    pending.complete();
    await tester.pumpAndSettle();
    await tester.tapAt(point);
    await tester.pumpAndSettle();
    expect(calls, [true]);
    expect(model.value, isFalse);
  });
}
