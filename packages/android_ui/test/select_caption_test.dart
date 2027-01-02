import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  Finder row(int id) => find.byKey(ValueKey(id));
  String caption(WidgetTester tester, int id) {
    final label = find.descendant(of: row(id), matching: find.byWidgetPredicate((w) => w is Div && w.child is String));
    return tester.widget<Div>(label).child! as String;
  }

  for (final direction in TextDirection.values) {
    testWidgets('$direction 窄屏放大时同前缀楼号仍可分辨，语义、检索和回填不缩写', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 760);
      tester.platformDispatcher.textScaleFactorTestValue = 1.65;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final rtl = direction == TextDirection.rtl;
      final select = GlobalKey<SelectState<int>>();
      final changes = <int?>[];
      String address(int id) => '杭州创意园 A 区 $id 栋';
      final model = ValueNotifier<int?>(1);
      addTearDown(model.dispose);
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox(
            width: 236,
            child: Select<int>(
              key: select,
              modelValue: model,
              searchable: true,
              clearable: true,
              onChanged: changes.add,
              options: [for (var i = 1; i <= 30; i++) SelectOption(value: i, label: address(i))],
            ),
          ),
          direction: direction,
          brightness: rtl ? .dark : .light,
        ),
      );
      final state = select.currentState!;
      await tester.tapAt(tester.getCenter(find.byType(Input)) + Offset(rtl ? 55 : -55, 0));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      tester.view.viewInsets = const FakeViewPadding(bottom: 350);
      await tester.pumpAndSettle();
      expect(state.activeOption?.value, 30);
      for (final id in [29, 30]) {
        expect(row(id).hitTestable(), findsOneWidget);
        expect(caption(tester, id), allOf(contains('…'), contains('$id')));
        expect(tester.getSemantics(row(id)).label, address(id));
      }
      if (rtl) {
        await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      } else {
        await tester.tap(row(29));
      }
      await tester.pumpAndSettle();
      final chosen = rtl ? 30 : 29;
      expect(changes, [chosen]);
      final editor = state.searchInputKey.currentState!;
      expect(editor.text, address(chosen));
      state.triggerFocusNode.unfocus();
      await tester.pumpAndSettle();
      final summary = find.descendant(
        of: find.byType(Input),
        matching: find.byWidgetPredicate((w) => w is Div && w.child is String && (w.child! as String).contains('…')),
      );
      expect(tester.widget<Div>(summary).child, contains('$chosen'));
      expect(state.searchInputKey.currentState, same(editor));
      expect(editor.text, address(chosen));
      final field = find.byWidgetPredicate((w) => w is Div && w.semantics?.properties.textField == true);
      expect(tester.getSemantics(field).value, address(chosen));
      state.open();
      await tester.pumpAndSettle();
      expect(summary, findsNothing);
      state.setQuery('A 区 29');
      await tester.pumpAndSettle();
      expect(state.visibleOptions.single.value, 29);
      expect(caption(tester, 29), address(29));
      state.close();
      await tester.pumpAndSettle();
    });
  }

  testWidgets('普通触发器按业务值匹配邻项，内容换代、禁用和放宽后不出现旧摘要', (tester) async {
    final key = GlobalKey<SelectState<int>>();
    Widget scene(double width, String place) => AndroidTestHost.build(
      SizedBox(
        width: width,
        child: Select<int>(
          key: key,
          value: 29,
          clearable: true,
          options: [
            SelectOption(value: 30, label: '国际会议中心 $place 30 号楼'),
            SelectOption(value: 29, label: '国际会议中心 $place 29 号楼', disabled: true),
          ],
        ),
      ),
      direction: .rtl,
    );
    final displayed = find.byWidgetPredicate((w) => w is Div && w.child is String);
    for (final place in ['开发区', '西城区']) {
      await tester.pumpWidget(scene(220, place));
      await tester.pumpAndSettle();
      expect(tester.widget<Div>(displayed).child, allOf(contains('…'), contains('29')));
      expect(key.currentState!.displayText, '国际会议中心 $place 29 号楼');
      await tester.pumpWidget(scene(580, place));
      await tester.pumpAndSettle();
      expect(tester.widget<Div>(displayed).child, '国际会议中心 $place 29 号楼');
    }
  });

  testWidgets('长尾、非相邻和组合字簇：保留完整差异，禁用和自定义行不被改写', (tester) async {
    final key = GlobalKey<SelectState<int>>();
    const custom = Text('Guest');
    String address(String marker) => '国际会议中心西侧创新产业园区总部大楼 $marker 分部的每日例会';
    final options = [
      SelectOption(value: 1, label: address('e\u0301'), disabled: true),
      const SelectOption(value: 2, label: custom, searchText: '会议中心西侧大楼 Guest'),
      const SelectOption(value: 3, label: '短标题'),
      SelectOption(value: 4, label: address('e\u0308')),
      for (var i = 5; i <= 1000; i++) SelectOption(value: i, label: '$i 分部'),
    ];
    await tester.pumpWidget(
      AndroidTestHost.build(
        SizedBox(
          width: 216,
          child: Select<int>(key: key, options: options),
        ),
      ),
    );
    final state = key.currentState!;
    state.open();
    await tester.pumpAndSettle();
    expect(row(1000), findsNothing);
    expect(caption(tester, 1), allOf(contains('e\u0301'), contains('…')));
    expect(caption(tester, 4), allOf(contains('e\u0308'), contains('…')));
    expect(caption(tester, 3), '短标题');
    expect(find.byWidget(custom), findsOneWidget);
    expect(tester.getSemantics(row(2)).label, '会议中心西侧大楼 Guest');
    await tester.tap(row(1));
    await tester.pumpAndSettle();
    expect(state.isOpen, isTrue);
    expect(state.value, isNull);
    await tester.tap(row(4));
    await tester.pumpAndSettle();
    expect(state.displayText, address('e\u0308'));
  });
}
