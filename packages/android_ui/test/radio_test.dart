import 'package:android_ui/src/core.dart';
import 'package:core_widgets/base_widgets.dart' show Radio;
import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final controls = find.descendant(
    of: find.byType(Radio),
    matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.enabled != null),
  );
  Finder label(String text) => find.byWidgetPredicate((w) => w is Div && w.child == text);

  testWidgets('组内只有一个 Tab 入口，方向键按阅读顺序跳过禁用项，改选与失焦都不重复提交', (tester) async {
    for (final rtl in [false, true]) {
      final nodes = List.generate(6, (_) => FocusNode());
      for (final node in nodes) {
        addTearDown(node.dispose);
      }
      final selected = ValueNotifier<int?>(3);
      addTearDown(selected.dispose);
      final groupChanges = <int?>[], itemChanges = <int>[];
      await tester.pumpWidget(
        AndroidTestHost.build(
          Row(
            mainAxisSize: .min,
            children: [
              AndroidButton(focusNode: nodes.first, child: '前', onTap: (_) {}),
              AndroidRadioGroup<int>(
                modelValue: selected,
                onChanged: groupChanges.add,
                child: Row(
                  mainAxisSize: .min,
                  children: [
                    for (int i = 1; i <= 4; i++)
                      AndroidRadio<int>(
                        value: i,
                        disabled: i == 2,
                        focusNode: nodes[i],
                        label: '项$i',
                        onChanged: itemChanges.add,
                      ),
                  ],
                ),
              ),
              AndroidButton(focusNode: nodes.last, child: '后', onTap: (_) {}),
            ],
          ),
          direction: rtl ? .rtl : .ltr,
        ),
      );
      Future<void> press(LogicalKeyboardKey key, int index) async {
        await tester.sendKeyEvent(key);
        await tester.pumpAndSettle();
        expect(nodes.indexWhere((n) => n.hasPrimaryFocus), index, reason: '$key rtl=$rtl');
      }

      nodes.first.requestFocus();
      await tester.pump();
      await press(LogicalKeyboardKey.tab, 3);
      expect(groupChanges, isEmpty);
      await press(rtl ? LogicalKeyboardKey.arrowRight : LogicalKeyboardKey.arrowLeft, 1);
      await press(LogicalKeyboardKey.arrowUp, 4);
      await press(rtl ? LogicalKeyboardKey.arrowLeft : LogicalKeyboardKey.arrowRight, 1);
      await press(LogicalKeyboardKey.arrowDown, 3);
      await press(LogicalKeyboardKey.tab, 5);
      expect(selected.value, 3);
      expect(groupChanges, [1, 4, 1, 3]);
      expect(itemChanges, groupChanges);
      selected.value = 2;
      await tester.pumpAndSettle();
      await tester.sendKeyDownEvent(LogicalKeyboardKey.shiftLeft);
      await press(LogicalKeyboardKey.tab, 1);
      await tester.sendKeyUpEvent(LogicalKeyboardKey.shiftLeft);
      expect(selected.value, 2, reason: '进入选中项已禁用的组只移动焦点');
      expect(nodes.map((n) => n.skipTraversal), everyElement(isFalse));
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('可取消组：单项绕回不清空，空格松开才取消；普通开关仍独立参与遍历', (tester) async {
    final choice = ValueNotifier<String?>('甲');
    addTearDown(choice.dispose);
    final toggle = FocusNode();
    addTearDown(toggle.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidRadioGroup<String>(
          required: false,
          modelValue: choice,
          child: Column(
            mainAxisSize: .min,
            children: [
              const AndroidRadio<String>(label: '甲'),
              const AndroidRadio<String>(label: '乙', disabled: true),
              AndroidRadio<bool>.toggle(label: '独立', focusNode: toggle),
            ],
          ),
        ),
      ),
    );
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    await tester.sendKeyEvent(LogicalKeyboardKey.arrowDown);
    await tester.pumpAndSettle();
    expect(choice.value, '甲');
    expect(toggle.hasFocus, isFalse);
    await tester.sendKeyDownEvent(LogicalKeyboardKey.space);
    await tester.pump();
    expect(choice.value, '甲');
    await tester.sendKeyUpEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(choice.value, isNull);
    await tester.sendKeyEvent(LogicalKeyboardKey.tab);
    await tester.pumpAndSettle();
    expect(toggle.hasPrimaryFocus, isTrue);
  });

  testWidgets('纯标记保留默认热区，32 宽的紧约束中完整居中且边缘可点击', (tester) async {
    for (final side in [null, 32.0]) {
      final changes = <bool>[];
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox.square(
            dimension: side,
            child: AndroidRadio<bool>.toggle(onChanged: changes.add),
          ),
          direction: .rtl,
        ),
      );
      final target = tester.getRect(find.byType(Radio));
      final glyph = tester.getRect(find.byWidgetPredicate((w) => w is Div && w.child is IconData));
      expect(target.size, Size.square(side ?? 48));
      expect(glyph.size, Size.square(side ?? 40));
      expect(glyph.center, target.center);
      await tester.tapAt(target.topLeft + const Offset(2, 2));
      await tester.pumpAndSettle();
      expect(changes, [true]);
      await tester.pumpWidget(const SizedBox());
    }
  });

  testWidgets('单选组沿用业务值，点击文字互斥，required=false 可取消', (tester) async {
    final value = ValueNotifier<String?>('中号');
    addTearDown(value.dispose);
    Widget host(bool required) => AndroidTestHost.build(
      AndroidRadioGroup<String>(
        modelValue: value,
        required: required,
        child: Row(
          mainAxisSize: .min,
          children: [
            AndroidRadio<String>(label: '小号'),
            AndroidRadio<String>(label: '中号'),
            AndroidRadio<String>(value: 'large', label: '大号', disabled: true),
          ],
        ),
      ),
    );
    await tester.pumpWidget(host(true));
    expect(tester.getSize(find.byType(AndroidRadio<String>).first).height, 48);
    await tester.tap(label('小号'));
    await tester.pumpAndSettle();
    expect(value.value, '小号');
    expect(tester.widgetList<Radio>(find.byType(Radio)).map((r) => r.value), [true, false, false]);
    await tester.tap(label('大号'), warnIfMissed: false);
    expect(value.value, '小号');
    await tester.pumpWidget(host(false));
    await tester.tap(label('小号'));
    await tester.pumpAndSettle();
    expect(value.value, isNull);
  });

  testWidgets('布尔模式双向绑定，空格与读屏复用同一动作，禁用时无动作', (tester) async {
    final model = ValueNotifier(false);
    final focus = FocusNode();
    addTearDown(model.dispose);
    addTearDown(focus.dispose);
    Widget host(bool disabled) => AndroidTestHost.build(
      AndroidRadio<bool>.toggle(label: '独立选择', modelValue: model, disabled: disabled, focusNode: focus),
    );
    await tester.pumpWidget(host(false));
    focus.requestFocus();
    await tester.pump();
    await tester.sendKeyEvent(LogicalKeyboardKey.space);
    await tester.pumpAndSettle();
    expect(model.value, isTrue);
    final semantics = tester.renderObject<RenderDiv>(controls).semantics!.properties;
    expect(semantics.toggled, isTrue);
    semantics.onTap!();
    await tester.pumpAndSettle();
    expect(model.value, isFalse);
    await tester.pumpWidget(host(true));
    expect(tester.renderObject<RenderDiv>(controls).semantics!.properties.onTap, isNull);
    model.value = true;
    await tester.pump();
    expect(tester.renderObject<RenderDiv>(controls).semantics!.properties.toggled, isTrue);
  });

  testWidgets('点击长标签时波纹仍以标记中心扩散，主题与 RTL 保持正确', (tester) async {
    for (final direction in TextDirection.values) {
      await tester.pumpWidget(
        AndroidTestHost.build(
          AndroidRadio<bool>.toggle(label: '点击这一段长标签', size: 26),
          direction: direction,
          brightness: .dark,
        ),
      );
      final icon = find.byWidgetPredicate((w) => w is Div && w.child is IconData);
      final marker = tester.getCenter(icon);
      final gesture = await tester.startGesture(tester.getCenter(label('点击这一段长标签')));
      await tester.pump(Duration(milliseconds: 100));
      final wave = find.byWidgetPredicate(
        (w) => w is Div && w.style?.bgColor != null && (w.style?.animation?.isNotEmpty ?? false),
      );
      expect(wave, findsOneWidget);
      expect((tester.getCenter(wave) - marker).distance, lessThan(1));
      await gesture.up();
      await tester.pumpAndSettle();
    }
  });

  testWidgets('同帧改选只由分组确定最终值，读屏报告互斥而不是开关', (tester) async {
    final model = ValueNotifier<String?>('A');
    addTearDown(model.dispose);
    await tester.pumpWidget(
      AndroidTestHost.build(
        AndroidRadioGroup<String>(
          modelValue: model,
          child: const Row(
            mainAxisSize: .min,
            children: [
              AndroidRadio<String>(label: 'A'),
              AndroidRadio<String>(label: 'B'),
              AndroidRadio<String>(label: 'C'),
            ],
          ),
        ),
      ),
    );
    final items = tester.renderObjectList<RenderDiv>(controls).toList();
    items[1].semantics!.properties.onTap!();
    items[2].semantics!.properties.onTap!();
    await tester.pumpAndSettle();
    expect(model.value, 'C');
    expect(items.map((item) => item.semantics!.properties.checked), [false, false, true]);
    for (final item in items) {
      expect(item.semantics!.properties.inMutuallyExclusiveGroup, isTrue);
      expect(item.semantics!.properties.toggled, isNull);
    }
  });
}
