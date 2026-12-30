import 'package:flutter/services.dart' show LogicalKeyboardKey;
import 'package:flutter/widgets.dart';
import 'package:flutter_test/flutter_test.dart';
import 'package:android_ui/android_ui.dart';

import 'support/host.dart';

void main() {
  final panel = find.byWidgetPredicate((w) => w is Div && w.style?.boxShadow == AndroidShadow.menu);
  final clear = find.byWidgetPredicate((w) => w is AndroidIconButton && w.tooltip == '清除选择');
  final field = find.byType(AndroidInput);
  for (final direction in TextDirection.values) {
    testWidgets('$direction 确认框检索时键盘挤压菜单，不遮挡清空与编辑入口，高亮末项仍可提交', (tester) async {
      tester.view.devicePixelRatio = 1;
      tester.view.physicalSize = const Size(320, 760);
      final rtl = direction == TextDirection.rtl;
      tester.platformDispatcher.textScaleFactorTestValue = rtl ? 1.65 : 1;
      addTearDown(tester.view.reset);
      addTearDown(tester.platformDispatcher.clearTextScaleFactorTestValue);
      final origin = GlobalKey();
      final select = GlobalKey<SelectState<int>>();
      final model = <String, dynamic>{'city': 1};
      final queries = <String>[], changes = <int?>[];
      await tester.pumpWidget(
        AndroidTestHost.build(
          SizedBox.expand(key: origin),
          direction: direction,
          brightness: rtl ? .dark : .light,
        ),
      );
      final pending = AndroidDialogConfirm.show(
        origin.currentContext!,
        title: '编辑活动',
        confirmText: '保存',
        child: AndroidForm(
          model: model,
          child: AndroidFormItem(
            prop: 'city',
            label: '活动地点',
            labelPosition: .top,
            child: AndroidSelect<int>(
              key: select,
              searchable: true,
              clearable: true,
              onQueryChanged: queries.add,
              onChanged: changes.add,
              options: [for (var i = 1; i <= 30; i++) SelectOption(value: i, label: i == 1 ? '杭州' : '杭州创意园 A 区 $i 栋')],
            ),
          ),
        ),
      );
      await tester.pumpAndSettle();
      final state = select.currentState!, input = state.searchInputKey.currentState!;
      await tester.tapAt(tester.getCenter(field) + Offset(rtl ? 55 : -55, 0));
      await tester.pumpAndSettle();
      await tester.sendKeyEvent(LogicalKeyboardKey.end);
      await tester.pumpAndSettle();
      final last = find.byKey(const ValueKey(30));
      expect(last.hitTestable(), findsOneWidget);
      for (final inset in [200.0, 350.0, 275.0, 350.0]) {
        tester.view.viewInsets = FakeViewPadding(bottom: inset);
        await tester.pumpAndSettle();
        final menu = tester.getRect(panel);
        expect(menu.overlaps(tester.getRect(field)), isFalse);
        expect(menu.top, greaterThanOrEqualTo(8));
        expect(menu.bottom, lessThanOrEqualTo(752 - inset));
        expect(clear.hitTestable(), findsOneWidget);
        expect(state.activeOption?.value, 30);
        expect(last.hitTestable(), findsOneWidget);
        expect(tester.getBottomLeft(last).dy, lessThanOrEqualTo(menu.bottom - 7.99));
        expect(tester.getTopLeft(last).dy, greaterThanOrEqualTo(menu.top + 7.99));
      }
      await tester.sendKeyEvent(LogicalKeyboardKey.enter);
      await tester.pumpAndSettle();
      expect(model['city'], 30);
      expect(input.text, '杭州创意园 A 区 30 栋');
      await tester.tapAt(tester.getCenter(field) + Offset(rtl ? 55 : -55, 0));
      await tester.pumpAndSettle();
      tester.testTextInput.updateEditingValue(
        const TextEditingValue(
          text: 'ha',
          selection: TextSelection.collapsed(offset: 2),
          composing: TextRange(start: 0, end: 2),
        ),
      );
      await tester.pumpAndSettle();
      expect(input.isComposing, isTrue);
      await tester.tap(clear);
      await tester.pumpAndSettle();
      expect(model['city'], isNull);
      expect(input.isComposing, isFalse);
      expect(input.text, isEmpty);
      expect(queries, isEmpty);
      expect(changes, [30, null]);
      expect(state.isOpen, isTrue);
      expect(state.searchInputKey.currentState, same(input));
      expect(state.triggerFocusNode.hasPrimaryFocus, isTrue);
      expect(tester.testTextInput.hasAnyClients, isTrue);
      tester.testTextInput.enterText('A 区 2');
      await tester.pumpAndSettle();
      expect(queries, ['A 区 2']);
      expect(state.visibleOptions.first.value, 2);
      await tester.sendKeyEvent(LogicalKeyboardKey.escape);
      await tester.pumpAndSettle();
      expect(state.isOpen, isFalse);
      expect(field, findsOneWidget);
      Navigator.of(origin.currentContext!).pop();
      await tester.pumpAndSettle();
      await pending;
    });
  }
}
