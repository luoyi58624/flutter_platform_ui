import 'package:core_widgets/cores.dart' show Div, Popup;
import 'package:core_widgets/flutter_widgets.dart';
import 'package:flutter/services.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:win_ui/win_ui.dart';

import '../support/stage.dart';

void main() {
  const choices = [
    SelectOption(value: 5, label: '5 分钟'),
    SelectOption(value: 10, label: '10 分钟', disabled: true),
    SelectOption(value: 15, label: '15 分钟'),
    SelectOption(value: 30, label: '30 分钟'),
  ];
  Finder option(int i) => find.byKey(ValueKey(i));
  Finder caption(String title) => find.byWidgetPredicate((w) => w is Div && w.child == title);

  testWidgets('Fluent 组合框默认紧贴下沿等宽展开，指针选项与清除各提交一次', (t) async {
    final updates = <int?>[];
    final opens = <bool>[];
    final model = ValueNotifier<int?>(5);
    addTearDown(model.dispose);
    await t.pumpWidget(
      WinStage.build(
        WinComboBox(
          options: choices,
          modelValue: model,
          clearable: true,
          placeholder: '选择时间',
          onChanged: updates.add,
          onOpenChanged: opens.add,
        ),
        width: 180,
        fluent: true,
      ),
    );
    await t.pumpAndSettle();
    final button = find.byType(WinComboBox<int>);
    final rect = t.getRect(button);
    expect(rect.size, const Size(180, 32));
    expect(caption('5 分钟'), findsOne);
    await t.tap(button);
    await t.pumpAndSettle();
    expect(opens, [true]);
    final panel = Popup.of(t.element(option(5))).geometry!.panelRect;
    expect(panel.topLeft, rect.bottomLeft);
    expect(panel.width, rect.width);
    expect(button.hitTestable(), findsOne);
    expect(t.getRect(option(10)).top - t.getRect(option(5)).top, closeTo(32, .1));
    expect(t.getRect(caption('15 分钟')).left - rect.left, closeTo(12, 1));
    await t.tap(option(10));
    await t.pumpAndSettle();
    expect(updates, isEmpty);
    await t.tap(option(15));
    await t.pumpAndSettle();
    expect(updates, [15]);
    expect(opens, [true, false]);
    expect(model.value, 15);
    final clear = find.byWidgetPredicate((w) => w is WinIcon && w.symbol == .close);
    await t.tapAt(t.getCenter(clear));
    await t.pumpAndSettle();
    expect(model.value, isNull);
    expect(updates, [15, null]);
    expect(opens, [true, false]);
    expect(caption('选择时间'), findsOne);
  });

  testWidgets('底部空间不足时向上限高，RTL 宽面板沿右侧对齐且键盘能到达首尾', (t) async {
    t.view.devicePixelRatio = 1;
    t.view.physicalSize = const .new(400, 120);
    addTearDown(t.view.reset);
    await t.pumpWidget(
      WinStage.build(
        const Column(
          mainAxisAlignment: .end,
          crossAxisAlignment: .stretch,
          children: [WinComboBox<int>(options: choices, value: 30, menuWidth: 240)],
        ),
        width: 188,
        rtl: true,
      ),
    );
    final field = find.byType(WinComboBox<int>);
    await t.tap(field);
    await t.pumpAndSettle();
    final panel = Popup.of(t.element(option(30))).geometry!.panelRect;
    expect(panel.bottomRight, t.getRect(field).topRight);
    expect(panel.width, 240);
    expect(panel.top, greaterThanOrEqualTo(0));
    expect(panel.height, lessThan(choices.length * 24));
    expect(option(30).hitTestable(), findsOne);
    await t.sendKeyEvent(.home);
    await t.pumpAndSettle();
    expect(option(5).hitTestable(), findsOne);
    expect(Popup.of(t.element(option(5))).geometry!.panelRect, panel);
  });

  testWidgets('显式指定居中时保留覆盖式面板', (t) async {
    await t.pumpWidget(WinStage.build(const WinComboBox<int>(options: choices, placement: .center, value: 5)));
    final field = find.byType(WinComboBox<int>);
    await t.tap(field);
    await t.pumpAndSettle();
    expect(Popup.of(t.element(option(5))).geometry!.panelRect.center, t.getCenter(field));
  });

  testWidgets('经典文件类型组合框采用 24 像素紧凑行，能在原控件下方展开', (t) async {
    await t.pumpWidget(
      WinStage.build(const WinComboBox<int>(options: choices, placement: .bottomStart, value: 5), width: 188),
    );
    await t.pumpAndSettle();
    final field = find.byType(WinComboBox<int>);
    expect(t.getSize(field), const Size(188, 24));
    await t.tap(field);
    await t.pumpAndSettle();
    expect(t.getTopLeft(option(5)).dy, greaterThanOrEqualTo(t.getBottomLeft(field).dy));
    expect(t.getTopLeft(option(10)).dy - t.getTopLeft(option(5)).dy, closeTo(24, .1));
    await t.tap(option(15));
    await t.pumpAndSettle();
    expect(caption('15 分钟'), findsOne);
  });

  testWidgets('F4、Alt+方向、Esc、键盘确认与跳过禁用候选', (t) async {
    final changes = <int?>[];
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await t.pumpWidget(
      WinStage.build(
        WinComboBox(options: choices, focusNode: focus, autofocus: true, value: 5, onChanged: changes.add),
      ),
    );
    await t.pumpAndSettle();
    Future<void> key(LogicalKeyboardKey key, {bool alt = false}) async {
      if (alt) await t.sendKeyDownEvent(LogicalKeyboardKey.altLeft);
      await t.sendKeyEvent(key);
      if (alt) await t.sendKeyUpEvent(LogicalKeyboardKey.altLeft);
      await t.pumpAndSettle();
    }

    await key(.f4);
    expect(option(30), findsOne);
    await key(.arrowDown);
    await key(.escape);
    expect(changes, isEmpty);
    expect(option(30), findsNothing);
    await key(.arrowDown, alt: true);
    expect(option(30), findsOne);
    await key(.arrowDown);
    await key(.enter);
    expect(changes, [15]);
    expect(focus.hasPrimaryFocus, isTrue);
    await key(.f4);
    await key(.arrowUp, alt: true);
    expect(option(30), findsNothing);
    expect(changes, [15]);
  });

  testWidgets('可搜索组合框组字不提交，中文确认过滤后 Enter 提交，焦点不进入浮层', (t) async {
    final changes = <String?>[];
    final focus = FocusNode();
    addTearDown(focus.dispose);
    await t.pumpWidget(
      WinStage.build(
        WinComboBox<String>(
          options: const [
            SelectOption(value: 'en', label: '英语'),
            SelectOption(value: 'zh', label: '简体中文'),
            SelectOption(value: 'ja', label: '日语'),
          ],
          focusNode: focus,
          searchable: true,
          clearable: true,
          onChanged: changes.add,
        ),
        dark: true,
        fluent: true,
      ),
    );
    await t.tap(find.byType(WinInput));
    await t.pumpAndSettle();
    expect(focus.hasPrimaryFocus, isTrue);
    t.testTextInput.updateEditingValue(
      const TextEditingValue(
        text: 'zhong',
        selection: TextSelection.collapsed(offset: 5),
        composing: TextRange(start: 0, end: 5),
      ),
    );
    await t.pumpAndSettle();
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(changes, isEmpty);
    t.testTextInput.enterText('中文');
    await t.pumpAndSettle();
    expect(find.byKey(const ValueKey('zh')), findsOne);
    expect(find.byKey(const ValueKey('en')), findsNothing);
    await t.sendKeyEvent(.enter);
    await t.pumpAndSettle();
    expect(changes, ['zh']);
    expect(focus.hasPrimaryFocus, isTrue);
    expect(find.byKey(const ValueKey('zh')), findsNothing);
  });

  testWidgets('超长列表只创建可见候选，大字号 RTL 依然准确揭示最后一项', (t) async {
    final changes = <int?>[];
    await t.pumpWidget(
      WinStage.build(
        WinComboBox<int>(
          options: List.generate(1000, (i) => SelectOption(value: i, label: 'Windows 设备 $i')),
          onChanged: changes.add,
          autofocus: true,
          menuMaxHeight: 163,
        ),
        width: 145,
        scale: 1.8,
        rtl: true,
      ),
    );
    await t.pumpAndSettle();
    await t.sendKeyEvent(.space);
    await t.pumpAndSettle();
    expect(option(999), findsNothing);
    expect(t.getSize(option(0)).height, greaterThan(36));
    await t.sendKeyEvent(.end);
    await t.pumpAndSettle();
    expect(option(999).hitTestable(), findsOne);
    expect(option(0), findsNothing);
    await t.tap(option(999));
    await t.pumpAndSettle();
    expect(changes, [999]);
  });

  testWidgets('多选的数量、不可变初值及只读切换均沿用表单控制', (t) async {
    final changes = <List<int>>[];
    const initial = [5];
    Widget field(bool readOnly) => WinStage.build(
      WinComboBox<int>.multi(
        options: choices,
        values: initial,
        onValuesChanged: changes.add,
        min: 1,
        max: 2,
        readOnly: readOnly,
      ),
    );
    await t.pumpWidget(field(false));
    await t.pumpAndSettle();
    await t.tap(find.byType(WinComboBox<int>));
    await t.pumpAndSettle();
    await t.tap(option(15));
    await t.pumpAndSettle();
    expect(changes.single, [5, 15]);
    await t.tap(option(30));
    await t.pumpAndSettle();
    expect(changes, hasLength(1));
    await t.tap(option(5));
    await t.pumpAndSettle();
    expect(changes.last, [15]);
    await t.pumpWidget(field(true));
    await t.pumpAndSettle();
    expect(option(15), findsNothing);
    expect(initial, [5]);
    await t.tap(find.byType(WinComboBox<int>));
    await t.pumpAndSettle();
    expect(option(5), findsNothing);
  });
}
