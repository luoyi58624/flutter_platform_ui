import 'package:core_widgets/cores.dart' show Div;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  const choices = <SelectOption<int>>[
    .new(value: 1, label: '第一项'),
    .new(value: 2, label: '第二项', disabled: true),
    .new(value: 3, label: '第三项'),
    .new(value: 4, label: '第四项'),
  ];
  Finder item(int index) => find.byKey(ValueKey(index));
  Div mark(WidgetTester t, int index) => t.widget<Div>(
    find.descendant(
      of: item(index),
      matching: find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.inMutuallyExclusiveGroup == true),
    ),
  );
  Future<void> key(WidgetTester t, LogicalKeyboardKey key) async {
    await t.sendKeyEvent(key);
    await t.pumpAndSettle();
  }

  testWidgets('单选组只有一个 Tab 停点，方向键循环越过禁用项，空格按需取消', (t) async {
    final before = FocusNode(), after = FocusNode();
    addTearDown(before.dispose);
    addTearDown(after.dispose);
    final value = ValueNotifier<int?>(3);
    addTearDown(value.dispose);
    final calls = <int?>[];
    await t.pumpWidget(
      WinStage.build(
        Column(
          mainAxisSize: .min,
          children: [
            WinCommandButton(child: '上一个', focusNode: before, onPressed: () {}),
            WinRadioButtons<int>(options: choices, required: false, modelValue: value, onChanged: calls.add),
            WinCommandButton(child: '下一个', focusNode: after, onPressed: () {}),
          ],
        ),
      ),
    );
    before.requestFocus();
    await t.pumpAndSettle();
    await key(t, .tab);
    expect(FocusManager.instance.primaryFocus?.context?.widget, same(mark(t, 3)));
    expect(mark(t, 3).semantics!.properties.checked, isTrue);
    expect(mark(t, 2).semantics!.properties.onTap, isNull);
    await key(t, .arrowUp);
    expect(value.value, 1);
    await key(t, .arrowUp);
    expect(value.value, 4);
    await key(t, .space);
    expect(value.value, isNull);
    await key(t, .tab);
    expect(after.hasPrimaryFocus, isTrue);
    expect(calls, [1, 4, null]);
  });

  testWidgets('模型改选只更新前后两项；外部传值、禁用和顺序变化及时同步', (t) async {
    Widget group(int value, {bool disabled = false, bool reverse = false}) => WinStage.build(
      WinRadioButtons<int>(options: reverse ? choices.reversed.toList() : choices, value: value, disabled: disabled),
    );
    await t.pumpWidget(group(1));
    final third = mark(t, 3);
    await t.pumpWidget(group(4));
    await t.pumpAndSettle();
    expect(mark(t, 3), same(third));
    expect(mark(t, 4).semantics!.properties.checked, isTrue);
    expect(mark(t, 1).semantics!.properties.checked, isFalse);
    await t.pumpWidget(group(3, disabled: true, reverse: true));
    await t.pumpAndSettle();
    expect(t.getCenter(item(1)).dy, greaterThan(t.getCenter(item(4)).dy));
    expect(mark(t, 3).semantics!.properties.checked, isTrue);
    expect(mark(t, 3).semantics!.properties.onTap, isNull);
  });

  testWidgets('单选组在大字窄窗中从双列退到单列，标签和控件共用热区', (t) async {
    final model = ValueNotifier<int?>(1);
    addTearDown(model.dispose);
    Widget group(double scale) => WinStage.build(
      WinRadioButtons<int>(options: choices, modelValue: model, maxColumns: 2),
      scale: scale,
      fluent: true,
      width: 300,
    );
    await t.pumpWidget(group(1));
    expect(t.getCenter(item(1)).dy, t.getCenter(item(2)).dy);
    await t.pumpWidget(group(2));
    expect(t.getCenter(item(1)).dy, lessThan(t.getCenter(item(2)).dy));
    await t.tap(item(2));
    await t.pumpAndSettle();
    expect(model.value, 1);
    await t.tapAt(t.getCenter(item(4)));
    await t.pumpAndSettle();
    expect(model.value, 4);
    expect(t.takeException(), isNull);
  });

  testWidgets('选择栏只移动本地视口；窄栏初始化、尾项改选与 RTL 漫游不丢失', (t) async {
    final model = ValueNotifier<int?>(11);
    addTearDown(model.dispose);
    final options = <SelectOption<int>>[
      for (int i = 0; i < 12; i++) .new(value: i, label: '类别$i', leading: const WinIcon(.folder), trailing: '$i'),
    ];
    Widget scene(bool rtl) => WinStage.build(
      WinSelectorBar<int>(options: options, modelValue: model),
      rtl: rtl,
      fluent: true,
      width: 232,
    );
    await t.pumpWidget(scene(false));
    await t.pumpAndSettle();
    expect(item(11).hitTestable(), findsOne);
    expect(t.getRect(item(11)).right, lessThanOrEqualTo(t.getRect(find.byType(WinScrollStrip)).right - 47));
    model.value = 0;
    await t.pumpAndSettle();
    expect(item(0).hitTestable(), findsOne);
    await t.pumpWidget(scene(true));
    await t.pumpAndSettle();
    await t.tap(item(0));
    await t.pumpAndSettle();
    await key(t, .arrowLeft);
    expect(model.value, 1);
    model.value = 11;
    await t.pumpAndSettle();
    expect(item(11).hitTestable(), findsOne);
    expect(t.takeException(), isNull);
  });
}
